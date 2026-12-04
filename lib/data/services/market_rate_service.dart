import 'dart:convert';
import 'dart:io';

import 'package:decimal/decimal.dart';

import '../../core/supabase_config.dart';
import 'secure_storage_service.dart';

class MarketRateSnapshot {
  const MarketRateSnapshot({
    required this.xauUsd,
    required this.usdToMru,
    required this.base22kMru,
    required this.updatedAt,
    required this.source,
  });

  final Decimal xauUsd;
  final Decimal usdToMru;
  final Decimal base22kMru;
  final DateTime updatedAt;
  final String source;

  /// حساب سعر غرام عيار 22 مع إمكانية تعديل سعر الصرف يدوياً (السوق الموازي — FR-IN-02).
  Decimal base22kWithCustomFx(Decimal customUsdToMru) {
    final troyOunceGrams = Decimal.parse('31.1034768');
    final ratio22To24 = (Decimal.fromInt(22) / Decimal.fromInt(24))
        .toDecimal(scaleOnInfinitePrecision: 10);
    final gram24Usd = (xauUsd / troyOunceGrams)
        .toDecimal(scaleOnInfinitePrecision: 10);
    return (gram24Usd * ratio22To24 * customUsdToMru).round(scale: 4);
  }

  Map<String, dynamic> toJson() => {
        'xau_usd': xauUsd.toString(),
        'usd_to_mru': usdToMru.toString(),
        'base_22k_mru': base22kMru.toString(),
        'updated_at': updatedAt.toIso8601String(),
        'source': source,
      };

  factory MarketRateSnapshot.fromJson(Map<String, dynamic> json) {
    return MarketRateSnapshot(
      xauUsd: Decimal.parse(json['xau_usd'].toString()),
      usdToMru: Decimal.parse(json['usd_to_mru'].toString()),
      base22kMru: Decimal.parse(json['base_22k_mru'].toString()),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      source: (json['source'] as String?) ?? 'API',
    );
  }
}

/// خدمة جلب أحدث سعر ذهب عالمي (GoldAPI) وصرف MRU عبر Supabase أو مباشرةً مع كاش محلي.
class MarketRateService {
  const MarketRateService();

  static const _directGoldApiKey = String.fromEnvironment('GOLDAPI_KEY');
  static const _directFxApiKey = String.fromEnvironment('EXCHANGERATE_API_KEY');

  /// قراءة آخر سعر محفوظ محلياً على الجهاز (للعمل الفوري بدون إنترنت).
  Future<MarketRateSnapshot?> readLocalCached(
    SecureStorageService storage,
  ) async {
    try {
      final raw = await storage.readLastMarketRateJson();
      if (raw == null || raw.isEmpty) return null;
      return MarketRateSnapshot.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLocalCache(
    SecureStorageService storage,
    MarketRateSnapshot snapshot,
  ) async {
    try {
      await storage.saveLastMarketRateJson(jsonEncode(snapshot.toJson()));
    } catch (_) {}
  }

  /// قراءة آخر سعر مخزّن في جدول market_rates.
  Future<MarketRateSnapshot?> fetchLatestCached() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;

    final row = await client
        .from('market_rates')
        .select('xau_usd, usd_to_mru, base_22k_mru, source, updated_at')
        .order('updated_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (row == null) return null;
    return MarketRateSnapshot.fromJson(row);
  }

  /// جلب تلقائي ذكي: يقرأ من Supabase، وإن كان فارغاً أو قديماً أو في الوضع المحلي يحدّث مباشرةً من GoldAPI.
  Future<MarketRateSnapshot?> fetchOrRefresh({
    SecureStorageService? storage,
    Duration maxAge = const Duration(minutes: 30),
  }) async {
    MarketRateSnapshot? snapshot;
    try {
      snapshot = await fetchLatestCached();
      final isStale = snapshot == null ||
          DateTime.now().difference(snapshot.updatedAt.toLocal()) > maxAge;
      if (isStale) {
        final refreshed = await refreshNow();
        if (refreshed != null) snapshot = refreshed;
      }
    } catch (_) {
      snapshot ??= await refreshNow();
    }

    if (snapshot != null && storage != null) {
      await saveLocalCache(storage, snapshot);
      return snapshot;
    }

    if (storage != null) {
      return readLocalCached(storage);
    }
    return snapshot;
  }

  /// طلب تحديث فوري من Supabase Edge Function ثم Fallback تلقائي مباشر إلى Gold-API + ExchangeRate.
  Future<MarketRateSnapshot?> refreshNow() async {
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        final res = await client.functions.invoke('fetch-market-rates');
        if (res.status < 400 && res.data is Map<String, dynamic>) {
          final rateJson = (res.data as Map<String, dynamic>)['rate'];
          if (rateJson is Map<String, dynamic>) {
            return MarketRateSnapshot.fromJson(rateJson);
          }
        }
      } catch (_) {}
    }

    // الجلب المباشر (يدعم GoldAPI.io عند تمرير المفتاح مع Fallback مجاني غير محدود إلى api.gold-api.com)
    return _fetchDirectLiveRate();
  }

