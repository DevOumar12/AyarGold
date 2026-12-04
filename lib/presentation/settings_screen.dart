import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'account_profile_screen.dart';
import 'admin/admin_panel_screen.dart';
import 'support_screen.dart';
import 'widgets/app_surface.dart';

/// شاشة الإعدادات بالصفوف الكبسولية (مطابقة للصور المرجعية: الحساب، العملة، المزامنة، الدعم، المظهر، الدليل، الخصوصية).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _manual22kCtrl = TextEditingController();
  bool _refreshingRate = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(currencyUnitProvider);
    final base22Mru = ref.read(base22MruProvider);
    _manual22kCtrl.text =
        CurrencyConverter.toDisplay(base22Mru, unit).toString();
  }

  @override
  void dispose() {
    _manual22kCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _refreshLiveRate() async {
    setState(() => _refreshingRate = true);
    try {
      final service = ref.read(marketRateServiceProvider);
      final snapshot = await service.refreshNow();
      if (snapshot != null) {
        await service.saveLocalCache(ref.read(secureStorageProvider), snapshot);
        ref.read(base22MruProvider.notifier).state = snapshot.base22kMru;
        final unit = ref.read(currencyUnitProvider);
        _manual22kCtrl.text =
            CurrencyConverter.toDisplay(snapshot.base22kMru, unit).toString();
        ref.invalidate(latestMarketRateProvider);
        _snack('تم تحديث سعر العيار العالمي بنجاح.');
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
                    'العملة وتسعير العيار',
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
                          'سعر العيار الحالي',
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
                        labelText: 'سعر غرام العيار ($unitCode)',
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
                          _snack('تم تحديث سعر العيار اليدوي.');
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

  void _showPrivacyPolicySheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  AppIconBadge(
                    icon: Icons.verified_user_outlined,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 12),
                  Text(
                    'سياسة الخصوصية',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '• تُحفظ جميع عمليات الشراء والدفعات ودفتر العملاء محلياً على جهازك أولاً (Offline-First).\n'
                '• يتم تشفير مفاتيح الجلسة وبيانات الدخول على مستوى العتاد (Android Keystore / iOS Keychain).\n'
                '• لا تتم مشاركة بيانات محلك أو عملائك مع أي طرف ثالث.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.65,
                  color: AppColors.textMuted(ctx),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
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
        // 1. بطاقة عنوان الإعدادات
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
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AccountProfileScreen(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.monetization_on_outlined,
          iconColor: AppColors.okColor(context),
          title: 'العملة وتسعير العيار',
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
          icon: Icons.support_agent_rounded,
          iconColor: AppColors.primary,
          title: 'الدعم الفني',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SupportScreen()),
          ),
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
          icon: Icons.info_outline_rounded,
          iconColor: AppColors.primary,
          title: 'دليل التطبيق',
          onTap: () => SupportScreen.showAppGuideSheet(context),
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.verified_user_outlined,
          iconColor: AppColors.primary,
          title: 'سياسة الخصوصية',
          onTap: _showPrivacyPolicySheet,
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
