import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import 'admin/admin_panel_screen.dart';
import 'widgets/app_surface.dart';

/// شاشة الإعدادات بتصميم الصفوف الكبسولية الفردية (مطابقة للقطتي الإعدادات فاتح/داكن).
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
      } catch (_) {}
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
        'manual_price_22k_mru': base22Mru.toString(),
        'manual_usd_to_mru': customFx?.toString(),
        'batch_target_grams': _batchTargetGrams,
        'dark_mode': isDark,
      });
      _snack('تم حفظ إعدادات المحل ومزامنتها.');
    } catch (e) {
      _snack('تعذّر الحفظ السحابي: $e');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _refreshLiveRate() async {
    setState(() => _refreshingRate = true);
    try {
      final snapshot = await ref.read(marketRateServiceProvider).refreshNow();
      if (snapshot != null) {
        ref.read(base22MruProvider.notifier).state = snapshot.base22kMru;
        final unit = ref.read(currencyUnitProvider);
        _manual22kCtrl.text =
            CurrencyConverter.toDisplay(snapshot.base22kMru, unit).toString();
        ref.invalidate(latestMarketRateProvider);
        _snack('تم تحديث السعر العالمي لعيار 22 بنجاح.');
      } else {
        _snack('السعر التلقائي يتطلب تفعيل Supabase Edge Function.');
      }
    } catch (e) {
      _snack('تعذّر تحديث السعر: $e');
    } finally {
      if (mounted) setState(() => _refreshingRate = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      final res = await ref.read(syncServiceProvider).syncPending();
      if (!res.isOk) {
        _snack('تعذّرت المزامنة: ${res.error}');
      } else {
        final total = res.uploadedTransactions + res.pulledRecords;
        _snack(
          total > 0
              ? 'تمت مزامنة $total سجل مع السحابة بنجاح.'
              : 'البيانات متزامنة بالكامل.',
        );
      }
    } catch (e) {
      _snack('تعذّرت المزامنة: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (enabled && _biometricAvailable) {
      final ok = await ref.read(biometricServiceProvider).authenticate();
      if (!ok) {
        _snack('لم يتم التحقق من البصمة.');
        return;
      }
    }
    await ref.read(secureStorageProvider).setBiometricEnabled(enabled);
    if (mounted) setState(() => _biometricEnabled = enabled);
  }

  void _openAccountSheet() {
    final user = SupabaseConfig.clientOrNull?.auth.currentUser;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إدارة الحساب والمحل',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _shopCtrl,
                decoration: const InputDecoration(labelText: 'اسم المحل'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ownerCtrl,
                decoration: const InputDecoration(labelText: 'اسم التاجر'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'رقم الهاتف'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _savingProfile
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        await _saveMerchantProfile();
                      },
                child: const Text('حفظ بيانات المحل'),
              ),
              if (user != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await ref.read(authRepositoryProvider).signOut();
                  },
                  icon: Icon(Icons.logout, color: AppColors.dangerColor(context)),
                  label: Text(
                    'تسجيل الخروج',
                    style: TextStyle(color: AppColors.dangerColor(context)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openCurrencyAndPricingSheet() {
    final numFmt = NumberFormat('#,##0.00', 'en_US');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final unit = ref.watch(currencyUnitProvider);
          final source = ref.watch(pricingSourceProvider);
          final base22Mru = ref.watch(base22MruProvider);
          final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
          final base22Disp = CurrencyConverter.toDisplay(base22Mru, unit);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'العملة وتسعير عيار 22',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<CurrencyUnit>(
                    segments: const [
                      ButtonSegment(
                        value: CurrencyUnit.mro,
                        label: Text('أوقية قديمة (MRO)'),
                      ),
                      ButtonSegment(
                        value: CurrencyUnit.mru,
                        label: Text('أوقية جديدة (MRU)'),
                      ),
                    ],
                    selected: {unit},
                    onSelectionChanged: (s) {
                      final next = s.first;
                      ref.read(currencyUnitProvider.notifier).state = next;
                      _manual22kCtrl.text =
                          CurrencyConverter.toDisplay(base22Mru, next)
                              .toString();
                    },
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<PricingSource>(
                    segments: const [
                      ButtonSegment(
                        value: PricingSource.api,
                        label: Text('سعر السوق (API)'),
                      ),
                      ButtonSegment(
                        value: PricingSource.manual,
                        label: Text('تسعير يدوي'),
                      ),
                    ],
                    selected: {source},
                    onSelectionChanged: (s) =>
                        ref.read(pricingSourceProvider.notifier).state = s.first,
                  ),
                  const SizedBox(height: 14),
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'السعر المرجعي الحالي (22K)',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        Text(
                          '${numFmt.format(base22Disp.toDouble())} $unitCode',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (source == PricingSource.manual) ...[
                    TextField(
                      controller: _manual22kCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'سعر غرام عيار 22 ($unitCode)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        final parsed = Decimal.tryParse(
                          _manual22kCtrl.text.trim().replaceAll(',', '.'),
                        );
                        if (parsed != null && parsed > Decimal.zero) {
                          ref.read(base22MruProvider.notifier).state =
                              CurrencyConverter.fromDisplay(parsed, unit);
                          Navigator.pop(ctx);
                          _snack('تم تحديث السعر اليدوي لعيار 22.');
                        }
                      },
                      child: const Text('اعتماد السعر اليدوي'),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: _refreshingRate
                          ? null
                          : () async {
                              Navigator.pop(ctx);
                              await _refreshLiveRate();
                            },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('تحديث السعر العالمي الآن'),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final isDark = ref.watch(isDarkModeProvider);
    final sub = ref.watch(mySubscriptionProvider).valueOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        // 1. بطاقة عنوان الإعدادات (مطابقة للقطتي 2 و 3)
        const AppCard(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              AppIconBadge(
                icon: Icons.settings_rounded,
                color: AppColors.primary,
                size: 44,
                iconSize: 24,
              ),
              SizedBox(width: 14),
              Text(
                'الإعدادات',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. صفوف الإعدادات الكبسولية الفردية
        _SettingsPillRow(
          icon: Icons.person_outline_rounded,
          iconColor: AppColors.gold,
          title: 'إدارة الحساب والاشتراك',
          onTap: _openAccountSheet,
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.monetization_on_outlined,
          iconColor: AppColors.okColor(context),
          title: 'العملة وتسعير عيار 22',
          trailingText: unit == CurrencyUnit.mro ? 'MRO' : 'MRU',
          onTap: _openCurrencyAndPricingSheet,
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.cloud_upload_outlined,
          iconColor: AppColors.primary,
          title: 'النسخ الاحتياطي والمزامنة السحابية',
          trailingText: _syncing ? 'جاري...' : null,
          onTap: _syncing ? null : _syncNow,
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.palette_outlined,
          iconColor: const Color(0xFF6366F1),
          title: 'المظهر (الوضع الداكن)',
          trailing: Switch(
            value: isDark,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => ref.read(isDarkModeProvider.notifier).state = v,
          ),
          onTap: () => ref.read(isDarkModeProvider.notifier).state = !isDark,
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.fingerprint_rounded,
          iconColor: const Color(0xFF0EA5E9),
          title: 'الأمان والقفل بالبصمة',
          trailing: Switch(
            value: _biometricEnabled,
            activeTrackColor: AppColors.primary,
            onChanged: _toggleBiometric,
          ),
          onTap: () => _toggleBiometric(!_biometricEnabled),
        ),
        if (sub?.isAdmin == true) ...[
          const SizedBox(height: 10),
          _SettingsPillRow(
            icon: Icons.admin_panel_settings_outlined,
            iconColor: AppColors.gold,
            title: 'لوحة إدارة الاشتراكات',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminPanelScreen()),
            ),
          ),
        ],
      ],
    );
  }
}

class _SettingsPillRow extends StatelessWidget {
  const _SettingsPillRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.trailingText,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          AppIconBadge(
            icon: icon,
            color: iconColor,
            size: 38,
            iconSize: 20,
            circular: true,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          if (trailingText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.recessedBg(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted(context),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          trailing ??
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted(context),
              ),
        ],
      ),
    );
  }
}
