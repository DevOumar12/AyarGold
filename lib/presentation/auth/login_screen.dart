import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

/// شاشة تسجيل الدخول بتصميم ذهبي عصري مع أزرار الدخول السريع عبر Gmail و iCloud أسفل الصفحة.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.onAuthenticated});

  final VoidCallback? onAuthenticated;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  String? _oauthProvider; // 'google' | 'apple' | null
  bool _biometricReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initSavedState();
  }

  Future<void> _initSavedState() async {
    final storage = ref.read(secureStorageProvider);
    final bio = ref.read(biometricServiceProvider);
    final lastEmail = await storage.readLastEmail();
    final bioEnabled = await storage.isBiometricEnabled();
    final bioAvailable = await bio.isAvailable();
    if (!mounted) return;
    if (lastEmail != null && lastEmail.isNotEmpty) {
      _emailCtrl.text = lastEmail;
    }
    setState(() => _biometricReady = bioEnabled && bioAvailable);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cleanEmail = _emailCtrl.text.trim().toLowerCase();
      // تصفير بيانات الملف الشخصي المحملة في الذاكرة قبل الدخول لحساب جديد
      ref.read(merchantProfileProvider.notifier).state =
          const MerchantProfileState();

      if (SupabaseConfig.isInitialized) {
        await ref.read(authRepositoryProvider).signIn(
              email: cleanEmail,
              password: _passwordCtrl.text,
            );
        // إعادة بناء قاعدة البيانات المعزولة للمستخدم الجديد قبل سحب بياناته من السحابة
        ref.invalidate(activeUserKeyProvider);
        ref.invalidate(appDatabaseProvider);
        ref.invalidate(syncServiceProvider);
        ref.invalidate(mySubscriptionProvider);
        await ref.read(syncServiceProvider).pullFromCloud();
      } else {
        // تسجيل دخول محلي معزول حسب البريد الإلكتروني
        final storage = ref.read(secureStorageProvider);
        await storage.saveLastEmail(cleanEmail);
        await storage.saveSessionToken('local_session');
        ref.read(localActiveEmailProvider.notifier).state = cleanEmail;
        ref.invalidate(activeUserKeyProvider);
        ref.invalidate(appDatabaseProvider);
      }
      if (!mounted) return;
      ref.read(localAuthenticatedProvider.notifier).state = true;
      widget.onAuthenticated?.call();
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signInWithProvider({required bool isGoogle}) async {
    setState(() {
      _oauthProvider = isGoogle ? 'google' : 'apple';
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
        if (!mounted) return;
        ref.read(localAuthenticatedProvider.notifier).state = true;
        widget.onAuthenticated?.call();
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _oauthProvider = null);
    }
  }

  Future<void> _unlockWithBiometric() async {
    final ok = await ref.read(biometricServiceProvider).authenticate();
    if (!mounted) return;
    if (ok) {
      final storage = ref.read(secureStorageProvider);
      final token = await storage.readSessionToken();
      final lastEmail = await storage.readLastEmail();
      if (token != null || !SupabaseConfig.isInitialized) {
        ref.read(merchantProfileProvider.notifier).state =
            const MerchantProfileState();
        if (!SupabaseConfig.isInitialized && lastEmail != null) {
          ref.read(localActiveEmailProvider.notifier).state =
              lastEmail.trim().toLowerCase();
        }
        ref.read(localAuthenticatedProvider.notifier).state = true;
        widget.onAuthenticated?.call();
      } else {
        setState(
          () => _error = 'يرجى تسجيل الدخول بكلمة المرور أولاً لتفعيل الجلسة.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _oauthProvider != null;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. الشعار والعنوان الترحيبي
                              Center(
                                child: Image.asset(
                                  'assets/images/logo_transparent.png',
                                  height: 112,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'مرحباً بعودتك',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'سجّل الدخول لإدارة محلك ومخزون الذهب بسهولة',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 22),

                              // 2. بطاقة الدخول بالبريد الإلكتروني وكلمة المرور
                              AppCard(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'البريد الإلكتروني',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: _emailCtrl,
                                      keyboardType: TextInputType.emailAddress,
                                      textDirection: TextDirection.ltr,
                                      decoration: const InputDecoration(
                                        hintText: 'merchant@example.com',
                                        prefixIcon: Icon(
                                          Icons.mail_outline_rounded,
                                          size: 20,
                                        ),
                                      ),
                                      validator: (v) =>
                                          (v == null || !v.contains('@'))
                                              ? 'يرجى إدخال بريد إلكتروني صحيح'
                                              : null,
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'كلمة المرور',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: _passwordCtrl,
                                      obscureText: _obscure,
                                      textDirection: TextDirection.ltr,
                                      decoration: InputDecoration(
                                        hintText: '••••••••',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                          size: 20,
                                        ),
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.length < 6)
                                              ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل'
                                              : null,
                                    ),
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const ForgotPasswordScreen(),
                                          ),
                                        ),
                                        child: const Text(
                                          'نسيت كلمة المرور؟',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_error != null) ...[
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.dangerColor(context)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          _error!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color:
                                                AppColors.dangerColor(context),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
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
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.5,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Text('تسجيل الدخول'),
                                      ),
                                    ),
                                    if (_biometricReady) ...[
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _unlockWithBiometric,
                                        icon: const Icon(
                                          Icons.fingerprint_rounded,
                                          color: AppColors.primary,
                                        ),
                                        label: const Text(
                                          'الدخول بالبصمة / الوجه',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),

                              // 3. رابط إنشاء حساب جديد
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'ليس لديك حساب بعد؟',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const SignUpScreen(),
                                      ),
                                    ),
                                    child: const Text(
                                      'إنشاء حساب جديد',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          // 4. قسم الدخول السريع عبر Gmail و iCloud أسفل الصفحة بأسلوب أنيق
                          Padding(
                            padding: const EdgeInsets.only(top: 22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Divider(
                                        color: AppColors.cardBorder(context),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Text(
                                        'أو المتابعة السريعة عبر',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textMuted(context),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        color: AppColors.cardBorder(context),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _SocialAuthTile(
                                        title: 'Gmail',
                                        subtitle: 'Google',
                                        isApple: false,
                                        busy: _oauthProvider == 'google',
                                        onTap: busy
                                            ? null
                                            : () => _signInWithProvider(
                                                  isGoogle: true,
                                                ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _SocialAuthTile(
                                        title: 'iCloud',
                                        subtitle: 'Apple',
                                        isApple: true,
                                        busy: _oauthProvider == 'apple',
                                        onTap: busy
                                            ? null
                                            : () => _signInWithProvider(
                                                  isGoogle: false,
                                                ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// بطاقة دخول سريع أنيقة لـ Gmail و iCloud أسفل صفحة تسجيل الدخول.
class _SocialAuthTile extends StatelessWidget {
  const _SocialAuthTile({
    required this.title,
    required this.subtitle,
    required this.isApple,
    required this.busy,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool isApple;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    final bg = isApple
        ? (isDark ? Colors.white : const Color(0xFF111318))
        : AppColors.cardBg(context);
    final fg = isApple
        ? (isDark ? const Color(0xFF111318) : Colors.white)
        : AppColors.textPrimary(context);
    final subColor = isApple
        ? fg.withValues(alpha: 0.65)
        : AppColors.textMuted(context);
    final borderColor = isApple
        ? (isDark ? Colors.white : const Color(0xFF232734))
        : AppColors.cardBorder(context);

    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: isApple
                      ? const Color(0x1F0F172A)
                      : const Color(0x0D0F172A),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: busy
                ? Center(
                    child: SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: fg,
                      ),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isApple
                              ? fg.withValues(alpha: 0.12)
                              : const Color(0xFFEA4335).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: isApple
                            ? Icon(Icons.apple_rounded, size: 22, color: fg)
                            : const Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFEA4335),
                                  height: 1.0,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: fg,
                                height: 1.15,
                              ),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: subColor,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