  Future<MarketRateSnapshot?> _fetchDirectLiveRate() async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      Decimal? xauUsd;
      var source = 'GoldAPI';

      // 1. محاولة GoldAPI.io أولاً إذا تم تمرير المفتاح
      if (_directGoldApiKey.isNotEmpty) {
        try {
          final req = await http.getUrl(
            Uri.parse('https://www.goldapi.io/api/XAU/USD'),
          );
          req.headers.set('x-access-token', _directGoldApiKey);
          req.headers.set('Content-Type', 'application/json');
          final res = await req.close();
          if (res.statusCode < 400) {
            final body = await res.transform(utf8.decoder).join();
            final json = jsonDecode(body) as Map<String, dynamic>;
            if (json['price'] != null) {
              xauUsd = Decimal.parse(json['price'].toString());
              source = 'GoldAPI.io';
            }
          }
        } catch (_) {}
      }

      // 2. مصدر حي مجاني غير محدود (api.gold-api.com/price/XAU) عند نفاد الحصة أو عدم تمرير مفتاح
      if (xauUsd == null) {
        final req = await http.getUrl(
          Uri.parse('https://api.gold-api.com/price/XAU'),
        );
        final res = await req.close();
        if (res.statusCode >= 400) return null;
        final body = await res.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;
        if (json['price'] == null) return null;
        xauUsd = Decimal.parse(json['price'].toString());
        source = 'Gold-API';
      }

      // 3. جلب سعر صرف USD -> MRU الحي
      var usdToMru = Decimal.parse('40.0');
      final fxUrl = _directFxApiKey.isNotEmpty
          ? 'https://v6.exchangerate-api.com/v6/$_directFxApiKey/latest/USD'
          : 'https://open.er-api.com/v6/latest/USD';
      try {
        final fxReq = await http.getUrl(Uri.parse(fxUrl));
        final fxRes = await fxReq.close();
        if (fxRes.statusCode < 400) {
          final fxBody = await fxRes.transform(utf8.decoder).join();
          final fxJson = jsonDecode(fxBody) as Map<String, dynamic>;
          final rates = (fxJson['conversion_rates'] ?? fxJson['rates'])
              as Map<String, dynamic>?;
          final mruRate = rates?['MRU'];
          if (mruRate != null) {
            usdToMru = Decimal.parse(mruRate.toString());
          }
        }
      } catch (_) {}

      final troyOunceGrams = Decimal.parse('31.1034768');
      final ratio22To24 = (Decimal.fromInt(22) / Decimal.fromInt(24))
          .toDecimal(scaleOnInfinitePrecision: 10);
      final gram24Usd = (xauUsd / troyOunceGrams)
          .toDecimal(scaleOnInfinitePrecision: 10);
      final base22kMru = (gram24Usd * ratio22To24 * usdToMru).round(scale: 4);

      return MarketRateSnapshot(
        xauUsd: xauUsd,
        usdToMru: usdToMru,
        base22kMru: base22kMru,
        updatedAt: DateTime.now(),
        source: source,
      );
    } catch (_) {
      return null;
    } finally {
      http.close(force: true);
    }
  }
}
