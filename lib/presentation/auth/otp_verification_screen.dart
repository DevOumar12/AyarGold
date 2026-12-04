import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinput/pinput.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';

/// شاشة إدخال رمز التحقق المكون من 6 أرقام (Pinput) مع مؤقت تنازلي وإعادة إرسال.
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.recipient,
    required this.channel,
    required this.purpose,
    this.initialSeconds = 180,
  });

  final String recipient;
  final OtpChannel channel;
  final OtpPurpose purpose;
  final int initialSeconds;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _pinCtrl = TextEditingController();
  Timer? _timer;
  late int _secondsLeft;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.initialSeconds;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pinCtrl.dispose();
    super.dispose();
  }

  String _formatCountdown(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _verify(String code) async {
    if (code.length != 6) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      var verified = true;
      if (SupabaseConfig.isInitialized) {
        verified = await ref.read(authRepositoryProvider).verifyOtp(
              recipient: widget.recipient,
              purpose: widget.purpose,
              code: code,
            );
      }
      if (!mounted) return;
      if (verified) {
        if (widget.purpose == OtpPurpose.signup) {
          await ref
              .read(secureStorageProvider)
              .saveSessionToken('local_session');
          if (!SupabaseConfig.isInitialized) {
            ref.read(localActiveEmailProvider.notifier).state =
                widget.recipient.trim().toLowerCase();
          }
          ref.read(localAuthenticatedProvider.notifier).state = true;
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.purpose == OtpPurpose.resetPassword
                  ? 'تم التحقق بنجاح، يمكنك الآن تسجيل الدخول.'
                  : 'تم تأكيد الحساب بنجاح.',
            ),
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on AuthFailure catch (e) {
      final suffix = e.remainingAttempts != null
          ? ' (المحاولات المتبقية: ${e.remainingAttempts})'
          : '';
      setState(() => _error = '${e.message}$suffix');
      _pinCtrl.clear();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      var ttl = 180;
      if (SupabaseConfig.isInitialized) {
        ttl = await ref.read(authRepositoryProvider).sendOtp(
              recipient: widget.recipient,
              channel: widget.channel,
              purpose: widget.purpose,
            );
      }
      if (!mounted) return;
      setState(() => _secondsLeft = ttl);
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إعادة إرسال رمز التحقق.')),
      );
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(
      width: 48,
      height: 56,
      textStyle: TextStyle(
        fontFamily: AppColors.fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary(context),
      ),
      decoration: BoxDecoration(
        color: AppColors.recessedBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyWith(
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary, width: 1.8),
      ),
    );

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
                    icon: Icons.verified_user_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'التحقق من الرمز (OTP)',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 2. بطاقة إدخال الرمز
            AppCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft(context),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.pin_outlined,
                        color: AppColors.primary,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'أدخل رمز التحقق',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'أرسلنا رمزاً من 6 أرقام إلى:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.recessedBg(context),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.recipient,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Center(
                      child: Pinput(
                        controller: _pinCtrl,
                        length: 6,
                        autofocus: true,
                        defaultPinTheme: defaultPinTheme,
                        focusedPinTheme: focusedPinTheme,
                        onCompleted: _verify,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerColor(context)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.dangerColor(context),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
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
                      onPressed: _verifying
                          ? null
                          : () => _verify(_pinCtrl.text.trim()),
                      child: _verifying
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text('تأكيد الرمز'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: _secondsLeft > 0
                        ? Text(
                            'إعادة الإرسال متاحة بعد ${_formatCountdown(_secondsLeft)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted(context),
                            ),
                          )
                        : TextButton(
                            onPressed: _resending ? null : _resend,
                            child: Text(
                              _resending
                                  ? 'جاري الإرسال...'
                                  : 'إعادة إرسال الرمز',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
