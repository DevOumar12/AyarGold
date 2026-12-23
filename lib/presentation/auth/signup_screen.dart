import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';

/// شاشة إنشاء حساب تاجر جديد عبر Gmail أو iCloud أو البريد الإلكتروني مباشرة (بدون رمز تحقق OTP).
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  bool _oauthLoading = false;
  String? _error;

  @override
  void dispose() {
    _shopCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  double _passwordStrength(String pass) {
    if (pass.isEmpty) return 0;
    var score = 0.0;
    if (pass.length >= 8) score += 0.35;
    if (RegExp(r'[A-Z]').hasMatch(pass)) score += 0.2;
    if (RegExp(r'[0-9]').hasMatch(pass)) score += 0.25;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(pass)) score += 0.2;
    return score.clamp(0.0, 1.0);
  }

  Future<void> _signUpWithProvider({required bool isGoogle}) async {
    setState(() {
      _oauthLoading = true;
      _error = null;
    });
    try {
      ref.read(merchantProfileProvider.notifier).state =
          const MerchantProfileState();
      if (SupabaseConfig.isInitialized) {
        final repo = ref.read(authRepositoryProvider);
        if (isGoogle) {
          await repo.signInWithGoogle();
        } else {
          await repo.signInWithApple();
        }
      } else {
        final fallbackEmail =
            isGoogle ? 'google_user@gmail.com' : 'apple_user@icloud.com';
        final storage = ref.read(secureStorageProvider);
        await storage.saveLastEmail(fallbackEmail);
        await storage.saveSessionToken('local_session');
        ref.read(localActiveEmailProvider.notifier).state = fallbackEmail;
        ref.invalidate(activeUserKeyProvider);
        ref.invalidate(appDatabaseProvider);
        ref.read(localAuthenticatedProvider.notifier).state = true;
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _oauthLoading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cleanEmail = _emailCtrl.text.trim().toLowerCase();
      final storage = ref.read(secureStorageProvider);
      var newUserKey = cleanEmail;
      var hasSession = true;

      if (SupabaseConfig.isInitialized) {
        final repo = ref.read(authRepositoryProvider);
        final res = await repo.signUp(
          email: cleanEmail,
          password: _passwordCtrl.text,
          shopName: _shopCtrl.text,
          ownerName: _ownerCtrl.text,
          phone: _phoneCtrl.text,
        );
        newUserKey = res.user.id;
        hasSession = res.hasSession;
      }

      // حفظ بيانات الحساب الجديد تحت معرّفه الخاص فقط
      await storage.saveProfileFields(
        newUserKey,
        ownerName: _ownerCtrl.text.trim(),
        shopName: _shopCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        companyEmail: cleanEmail,
        address: '',
      );
      await storage.saveLastEmail(cleanEmail);
      ref.read(merchantProfileProvider.notifier).state = MerchantProfileState(
        ownerName: _ownerCtrl.text.trim(),
        shopName: _shopCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        companyEmail: cleanEmail,
      );

      if (!SupabaseConfig.isInitialized) {
        await storage.saveSessionToken('local_session');
        ref.read(localActiveEmailProvider.notifier).state = cleanEmail;
        ref.invalidate(activeUserKeyProvider);
        ref.invalidate(appDatabaseProvider);
        ref.read(localAuthenticatedProvider.notifier).state = true;
      } else if (hasSession) {
        ref.invalidate(activeUserKeyProvider);
        ref.invalidate(appDatabaseProvider);
        ref.invalidate(syncServiceProvider);
        ref.invalidate(mySubscriptionProvider);
      }

      if (!mounted) return;

      if (SupabaseConfig.isInitialized && !hasSession) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تم إنشاء الحساب. يرجى تسجيل الدخول أو تفعيل الدخول الفوري من إعدادات Supabase.',
            ),
          ),
        );
        Navigator.of(context).pop();
        return;
      }

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AuthState>>(authStateProvider, (_, next) {
      final authState = next.valueOrNull;
      if (authState?.event == AuthChangeEvent.signedIn &&
          authState?.session != null &&
          mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    final strength = _passwordStrength(_passwordCtrl.text);
    final strengthColor = strength < 0.4
        ? AppColors.dangerColor(context)
        : strength < 0.75
            ? AppColors.primary
            : AppColors.okColor(context);
    final strengthLabel = strength < 0.4
        ? 'ضعيفة'
        : strength < 0.75
            ? 'متوسطة'
            : 'قوية';
    final busy = _loading || _oauthLoading;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // 1. بطاقة الرأس العلوي
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const AppIconBadge(
                    icon: Icons.person_add_alt_1_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'إنشاء حساب جديد',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. إنشاء حساب سريع عبر Gmail أو iCloud
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'إنشاء حساب سريع',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: busy
                          ? null
                          : () => _signUpWithProvider(isGoogle: true),
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: AppColors.recessedBg(context),
                        foregroundColor:
                            Theme.of(context).colorScheme.onSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: AppColors.cardBorder(context)),
                        ),
                      ),
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                      label: const Text(
                        'إنشاء حساب عبر Gmail (Google)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: busy
                          ? null
                          : () => _signUpWithProvider(isGoogle: false),
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor:
                            isDark ? Colors.white : const Color(0xFF111318),
                        foregroundColor:
                            isDark ? const Color(0xFF111318) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.apple_rounded, size: 22),
                      label: const Text(
                        'إنشاء حساب عبر iCloud (Apple)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(child: Divider(color: AppColors.cardBorder(context))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'أو بالبريد الإلكتروني مباشرة',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
                Expanded(child: Divider(color: AppColors.cardBorder(context))),
              ],
            ),

            const SizedBox(height: 14),

            // 3. بطاقة النموذج
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _AuthLabel('اسم المحل'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _shopCtrl,
                      decoration: const InputDecoration(
                        hintText: 'محل عيار الذهب',
                        prefixIcon: Icon(Icons.storefront_outlined, size: 20),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل اسم المحل'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    const _AuthLabel('اسم التاجر'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _ownerCtrl,
                      decoration: const InputDecoration(
                        hintText: 'الاسم الكامل',
                        prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل اسم التاجر'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    const _AuthLabel('رقم الهاتف'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        hintText: '+222 00 00 00 00',
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _AuthLabel('البريد الإلكتروني'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        hintText: 'merchant@example.com',
                        prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                      ),
                      validator: (v) => (v == null || !v.contains('@'))
                          ? 'أدخل بريداً إلكترونياً صحيحاً'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    const _AuthLabel('كلمة المرور'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscure,
                      textDirection: TextDirection.ltr,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: '6 أحرف على الأقل',
                        prefixIcon:
                            const Icon(Icons.lock_outline_rounded, size: 20),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'كلمة المرور قصيرة جداً (6 أحرف على الأقل)'
                          : null,
                    ),
                    if (_passwordCtrl.text.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: strength,
                                minHeight: 6,
                                backgroundColor: AppColors.recessedBg(context),
                                color: strengthColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            strengthLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: strengthColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.dangerColor(context)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dangerColor(context),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x44C89B1E),
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: FilledButton(
                        onPressed: busy ? null : _submit,
                        child: _loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('إنشاء الحساب والدخول'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthLabel extends StatelessWidget {
  const _AuthLabel(this.text);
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
