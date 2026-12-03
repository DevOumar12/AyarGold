import 'package:decimal/decimal.dart';

import '../../core/supabase_config.dart';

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

/// خدمة جلب أحدث سعر ذهب عالمي وصرف MRU من Supabase (FR-IN-01 & FR-IN-02).
class MarketRateService {
  const MarketRateService();

  /// قراءة آخر سعر مخزّن في جدول market_rates (لا يستهلك حصة GoldAPI).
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

  /// طلب تحديث فوري من دالة fetch-market-rates السحابية عند الحاجة.
  Future<MarketRateSnapshot?> refreshNow() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;

    final res = await client.functions.invoke('fetch-market-rates');
    if (res.status >= 400 || res.data is! Map<String, dynamic>) {
      return fetchLatestCached();
    }
    final rateJson = (res.data as Map<String, dynamic>)['rate'];
    if (rateJson is Map<String, dynamic>) {
      return MarketRateSnapshot.fromJson(rateJson);
    }
    return fetchLatestCached();
  }
}
