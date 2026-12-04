import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database.dart';
import '../data/repositories/auth_repository.dart';
import '../data/services/biometric_service.dart';
import '../data/services/market_rate_service.dart';
import '../data/services/secure_storage_service.dart';
import '../data/services/subscription_service.dart';
import '../data/services/sync_service.dart';
import 'currency.dart';

enum PricingSource { api, manual }

/// وحدة العرض الحالية (إعدادات المحل: أوقية قديمة MRO أو جديدة MRU).
final currencyUnitProvider =
    StateProvider<CurrencyUnit>((ref) => CurrencyUnit.mro);

/// مصدر التسعير الحالي (تلقائي API أو يدوي Manual — FR-UI-06).
final pricingSourceProvider =
    StateProvider<PricingSource>((ref) => PricingSource.api);

/// تفعيل الوضع الداكن (SRS 4.4 & 6.2).
final isDarkModeProvider = StateProvider<bool>((ref) => true);

/// سعر غرام عيار 22 بالأوقية الجديدة (MRU).
/// يبدأ بقيمة افتراضية (5,000 MRU = 50,000 MRO) ويتحدث تلقائياً من Supabase market_rates.
final base22MruProvider =
    StateProvider<Decimal>((ref) => Decimal.fromInt(5000));

/// البريد الإلكتروني للجلسة المحلية النشطة (عند العمل بدون Supabase).
final localActiveEmailProvider = StateProvider<String?>((ref) => null);

/// المعرّف الفريد للحساب النشط حالياً لعزل قاعدة البيانات SQLite والملف الشخصي لكل مستخدم.
final activeUserKeyProvider = Provider<String>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final supabaseUserId = authAsync.maybeWhen(
    data: (state) => state.session?.user.id,
    orElse: () => ref.read(authRepositoryProvider).currentUser?.id,
  );
  if (supabaseUserId != null && supabaseUserId.isNotEmpty) {
    return supabaseUserId;
  }
  final localEmail = ref.watch(localActiveEmailProvider);
  if (localEmail != null && localEmail.trim().isNotEmpty) {
    return localEmail.trim().toLowerCase();
  }
  return 'guest';
});

/// قاعدة البيانات المحلية Drift (Offline-First) — ملف SQLite معزول تماماً لكل حساب مستخدم.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final userKey = ref.watch(activeUserKeyProvider);
  final db = AppDatabase(openConnection(userScope: userKey));
  ref.onDispose(db.close);
  return db;
});

/// التخزين المشفر (Keystore / Keychain).
final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

/// خدمة البصمة و FaceID.
final biometricServiceProvider = Provider<BiometricService>(
  (ref) => BiometricService(),
);

/// مستودع المصادقة (Supabase Auth + Brevo OTP).
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(secureStorageProvider)),
);

/// متابعة حالة تسجيل الدخول اللحظية.
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// خدمة أسعار السوق من Supabase.
final marketRateServiceProvider = Provider<MarketRateService>(
  (ref) => const MarketRateService(),
);

/// أحدث سعر سوق من GoldAPI (مع تحديث تلقائي وحفظ محلي للعمل Offline).
final latestMarketRateProvider = FutureProvider<MarketRateSnapshot?>((ref) async {
  final service = ref.watch(marketRateServiceProvider);
  final storage = ref.watch(secureStorageProvider);

  // تحميل آخر سعر محفوظ محلياً فوراً حتى لا يظهر سعر افتراضي قديم
  final local = await service.readLocalCached(storage);
  if (local != null && ref.read(pricingSourceProvider) == PricingSource.api) {
    ref.read(base22MruProvider.notifier).state = local.base22kMru;
  }

  // جلب أو تحديث السعر الحي من GoldAPI عبر Supabase
  final live = await service.fetchOrRefresh(storage: storage);
  if (live != null && ref.read(pricingSourceProvider) == PricingSource.api) {
    ref.read(base22MruProvider.notifier).state = live.base22kMru;
  }
  return live ?? local;
});

/// خدمة المزامنة الثنائية Drift ↔ Supabase.
final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(ref.watch(appDatabaseProvider));
  service.startAutoSync();
  ref.onDispose(service.dispose);
  return service;
});

/// خدمة الاشتراكات وصلاحيات المدير.
final subscriptionServiceProvider = Provider<SubscriptionService>(
  (ref) => const SubscriptionService(),
);

/// حالة اشتراك التاجر الحالي (تتجدد تلقائياً مع تغيّر الجلسة).
final mySubscriptionProvider = FutureProvider<MerchantSubscription?>((ref) async {
  ref.watch(authStateProvider);
  return ref.watch(subscriptionServiceProvider).fetchMySubscription();
});

/// بيانات الملف الشخصي والصورة الرمزية للتاجر (محلياً وسحابياً).
class MerchantProfileState {
  const MerchantProfileState({
    this.ownerName = '',
    this.shopName = '',
    this.phone = '',
    this.companyEmail = '',
    this.address = '',
    this.avatarPath,
  });

  final String ownerName;
  final String shopName;
  final String phone;
  final String companyEmail;
  final String address;
  final String? avatarPath;

  MerchantProfileState copyWith({
    String? ownerName,
    String? shopName,
    String? phone,
    String? companyEmail,
    String? address,
    String? avatarPath,
    bool clearAvatar = false,
  }) {
    return MerchantProfileState(
      ownerName: ownerName ?? this.ownerName,
      shopName: shopName ?? this.shopName,
      phone: phone ?? this.phone,
      companyEmail: companyEmail ?? this.companyEmail,
      address: address ?? this.address,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
    );
  }
}

final merchantProfileProvider = StateProvider<MerchantProfileState>(
  (ref) => const MerchantProfileState(),
);

/// حالة الجلسة المحلية (تُظهر شاشة تسجيل الدخول عند فتح التطبيق وتسمح بتسجيل الخروج في الوضع المحلي).
final localAuthenticatedProvider = StateProvider<bool>((ref) => false);
