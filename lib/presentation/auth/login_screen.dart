import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

/// شاشة تسجيل الدخول بتصميم ذهبي عصري متناسق مع الوضعين الفاتح والداكن.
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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. الشعار والعنوان
                    Center(
                      child: Container(
                        width: 84,
                        height: 84,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft(context),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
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
                      'سجّل الدخول لإدارة حسابات ومبيعات الذهب',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted(context),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 2. بطاقة النموذج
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
                              prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                            ),
                            validator: (v) => (v == null || !v.contains('@'))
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
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (v) => (v == null || v.length < 6)
                                ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل'
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ForgotPasswordScreen(),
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
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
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
                              label: const Text('الدخول بالبصمة / الوجه'),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 3. رابط إنشاء حساب جديد
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
