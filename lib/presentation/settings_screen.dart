import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import 'admin/admin_panel_screen.dart';

/// شاشة الإعدادات الشاملة (FR-UI-06):
/// بيانات المحل، العملة MRO/MRU، مصدر التسعير API/يدوي، الوضع الداكن، البصمة، والمزامنة.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _shopCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _manual22kCtrl = TextEditingController();
  final _customFxCtrl = TextEditingController();

  double _batchTargetGrams = 500;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _savingProfile = false;
  bool _refreshingRate = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    final unit = ref.read(currencyUnitProvider);
    final base22Mru = ref.read(base22MruProvider);
    _manual22kCtrl.text =
        CurrencyConverter.toDisplay(base22Mru, unit).toString();

    final storage = ref.read(secureStorageProvider);
    final bio = ref.read(biometricServiceProvider);
    final bioEnabled = await storage.isBiometricEnabled();
    final bioAvailable = await bio.isAvailable();

    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      try {
        final row = await client
            .from('merchants')
            .select()
            .eq('id', user.id)
            .maybeSingle();
        if (row != null && mounted) {
          _shopCtrl.text = (row['shop_name'] as String?) ?? '';
          _ownerCtrl.text = (row['owner_name'] as String?) ?? '';
          _phoneCtrl.text = (row['phone'] as String?) ?? '';
          final target = double.tryParse(row['batch_target_grams'].toString());
          if (target != null && target > 0) _batchTargetGrams = target;
          if (row['manual_usd_to_mru'] != null) {
            _customFxCtrl.text = row['manual_usd_to_mru'].toString();
          }
        }
      } catch (_) {
        // Offline-first: ignore network error when loading remote profile
      }
    }

    if (!mounted) return;
    setState(() {
      _biometricEnabled = bioEnabled;
      _biometricAvailable = bioAvailable;
    });
  }

  @override
  void dispose() {
    _shopCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _manual22kCtrl.dispose();
    _customFxCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _saveMerchantProfile() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      _snack('تم حفظ الإعدادات محلياً (الوضع المحلي).');
      return;
    }

    setState(() => _savingProfile = true);
    try {
      final unit = ref.read(currencyUnitProvider);
      final source = ref.read(pricingSourceProvider);
      final base22Mru = ref.read(base22MruProvider);
      final isDark = ref.read(isDarkModeProvider);
      final customFx = Decimal.tryParse(_customFxCtrl.text.trim());

      await client.from('merchants').upsert({
        'id': user.id,
        'shop_name': _shopCtrl.text.trim(),
        'owner_name': _ownerCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'currency_type': unit == CurrencyUnit.mro ? 'MRO' : 'MRU',
        'pricing_source': source == PricingSource.api ? 'API' : 'MANUAL',
        'manual_base_22k': base22Mru.toString(),
        'manual_usd_to_mru': customFx?.toString(),
        'batch_target_grams': _batchTargetGrams,
        'is_dark_mode': isDark,
        'biometric_enabled': _biometricEnabled,
      });
      _snack('تم حفظ بيانات وإعدادات المحل بنجاح.');
    } catch (e) {
      _snack('تعذّر الحفظ السحابي حالياً: $e');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  void _applyManualBase22() {
    final parsed = Decimal.tryParse(_manual22kCtrl.text.trim());
    if (parsed == null || parsed <= Decimal.zero) {
      _snack('يرجى إدخال سعر صحيح أكبر من الصفر.');
      return;
    }
    final unit = ref.read(currencyUnitProvider);
    final mru = CurrencyConverter.fromDisplay(parsed, unit);
    ref.read(base22MruProvider.notifier).state = mru;
    _snack('تم تحديث السعر اليدوي لعيار 22 بنجاح.');
  }

  Future<void> _refreshApiRate() async {
    setState(() => _refreshingRate = true);
    try {
      final snapshot = await ref.read(marketRateServiceProvider).refreshNow();
      if (snapshot == null) {
        _snack('لم يتم ربط Supabase بعد أو لا يوجد اتصال.');
        return;
      }
      final customFx = Decimal.tryParse(_customFxCtrl.text.trim());
      final effective22k = (customFx != null && customFx > Decimal.zero)
          ? snapshot.base22kWithCustomFx(customFx)
          : snapshot.base22kMru;

      ref.read(base22MruProvider.notifier).state = effective22k;
      ref.invalidate(latestMarketRateProvider);
      _snack('تم تحديث السعر العالمي بنجاح.');
    } catch (e) {
      _snack('تعذّر تحديث السعر: $e');
    } finally {
      if (mounted) setState(() => _refreshingRate = false);
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value && _biometricAvailable) {
      final verified = await ref.read(biometricServiceProvider).authenticate(
            reason: 'أكّد بصمتك لتفعيل قفل التطبيق',
          );
      if (!verified) return;
    }
    await ref.read(secureStorageProvider).setBiometricEnabled(value);
    if (!mounted) return;
    setState(() => _biometricEnabled = value);
    _snack(value ? 'تم تفعيل قفل البصمة.' : 'تم إيقاف قفل البصمة.');
  }

  Future<void> _runSync({required bool pull}) async {
    setState(() => _syncing = true);
    try {
      final sync = ref.read(syncServiceProvider);
      final res = pull ? await sync.pullFromCloud() : await sync.syncPending();
      if (!res.isOk) {
        _snack(res.error ?? 'تعذّرت المزامنة.');
      } else if (pull) {
        _snack('تم استرجاع ${res.pulledRecords} سجل من السحابة بنجاح.');
      } else {
        _snack(
          'تمت المزامنة: ${res.uploadedTransactions} معاملة و ${res.uploadedReceipts} إيصال.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final pricingSource = ref.watch(pricingSourceProvider);
    final isDark = ref.watch(isDarkModeProvider);
    final base22Mru = ref.watch(base22MruProvider);
    final rateAsync = ref.watch(latestMarketRateProvider);
    final sub = ref.watch(mySubscriptionProvider).valueOrNull;
    final currentUser = ref.read(authRepositoryProvider).currentUser;

    final fmt = NumberFormat('#,##0.00', 'en_US');
    final display22k = CurrencyConverter.toDisplay(base22Mru, unit);
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة (MRO)' : 'أوقية جديدة (MRU)';

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. بطاقة العملة ومصدر التسعير
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'العملة والتسعير المرجعي (عيار 22)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<CurrencyUnit>(
                    segments: const [
                      ButtonSegment(
                        value: CurrencyUnit.mro,
                        label: Text('قديمة (MRO)'),
                      ),
                      ButtonSegment(
                        value: CurrencyUnit.mru,
                        label: Text('جديدة (MRU)'),
                      ),
                    ],
                    selected: {unit},
                    onSelectionChanged: (set) {
                      final next = set.first;
                      ref.read(currencyUnitProvider.notifier).state = next;
                      _manual22kCtrl.text =
                          CurrencyConverter.toDisplay(base22Mru, next)
                              .toString();
                    },
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<PricingSource>(
                    segments: const [
                      ButtonSegment(
                        value: PricingSource.api,
                        icon: Icon(Icons.cloud_sync_outlined),
                        label: Text('تلقائي (API)'),
                      ),
                      ButtonSegment(
                        value: PricingSource.manual,
                        icon: Icon(Icons.edit_outlined),
                        label: Text('يدوي'),
                      ),
                    ],
                    selected: {pricingSource},
                    onSelectionChanged: (set) {
                      ref.read(pricingSourceProvider.notifier).state = set.first;
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('سعر الغرام الحالي (عيار 22):'),
                        Text(
                          '${fmt.format(display22k.toDouble())} ${unit == CurrencyUnit.mro ? 'MRO' : 'MRU'}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (pricingSource == PricingSource.api) ...[
                    rateAsync.when(
                      data: (snap) => snap == null
                          ? const Text(
                              'لم يتم جلب سعر سحابي بعد — تُستخدم القيمة الافتراضية.',
                              style: TextStyle(fontSize: 13),
                            )
                          : Text(
                              'الأونصة: \$${snap.xauUsd}  •  الصرف: ${snap.usdToMru} MRU',
                              style: const TextStyle(fontSize: 13),
                            ),
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const Text('تعذّر قراءة آخر سعر مخزّن.'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _customFxCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'تعديل سعر صرف الدولار (السوق الموازي — اختياري)',
                        hintText: 'مثال: 41.50 MRU',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _refreshingRate ? null : _refreshApiRate,
                      icon: const Icon(Icons.refresh),
                      label: Text(
                        _refreshingRate
                            ? 'جاري التحديث...'
                            : 'تحديث السعر العالمي الآن',
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: _manual22kCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'السعر اليدوي لغرام عيار 22 ($unitLabel)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _applyManualBase22,
                      child: const Text('تطبيق السعر اليدوي'),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 2. بطاقة بيانات المحل والدفعة
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'بيانات المحل والسبائك',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _shopCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم المحل',
                      prefixIcon: Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _ownerCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم صاحب المحل',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'رقم الهاتف',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('الوزن المستهدف للدفعة (السبيكة):'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [500.0, 1000.0].map((grams) {
                      return ChoiceChip(
                        label: Text(grams == 1000 ? '1 كغ (1000g)' : '500 غرام'),
                        selected: _batchTargetGrams == grams,
                        onSelected: (_) =>
                            setState(() => _batchTargetGrams = grams),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _savingProfile ? null : _saveMerchantProfile,
                    child: Text(
                      _savingProfile ? 'جاري الحفظ...' : 'حفظ بيانات المحل',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 3. المظهر والأمان
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('الوضع الداكن (Dark Mode)'),
                  subtitle: const Text('ألوان مريحة للعين داخل المحل'),
                  value: isDark,
                  onChanged: (v) =>
                      ref.read(isDarkModeProvider.notifier).state = v,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('قفل التطبيق بالبصمة / FaceID'),
                  subtitle: Text(
                    _biometricAvailable
                        ? 'حماية الوصول إلى الحسابات ودفتر الديون'
                        : 'غير مدعوم على هذا الجهاز حالياً',
                  ),
                  value: _biometricEnabled,
                  onChanged: _biometricAvailable ? _toggleBiometric : null,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. المزامنة السحابية والحساب
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'المزامنة السحابية والنسخ الاحتياطي',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _syncing ? null : () => _runSync(pull: false),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('رفع المعلق'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _syncing ? null : () => _runSync(pull: true),
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('استرجاع النسخة'),
                        ),
                      ),
                    ],
                  ),
                  if (currentUser != null) ...[
                    if (sub != null) ...[
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.verified_user_outlined,
                            color: AppColors.gold),
                        title: Text(
                          sub.isAdmin
                              ? 'حساب مدير النظام (ADMIN)'
                              : 'اشتراك المحل: ${sub.planLabel}',
                        ),
                        subtitle: Text(
                          sub.isAdmin
                              ? 'صلاحية كاملة لإدارة جميع المحلات'
                              : 'متبقي ${sub.daysRemaining} يوم',
                        ),
                      ),
                    ],
                    if (sub?.isAdmin == true) ...[
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AdminPanelScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('لوحة إدارة المحلات والاشتراكات'),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () async {
                        await ref.read(authRepositoryProvider).signOut();
                      },
                      icon: const Icon(Icons.logout, color: AppColors.danger),
                      label: const Text(
                        'تسجيل الخروج',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
