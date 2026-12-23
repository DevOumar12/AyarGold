import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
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
  static final _backupDateFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');
  final _manual22kCtrl = TextEditingController();
  bool _syncing = false;
  bool _resetting = false;
  String? _lastBackupText;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(currencyUnitProvider);
    final base22Mru = ref.read(base22MruProvider);
    _manual22kCtrl.text =
        CurrencyConverter.toDisplay(base22Mru, unit).toString();
    _loadLastBackupTime();
  }

  Future<void> _loadLastBackupTime() async {
    final userKey = ref.read(activeUserKeyProvider);
    final iso = await ref.read(secureStorageProvider).readLastBackupAt(userKey);
    if (iso != null && mounted) {
      final dt = DateTime.tryParse(iso)?.toLocal();
      if (dt != null) {
        setState(() => _lastBackupText = _backupDateFmt.format(dt));
      }
    }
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

  Future<void> _syncMerchantSettingsToCloud() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    try {
      final base22Mru = ref.read(base22MruProvider);
      final isDark = ref.read(isDarkModeProvider);
      await client.from('merchants').upsert({
        'id': user.id,
        'currency_type': 'MRO',
        'pricing_source': 'MANUAL',
        'manual_base_22k': base22Mru.toString(),
        'is_dark_mode': isDark,
      });
    } catch (_) {}
  }

  Future<void> _restoreMerchantSettingsFromCloud() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    try {
      final row = await client
          .from('merchants')
          .select(
            'owner_name, shop_name, phone, currency_type, manual_base_22k, is_dark_mode',
          )
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) return;
      ref.read(currencyUnitProvider.notifier).state = CurrencyUnit.mro;
      if (row['manual_base_22k'] != null) {
        final manual = Decimal.tryParse(row['manual_base_22k'].toString());
        if (manual != null && manual > Decimal.zero) {
          ref.read(base22MruProvider.notifier).state = manual;
          final userKey = ref.read(activeUserKeyProvider);
          await ref
              .read(secureStorageProvider)
              .saveManualBase22Mru(userKey, manual.toString());
        }
      }
      final prev = ref.read(merchantProfileProvider);
      ref.read(merchantProfileProvider.notifier).state = prev.copyWith(
        ownerName: (row['owner_name'] as String?)?.isNotEmpty == true
            ? row['owner_name'] as String
            : prev.ownerName,
        shopName: (row['shop_name'] as String?)?.isNotEmpty == true
            ? row['shop_name'] as String
            : prev.shopName,
        phone: (row['phone'] as String?)?.isNotEmpty == true
            ? row['phone'] as String
            : prev.phone,
      );
    } catch (_) {}
  }

  Future<void> _runFullBackup({VoidCallback? onUpdated}) async {
    setState(() => _syncing = true);
    onUpdated?.call();
    try {
      await _syncMerchantSettingsToCloud();
      final res =
          await ref.read(syncServiceProvider).syncBidirectional(fullUpload: true);
      if (!res.isOk) {
        _snack('تعذّر حفظ النسخة الاحتياطية: ${res.error}');
      } else {
        final now = DateTime.now();
        final userKey = ref.read(activeUserKeyProvider);
        await ref
            .read(secureStorageProvider)
            .saveLastBackupAt(userKey, now.toIso8601String());
        if (mounted) {
          setState(() => _lastBackupText = _backupDateFmt.format(now));
        }
        onUpdated?.call();
        _snack(
          'تم حفظ النسخة الاحتياطية بنجاح (${res.uploadedRecords} سجل محفوظ في السحابة).',
        );
      }
    } catch (e) {
      _snack('تعذّر حفظ النسخة الاحتياطية: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
      onUpdated?.call();
    }
  }

  Future<void> _runRestoreFromCloud({VoidCallback? onUpdated}) async {
    setState(() => _syncing = true);
    onUpdated?.call();
    try {
      final res = await ref.read(syncServiceProvider).pullFromCloud();
      if (!res.isOk) {
        _snack('تعذّرت الاستعادة: ${res.error}');
      } else {
        await _restoreMerchantSettingsFromCloud();
        final now = DateTime.now();
        final userKey = ref.read(activeUserKeyProvider);
        await ref
            .read(secureStorageProvider)
            .saveLastBackupAt(userKey, now.toIso8601String());
        if (mounted) {
          setState(() => _lastBackupText = _backupDateFmt.format(now));
        }
        onUpdated?.call();
        _snack(
          res.pulledRecords > 0
              ? 'تمت استعادة ${res.pulledRecords} سجل من السحابة بنجاح.'
              : 'لا توجد بيانات إضافية للاستعادة؛ جهازك محدّث بالكامل.',
        );
      }
    } catch (e) {
      _snack('تعذّرت الاستعادة: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
      onUpdated?.call();
    }
  }

  Future<void> _openBackupSheet() async {
    final db = ref.read(appDatabaseProvider);
    final batchesCount = (await db.select(db.goldBatches).get()).length;
    final txCount = (await db.select(db.transactions).get()).length;
    final customersCount = (await db.select(db.customers).get()).length;
    final investorsCount = (await db.select(db.investors).get()).length;
    final cloudEmail = SupabaseConfig.clientOrNull?.auth.currentUser?.email;

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        AppIconBadge(
                          icon: Icons.cloud_done_outlined,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'النسخ الاحتياطي السحابي',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppRecessedBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'الحساب المرتبط',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted(ctx),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  cloudEmail ?? 'غير متصل بالسحابة',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: cloudEmail != null
                                        ? AppColors.okColor(ctx)
                                        : AppColors.dangerColor(ctx),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'آخر نسخة احتياطية',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted(ctx),
                                ),
                              ),
                              Text(
                                _lastBackupText ?? 'لم يتم النسخ بعد',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Text(
                            'البيانات المحفوظة على هذا الجهاز: $batchesCount سبيكة • $txCount عملية • $customersCount عميل • $investorsCount مستثمر',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'تُحفظ جميع بياناتك (السبائك، المشتريات، المبيعات، الديون، التسويات، والمستثمرين) مرتبطة بحسابك. عند تغيير الهاتف يكفي تسجيل الدخول بنفس الحساب لاستعادة كافة بياناتك.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.textMuted(ctx),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _syncing || cloudEmail == null
                          ? null
                          : () => _runFullBackup(
                                onUpdated: () {
                                  if (ctx.mounted) setSheetState(() {});
                                },
                              ),
                      icon: _syncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_rounded),
                      label: Text(
                        _syncing
                            ? 'جاري المزامنة...'
                            : 'حفظ نسخة احتياطية كاملة الآن',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _syncing || cloudEmail == null
                          ? null
                          : () => _runRestoreFromCloud(
                                onUpdated: () {
                                  if (ctx.mounted) setSheetState(() {});
                                },
                              ),
                      icon: const Icon(Icons.cloud_download_rounded),
                      label: const Text('استعادة البيانات من السحابة'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openCurrencyAndPricingSheet() {
    final numFmt = NumberFormat('#,##0.00', 'en_US');
    final initUnit = ref.read(currencyUnitProvider);
    final initBase22 = ref.read(base22MruProvider);
    _manual22kCtrl.text =
        CurrencyConverter.toDisplay(initBase22, initUnit).toString();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final unit = ref.watch(currencyUnitProvider);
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
                    'العملة وسعر الغرام اليدوي',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'العملة المعتمدة في التطبيق',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'أوقية قديمة (MRO)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'سعر الغرام اليدوي الحالي',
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
                  TextField(
                    controller: _manual22kCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'سعر الغرام يدوياً (عيار 22 - $unitCode)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يمكنك أيضاً تعديل سعر الغرام مباشرةً أثناء كل عملية شراء، وتصفح السعر العالمي من صفحة سعر الذهب العالمي.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      final parsed = Decimal.tryParse(
                        _manual22kCtrl.text.trim().replaceAll(',', '.'),
                      );
                      if (parsed != null && parsed > Decimal.zero) {
                        final mru = CurrencyConverter.fromDisplay(parsed, unit);
                        ref.read(base22MruProvider.notifier).state = mru;
                        final userKey = ref.read(activeUserKeyProvider);
                        await ref
                            .read(secureStorageProvider)
                            .saveManualBase22Mru(userKey, mru.toString());
                        if (ctx.mounted) Navigator.pop(ctx);
                        _snack('تم حفظ سعر الغرام اليدوي.');
                      }
                    },
                    child: const Text('اعتماد السعر اليدوي'),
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

  Future<void> _confirmResetAccount() async {
    if (_resetting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppColors.dangerColor(ctx),
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('تصفير الحساب')),
          ],
        ),
        content: const Text(
          'هل أنت متأكد من تصفير الحساب؟\n\n'
          'سيتم حذف جميع عمليات الشراء والبيع، السبائك، رصيد الصندوق والمصاريف، الديون والعملاء، وسجلات المستثمرين نهائياً (محلياً وعلى السحابة)، مع الإبقاء على بيانات تسجيل الدخول والاشتراك.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerColor(ctx),
              foregroundColor: Colors.white,
              minimumSize: const Size(110, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تصفير الحساب'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _resetting = true);
    try {
      await ref.read(appDatabaseProvider).resetAllAccountData();
      String? cloudErr;
      if (SupabaseConfig.isInitialized) {
        cloudErr = await ref.read(syncServiceProvider).wipeCloudAccountData();
      }
      if (!mounted) return;
      if (cloudErr != null) {
        _snack(
          'تم تصفير البيانات محلياً، وتعذّر مسح النسخة السحابية (تحقق من الاتصال).',
        );
      } else {
        _snack('تم تصفير الحساب بنجاح وبدء سجل جديد نظيف.');
      }
    } catch (e) {
      _snack('تعذّر تصفير الحساب: $e');
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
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
          title: 'العملة وسعر الغرام اليدوي',
          trailingText: unit == CurrencyUnit.mro ? 'MRO' : 'MRU',
          onTap: _openCurrencyAndPricingSheet,
        ),
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.cloud_upload_outlined,
          iconColor: AppColors.primary,
          title: 'النسخ الاحتياطي والمزامنة السحابية',
          trailingText: _syncing ? 'جاري...' : null,
          onTap: _openBackupSheet,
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
        const SizedBox(height: 10),
        _SettingsPillRow(
          icon: Icons.restart_alt_rounded,
          iconColor: AppColors.dangerColor(context),
          title: 'تصفير الحساب',
          trailingText: _resetting ? 'جاري...' : null,
          onTap: _confirmResetAccount,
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
