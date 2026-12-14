import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/app_surface.dart';

/// شاشة إدخال رمز التحقق المكون من 6 أرقام (مبنية مباشرة بـ material_ui بدون تعارض Pinput)
/// مع مؤقت تنازلي 3 دقائق وإعادة إرسال.
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.recipient,
    required this.channel,
    required this.purpose,
    this.initialSeconds = 180,
    this.userId,
    this.autoSignInPassword,
  });

  final String recipient;
  final OtpChannel channel;
  final OtpPurpose purpose;
  final int initialSeconds;
  final String? userId;
  final String? autoSignInPassword;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final List<TextEditingController> _boxCtrls = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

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
    for (final c in _boxCtrls) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _currentCode => _boxCtrls.map((c) => c.text.trim()).join();

  void _clearBoxes() {
    for (final c in _boxCtrls) {
      c.clear();
    }
    if (mounted) _focusNodes.first.requestFocus();
  }

  void _onBoxChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');

    // دعم اللصق المباشر لـ 6 أرقام دفعة واحدة
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _boxCtrls[i].text = i < digits.length ? digits[i] : '';
      }
      final nextIdx = digits.length.clamp(0, 5);
      _focusNodes[nextIdx].requestFocus();
      setState(() {});
      if (_currentCode.length == 6) {
        _verify(_currentCode);
      }
      return;
    }

    if (digits.isEmpty) {
      _boxCtrls[index].text = '';
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
      setState(() {});
      return;
    }

    _boxCtrls[index].text = digits;
    _boxCtrls[index].selection = const TextSelection.collapsed(offset: 1);

    if (index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else {
      _focusNodes[index].unfocus();
    }
    setState(() {});

    if (_currentCode.length == 6) {
      _verify(_currentCode);
    }
  }

  String _formatCountdown(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _verify(String code) async {
    if (code.length != 6 || _verifying) return;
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
          if (SupabaseConfig.isInitialized) {
            final repo = ref.read(authRepositoryProvider);
            if (repo.currentUser == null &&
                widget.autoSignInPassword != null &&
                widget.autoSignInPassword!.isNotEmpty) {
              await repo.signIn(
                email: widget.recipient,
                password: widget.autoSignInPassword!,
              );
            }
          } else {
            await ref
                .read(secureStorageProvider)
                .saveSessionToken('local_session');
            ref.read(localActiveEmailProvider.notifier).state =
                widget.recipient.trim().toLowerCase();
            ref.read(localAuthenticatedProvider.notifier).state = true;
          }
          ref.invalidate(activeUserKeyProvider);
          ref.invalidate(appDatabaseProvider);
          ref.invalidate(syncServiceProvider);
          ref.invalidate(mySubscriptionProvider);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.purpose == OtpPurpose.resetPassword
                  ? 'تم التحقق بنجاح، يمكنك الآن تسجيل الدخول.'
                  : 'تم تأكيد الحساب وتسجيل الدخول بنجاح.',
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
      _clearBoxes();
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
              userId: widget.userId,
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

            // 2. بطاقة إدخال الرمز (6 مربعات أصلية بـ material_ui)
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 46,
                          height: 56,
                          child: TextField(
                            controller: _boxCtrls[index],
                            focusNode: _focusNodes[index],
                            autofocus: index == 0,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                              filled: true,
                              fillColor: AppColors.recessedBg(context),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: AppColors.cardBorder(context),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: AppColors.cardBorder(context),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.primary,
                                  width: 2,
                                ),
                              ),
                            ),
                            onChanged: (v) => _onBoxChanged(index, v),
                          ),
                        );
                      }),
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
                      onPressed: (_verifying || _currentCode.length != 6)
                          ? null
                          : () => _verify(_currentCode),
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
