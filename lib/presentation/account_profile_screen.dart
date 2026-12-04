import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import 'subscription_plans_screen.dart';
import 'widgets/app_surface.dart';

/// شاشة إدارة الحساب والملف الشخصي والأمان والاشتراك (مطابقة للصور المرجعية 1 و 2 و 3).
class AccountProfileScreen extends ConsumerStatefulWidget {
  const AccountProfileScreen({super.key});

  @override
  ConsumerState<AccountProfileScreen> createState() =>
      _AccountProfileScreenState();
}

class _AccountProfileScreenState extends ConsumerState<AccountProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _shopCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _companyEmailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _picker = ImagePicker();

  String? _avatarPath;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final storage = ref.read(secureStorageProvider);
    final bio = ref.read(biometricServiceProvider);
    final userKey = ref.read(activeUserKeyProvider);

    final localFields = await storage.readProfileFields(userKey);
    final localAvatar = await storage.readAvatarPath(userKey);
    final bioEnabled = await storage.isBiometricEnabled();
    final bioAvailable = await bio.isAvailable();

    _nameCtrl.text = localFields['owner_name'] ?? '';
    _shopCtrl.text = localFields['shop_name'] ?? '';
    _phoneCtrl.text = localFields['phone'] ?? '';
    _companyEmailCtrl.text = localFields['company_email'] ?? '';
    _addressCtrl.text = localFields['address'] ?? '';
    _avatarPath = localAvatar;

    // في الوضع السحابي: بيانات حساب المستخدم الحالي من Supabase لها الأولوية دائماً
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      try {
        final row = await client
            .from('merchants')
            .select()
            .eq('id', user.id)
            .maybeSingle();
        if (row != null) {
          final remoteOwner = (row['owner_name'] as String?) ?? '';
          final remoteShop = (row['shop_name'] as String?) ?? '';
          final remotePhone = (row['phone'] as String?) ?? '';
          if (remoteOwner.isNotEmpty) _nameCtrl.text = remoteOwner;
          if (remoteShop.isNotEmpty) _shopCtrl.text = remoteShop;
          if (remotePhone.isNotEmpty) _phoneCtrl.text = remotePhone;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _biometricEnabled = bioEnabled;
      _biometricAvailable = bioAvailable;
    });

    ref.read(merchantProfileProvider.notifier).state = MerchantProfileState(
      ownerName: _nameCtrl.text.trim(),
      shopName: _shopCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      companyEmail: _companyEmailCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      avatarPath: _avatarPath,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _shopCtrl.dispose();
    _phoneCtrl.dispose();
    _companyEmailCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickAvatar() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('التقاط صورة بالكاميرا'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('اختيار صورة من المعرض'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (_avatarPath != null && _avatarPath!.isNotEmpty)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.dangerColor(ctx),
                ),
                title: Text(
                  'حذف الصورة الحالية',
                  style: TextStyle(color: AppColors.dangerColor(ctx)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeAvatar();
                },
              ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 600,
    );
    if (picked == null || !mounted) return;

    final userKey = ref.read(activeUserKeyProvider);
    await ref.read(secureStorageProvider).saveAvatarPath(userKey, picked.path);
    setState(() => _avatarPath = picked.path);
    ref.read(merchantProfileProvider.notifier).state =
        ref.read(merchantProfileProvider).copyWith(avatarPath: picked.path);
  }

  Future<void> _removeAvatar() async {
    final userKey = ref.read(activeUserKeyProvider);
    await ref.read(secureStorageProvider).saveAvatarPath(userKey, null);
    if (!mounted) return;
    setState(() => _avatarPath = null);
    ref.read(merchantProfileProvider.notifier).state =
        ref.read(merchantProfileProvider).copyWith(clearAvatar: true);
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

  Future<void> _saveChanges() async {
    setState(() => _saving = true);
    try {
      final ownerName = _nameCtrl.text.trim();
      final shopName = _shopCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final companyEmail = _companyEmailCtrl.text.trim();
      final address = _addressCtrl.text.trim();

      final userKey = ref.read(activeUserKeyProvider);
      await ref.read(secureStorageProvider).saveProfileFields(
            userKey,
            ownerName: ownerName,
            shopName: shopName,
            phone: phone,
            companyEmail: companyEmail,
            address: address,
          );

      ref.read(merchantProfileProvider.notifier).state = MerchantProfileState(
        ownerName: ownerName,
        shopName: shopName,
        phone: phone,
        companyEmail: companyEmail,
        address: address,
        avatarPath: _avatarPath,
      );

      final client = SupabaseConfig.clientOrNull;
      final user = client?.auth.currentUser;
      if (client != null && user != null) {
        final unit = ref.read(currencyUnitProvider);
        final source = ref.read(pricingSourceProvider);
        final base22Mru = ref.read(base22MruProvider);
        final isDark = ref.read(isDarkModeProvider);
        await client.from('merchants').upsert({
          'id': user.id,
          'shop_name': shopName,
          'owner_name': ownerName,
          'phone': phone,
          'currency_type': unit == CurrencyUnit.mro ? 'MRO' : 'MRU',
          'pricing_source': source == PricingSource.api ? 'API' : 'MANUAL',
          'manual_price_22k_mru': base22Mru.toString(),
          'dark_mode': isDark,
        });
      }

      _snack('تم حفظ التغييرات بنجاح.');
    } catch (e) {
      _snack('تم الحفظ محلياً (تعذّرت المزامنة: $e)');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openSubscriptionPlans() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SubscriptionPlansScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseConfig.clientOrNull?.auth.currentUser;
    final localEmail = ref.watch(localActiveEmailProvider);
    final sub = ref.watch(mySubscriptionProvider).valueOrNull;
    final displayEmail = user?.email ?? localEmail ?? 'الوضع المحلي';
    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (_shopCtrl.text.trim().isNotEmpty
            ? _shopCtrl.text.trim()
            : 'محل عيار الذهب');
    final initial =
        displayName.isNotEmpty ? displayName.characters.first.toUpperCase() : 'ع';
    final hasValidAvatar =
        _avatarPath != null && _avatarPath!.isNotEmpty && File(_avatarPath!).existsSync();

    final statusLabel = sub == null
        ? 'مجاني'
        : (sub.hasAccess ? '${sub.planLabel} (نشط)' : 'منتهي');
    final expiresLabel = sub != null
        ? DateFormat('dd/MM/yyyy', 'en_US').format(sub.endsAt)
        : 'مدى الحياة';

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                // 1. بطاقة الرأس العلوي
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.chevron_left_rounded, size: 28),
                      ),
                      const AppIconBadge(
                        icon: Icons.person_outline_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'إدارة الحساب والاشتراك',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 2. الصورة الرمزية الكبيرة + زر إضافة/حذف الصورة
                Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      GestureDetector(
                        onTap: _pickAvatar,
                        child: Container(
                          width: 98,
                          height: 98,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                            border: Border.all(
                              color: AppColors.cardBg(context),
                              width: 4,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1F0F172A),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                            image: hasValidAvatar
                                ? DecorationImage(
                                    image: FileImage(File(_avatarPath!)),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: hasValidAvatar
                              ? null
                              : Text(
                                  initial,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: -2,
                        child: GestureDetector(
                          onTap: hasValidAvatar ? _removeAvatar : _pickAvatar,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: hasValidAvatar
                                  ? const Color(0xFFFEE2E2)
                                  : AppColors.primarySoft(context),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.cardBg(context),
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              hasValidAvatar
                                  ? Icons.delete_outline_rounded
                                  : Icons.camera_alt_outlined,
                              size: 17,
                              color: hasValidAvatar
                                  ? AppColors.danger
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.recessedBg(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          size: 15,
                          color: AppColors.textMuted(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          displayEmail,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // 3. بطاقة المعلومات الشخصية
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          AppIconBadge(
                            icon: Icons.person_outline_rounded,
                            color: AppColors.primary,
                            size: 36,
                            iconSize: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'المعلومات الشخصية',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: AppColors.cardBorder(context)),
                      const SizedBox(height: 14),
                      const _ProfileLabel('الاسم الكامل'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'اسم التاجر',
                          prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _ProfileLabel('اسم المحل'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _shopCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'محل عيار الذهب',
                          prefixIcon: Icon(Icons.storefront_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _ProfileLabel('البريد الإلكتروني'),
                      const SizedBox(height: 6),
                      TextField(
                        enabled: false,
                        controller: TextEditingController(text: displayEmail),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                          suffixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 4. بطاقة معلومات التقارير الاختيارية (مطابقة للصورة 2)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft(context),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'هذه المعلومات اختيارية، وفي حال تعبئتها ستظهر على الفواتير والتقارير المصدّرة.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _ProfileLabel('رقم الهاتف'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          hintText: '+222 00 00 00 00',
                          prefixIcon: Icon(Icons.phone_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _ProfileLabel('بريد المحل / الشركة'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _companyEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          hintText: 'shop@example.com',
                          prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _ProfileLabel('العنوان'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _addressCtrl,
                        decoration: const InputDecoration(
                          hintText: 'نواكشوط، موريتانيا',
                          prefixIcon: Icon(Icons.business_outlined, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 5. بطاقة الأمان (مطابقة للصورة 3)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          AppIconBadge(
                            icon: Icons.lock_outline_rounded,
                            color: AppColors.primary,
                            size: 36,
                            iconSize: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'الأمان',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: AppColors.cardBorder(context)),
                      const SizedBox(height: 14),
                      AppRecessedBox(
                        child: Row(
                          children: [
                            const AppIconBadge(
                              icon: Icons.fingerprint_rounded,
                              color: AppColors.primary,
                              size: 40,
                              iconSize: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'القفل بالبصمة / الوجه',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'افتح التطبيق باستخدام البصمة أو التعرف على الوجه',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _biometricEnabled,
                              activeTrackColor: AppColors.primary,
                              onChanged: _toggleBiometric,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          if (user != null) {
                            await ref.read(authRepositoryProvider).signOut();
                          } else {
                            await ref
                                .read(secureStorageProvider)
                                .clearSessionToken();
                          }
                          ref.read(merchantProfileProvider.notifier).state =
                              const MerchantProfileState();
                          ref.read(localActiveEmailProvider.notifier).state =
                              null;
                          ref.read(localAuthenticatedProvider.notifier).state =
                              false;
                          ref.invalidate(activeUserKeyProvider);
                          ref.invalidate(appDatabaseProvider);
                          ref.invalidate(syncServiceProvider);
                          ref.invalidate(mySubscriptionProvider);
                          if (context.mounted) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                        icon: Icon(
                          Icons.logout_rounded,
                          color: AppColors.dangerColor(context),
                        ),
                        label: Text(
                          'تسجيل الخروج',
                          style: TextStyle(
                            color: AppColors.dangerColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 6. بطاقة الاشتراك (مطابقة للصورة 3)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          AppIconBadge(
                            icon: Icons.workspace_premium_rounded,
                            color: Color(0xFF8B5CF6),
                            size: 36,
                            iconSize: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'الاشتراك',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: AppColors.cardBorder(context)),
                      const SizedBox(height: 14),
                      AppRecessedBox(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'الحالة',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardBg(context),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: AppColors.cardBorder(context),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'ينتهي في',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  expiresLabel,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _openSubscriptionPlans,
                        icon: const Icon(Icons.workspace_premium_rounded),
                        label: const Text('تفعيل / ترقية الاشتراك'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // زر حفظ التغييرات العائم في الأسفل (مطابق للصور 1، 2، 3)
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44C89B1E),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveChanges,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: const Text('حفظ التغييرات'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileLabel extends StatelessWidget {
  const _ProfileLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textMuted(context),
      ),
    );
  }
}
