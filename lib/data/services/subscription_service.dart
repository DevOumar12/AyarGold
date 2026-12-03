import '../../core/supabase_config.dart';

class MerchantSubscription {
  const MerchantSubscription({
    required this.id,
    required this.shopName,
    required this.ownerName,
    this.phone,
    required this.role,
    required this.isActive,
    required this.plan,
    required this.endsAt,
  });

  final String id;
  final String shopName;
  final String ownerName;
  final String? phone;
  final String role; // MERCHANT | ADMIN
  final bool isActive;
  final String plan; // TRIAL | MONTHLY | YEARLY
  final DateTime endsAt;

  bool get isAdmin => role == 'ADMIN';
  bool get isExpired => DateTime.now().isAfter(endsAt);
  bool get hasAccess => isAdmin || (isActive && !isExpired);

  int get daysRemaining {
    final diff = endsAt.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  String get planLabel => switch (plan) {
        'MONTHLY' => 'شهري',
        'YEARLY' => 'سنوي',
        _ => 'تجريبي',
      };

  factory MerchantSubscription.fromJson(Map<String, dynamic> json) {
    return MerchantSubscription(
      id: json['id'] as String,
      shopName: (json['shop_name'] as String?) ?? '',
      ownerName: (json['owner_name'] as String?) ?? '',
      phone: json['phone'] as String?,
      role: (json['role'] as String?) ?? 'MERCHANT',
      isActive: (json['is_active'] as bool?) ?? true,
      plan: (json['subscription_plan'] as String?) ?? 'TRIAL',
      endsAt: json['subscription_ends_at'] != null
          ? DateTime.parse(json['subscription_ends_at'] as String)
          : DateTime.now().add(const Duration(days: 14)),
    );
  }
}

/// خدمة إدارة اشتراكات المحلات وصلاحيات المدير (Admin SaaS Management).
class SubscriptionService {
  const SubscriptionService();

  static const _cols =
      'id, shop_name, owner_name, phone, role, is_active, subscription_plan, subscription_ends_at';

  /// قراءة حالة اشتراك التاجر الحالي.
  Future<MerchantSubscription?> fetchMySubscription() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return null;

    final row = await client
        .from('merchants')
        .select(_cols)
        .eq('id', user.id)
        .maybeSingle();

    if (row == null) return null;
    return MerchantSubscription.fromJson(row);
  }

  /// (للمدير فقط) جلب قائمة جميع المحلات وحالات اشتراكاتها.
  Future<List<MerchantSubscription>> listAllMerchants() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return const [];

    final rows = await client
        .from('merchants')
        .select(_cols)
        .order('created_at', ascending: false);

    return [
      for (final row in rows)
        MerchantSubscription.fromJson(row),
    ];
  }

  /// (للمدير فقط) تفعيل أو إيقاف حساب محل فوراً.
  Future<void> setMerchantActive({
    required String merchantId,
    required bool isActive,
  }) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;

    await client
        .from('merchants')
        .update({'is_active': isActive})
        .eq('id', merchantId);
  }

  /// (للمدير فقط) تجديد اشتراك محل (شهري +30 يوم أو سنوي +365 يوم).
  Future<void> extendSubscription({
    required MerchantSubscription merchant,
    required int addDays,
    required String plan,
  }) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;

    final baseDate = merchant.endsAt.isAfter(DateTime.now())
        ? merchant.endsAt
        : DateTime.now();
    final newEndsAt = baseDate.add(Duration(days: addDays));

    await client.from('merchants').update({
      'is_active': true,
      'subscription_plan': plan,
      'subscription_ends_at': newEndsAt.toUtc().toIso8601String(),
    }).eq('id', merchant.id);
  }
}
