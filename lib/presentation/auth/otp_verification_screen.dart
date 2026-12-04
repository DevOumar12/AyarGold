import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pinput/pinput.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';

/// شاشة إدخال رمز التحقق المكون من 6 أرقام (Pinput) مع مؤقت تنازلي 3 دقائق (FR-UI-01).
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
      final verified = await ref.read(authRepositoryProvider).verifyOtp(
            recipient: widget.recipient,
            purpose: widget.purpose,
            code: code,
          );
      if (!mounted) return;
      if (verified) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم التحقق بنجاح')),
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
      final ttl = await ref.read(authRepositoryProvider).sendOtp(
            recipient: widget.recipient,
            channel: widget.channel,
            purpose: widget.purpose,
          );
      if (!mounted) return;
      setState(() => _secondsLeft = ttl);
      _startTimer();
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
      height: 58,
      textStyle: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.gold,
      ),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.darkBorder),
      ),
    );

    return Theme(
      data: buildDarkTheme(),
      child: Scaffold(
        appBar: AppBar(title: const Text('التحقق بالرمز (OTP)')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'أدخل الرمز المكون من 6 أرقام المرسل إلى:',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.darkMuted),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.recipient,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 32),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Pinput(
                    controller: _pinCtrl,
                    length: 6,
                    autofocus: true,
                    defaultPinTheme: defaultPinTheme,
                    focusedPinTheme: defaultPinTheme.copyDecorationWith(
                      border: Border.all(color: AppColors.gold, width: 1.8),
                    ),
                    onCompleted: _verify,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _secondsLeft > 0
                      ? 'صلاحية الرمز تنتهي خلال ${_formatCountdown(_secondsLeft)}'
                      : 'انتهت صلاحية الرمز',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _secondsLeft > 0
                        ? AppColors.darkMuted
                        : Colors.redAccent,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _verifying ? null : () => _verify(_pinCtrl.text),
                  child: _verifying
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.ink,
                          ),
                        )
                      : const Text('تأكيد الرمز'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: (_resending || _secondsLeft > 120) ? null : _resend,
                  child: _resending
                      ? const Text('جاري إعادة الإرسال...')
                      : const Text('إعادة إرسال الرمز'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
