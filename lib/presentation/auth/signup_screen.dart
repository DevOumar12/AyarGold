import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';
import 'otp_verification_screen.dart';

/// شاشة إنشاء حساب تاجر جديد مع مؤشر قوة كلمة المرور والانتقال لرمز التحقق OTP.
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

      var ttl = 180;
      if (SupabaseConfig.isInitialized) {
        final repo = ref.read(authRepositoryProvider);
        final user = await repo.signUp(
          email: cleanEmail,
          password: _passwordCtrl.text,
          shopName: _shopCtrl.text,
          ownerName: _ownerCtrl.text,
          phone: _phoneCtrl.text,
        );
        newUserKey = user.id;
        ttl = await repo.sendOtp(
          recipient: cleanEmail,
          channel: OtpChannel.email,
          purpose: OtpPurpose.signup,
          userId: user.id,
        );
      }

      // حفظ بيانات الحساب الجديد تحت معرّفه الخاص فقط (بدون المساس بأي حساب آخر)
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

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OtpVerificationScreen(
            recipient: cleanEmail,
            channel: OtpChannel.email,
            purpose: OtpPurpose.signup,
            initialSeconds: ttl,
            userId: SupabaseConfig.isInitialized ? newUserKey : null,
            autoSignInPassword: _passwordCtrl.text,
          ),
        ),
      );
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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

            // 2. بطاقة النموذج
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
                        hintText: '8 أحرف على الأقل',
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
                            : const Text('متابعة وإرسال رمز التحقق'),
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
