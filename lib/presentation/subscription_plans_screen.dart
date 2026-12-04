import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import 'support_screen.dart';
import 'widgets/app_surface.dart';

/// صفحة باقات الاشتراك (شهري 500 MRU / سنوي 5,000 MRU) مستوحاة من التصميم المرجعي.
class SubscriptionPlansScreen extends ConsumerStatefulWidget {
  const SubscriptionPlansScreen({super.key});

  @override
  ConsumerState<SubscriptionPlansScreen> createState() =>
      _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState
    extends ConsumerState<SubscriptionPlansScreen> {
  static const _wallets = <String>['بنكيلي', 'مصرفي', 'سداد', 'كليك'];

  Future<void> _openPlanCheckoutSheet({
    required String planTitle,
    required String priceMru,
    required String priceMro,
  }) async {
    var selectedWallet = _wallets.first;
    String? receiptPath;
    final picker = ImagePicker();
    final profile = ref.read(merchantProfileProvider);
    final email = SupabaseConfig.clientOrNull?.auth.currentUser?.email ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => SafeArea(
          child: Padding(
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
                  Row(
                    children: [
                      const AppIconBadge(
                        icon: Icons.workspace_premium_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              planTitle,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '$priceMru أوقية جديدة ($priceMro أوقية قديمة)',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // اختيار المحفظة المحلية
                  Text(
                    '1. اختر المحفظة المحلية للدفع:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted(ctx),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final w in _wallets)
                        ChoiceChip(
                          label: Text(w),
                          selected: selectedWallet == w,
                          onSelected: (_) => setLocal(() => selectedWallet = w),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // رقم التحويل مع زر النسخ
                  AppRecessedBox(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'رقم التحويل ($selectedWallet)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted(ctx),
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                SupportScreen.whatsappDisplay,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () async {
                            await Clipboard.setData(
                              const ClipboardData(
                                text: SupportScreen.whatsappDigits,
                              ),
                            );
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('تم نسخ رقم التحويل بنجاح.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('نسخ'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // اختيار صورة الإيصال (اختياري للمعاينة قبل الإرسال)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await picker.pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 85,
                      );
                      if (picked != null) {
                        setLocal(() => receiptPath = picked.path);
                      }
                    },
                    icon: Icon(
                      receiptPath != null
                          ? Icons.check_circle_rounded
                          : Icons.receipt_long_outlined,
                      color: receiptPath != null
                          ? AppColors.okColor(ctx)
                          : AppColors.primary,
                    ),
                    label: Text(
                      receiptPath != null
                          ? 'تم إرفاق صورة الإيصال (اضغط للتغيير)'
                          : 'إرفاق صورة الإيصال (اختياري)',
                    ),
                  ),
                  if (receiptPath != null && File(receiptPath!).existsSync()) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(receiptPath!),
                        height: 120,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // زر الإرسال والتفعيل عبر واتساب
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(54),
                    ),
                    onPressed: () async {
                      final shopInfo = profile.shopName.isNotEmpty
                          ? profile.shopName
                          : profile.ownerName;
                      final msg = StringBuffer()
                        ..writeln('مرحباً، أرغب في تفعيل اشتراك تطبيق عيار الذهب:')
                        ..writeln('• الباقة: $planTitle ($priceMru MRU)')
                        ..writeln('• وسيلة الدفع: $selectedWallet')
                        ..writeln(
                          shopInfo.isNotEmpty ? '• المحل: $shopInfo' : '',
                        )
                        ..writeln(email.isNotEmpty ? '• الحساب: $email' : '')
                        ..writeln('سأرسل صورة إيصال الدفع الآن.');

                      final uri = Uri.parse(
                        'https://wa.me/${SupportScreen.whatsappDigits}?text=${Uri.encodeComponent(msg.toString().trim())}',
                      );
                      Navigator.pop(ctx);
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    icon: const Icon(Icons.chat_rounded),
                    label: const Text('إرسال الإيصال وتفعيل الاشتراك'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D12),
      body: Stack(
        children: [
          // الخلفية المتدرجة العلوية الداكنة بلمسة ذهبية فاخرة
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.35),
                  radius: 1.05,
                  colors: [
                    Color(0x55C89B1E),
                    Color(0x281B253A),
                    Color(0xFF0A0D12),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),

          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                // 1. الشريط العلوي: زر رجوع + شعار التطبيق في الزاوية
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A160B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 2. أيقونة التاج الذهبية البارزة
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Color(0xFFE5BD43), Color(0xFFA67C0D)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 34,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      size: 48,
                      color: Color(0xFF141108),
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // 3. العنوان الرئيسي والوصف (مطابق لأسلوب الصورة المرجعية)
                const Text(
                  'اشترك في عيار الذهب',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'ادفع اشتراكك عبر المحافظ المحلية (بنكيلي، مصرفي، سداد، كليك)، ثم أرسل صورة الإيصال. يتفعّل الاشتراك خلال دقائق بعد مراجعة الإيصال.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.65,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),

                const SizedBox(height: 30),

                // 4. بطاقة الاشتراك الشهري (500 أوقية جديدة)
                _PlanActionCard(
                  backgroundColor: const Color(0xFF2B1C08),
                  borderColor: const Color(0x66D4AF37),
                  icon: Icons.workspace_premium_rounded,
                  iconColor: const Color(0xFFE5BD43),
                  title: 'الاشتراك الشهري',
                  subtitle: '500 أوقية جديدة / شهر • وصول كامل لجميع المزايا',
                  onTap: () => _openPlanCheckoutSheet(
                    planTitle: 'الاشتراك الشهري',
                    priceMru: '500',
                    priceMro: '5,000',
                  ),
                ),

                const SizedBox(height: 16),

                // 5. بطاقة الاشتراك السنوي (5,000 أوقية جديدة)
                _PlanActionCard(
                  backgroundColor: const Color(0xFF0A2E14),
                  borderColor: const Color(0x6622C55E),
                  icon: Icons.verified_rounded,
                  iconColor: const Color(0xFF4ADE80),
                  title: 'الاشتراك السنوي',
                  subtitle: '5,000 أوقية جديدة / سنة • وفّر شهرين مجاناً (1,000 MRU)',
                  badgeText: 'الأوفر',
                  onTap: () => _openPlanCheckoutSheet(
                    planTitle: 'الاشتراك السنوي',
                    priceMru: '5,000',
                    priceMro: '50,000',
                  ),
                ),

                const SizedBox(height: 28),

                // 6. ملاحظة التفعيل ورابط الدعم
                Text(
                  'للاستفسار أو المساعدة الفورية في التفعيل عبر واتساب:',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SupportScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.support_agent_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    label: const Text(
                      'تواصل مع الدعم الفني (+222 31 09 41 42)',
                      style: TextStyle(
                        fontSize: 13,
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
    );
  }
}

class _PlanActionCard extends StatelessWidget {
  const _PlanActionCard({
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.onTap,
  });

  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? badgeText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 30),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (badgeText != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: iconColor.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                badgeText!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: iconColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_left_rounded,
                  color: Colors.white.withValues(alpha: 0.75),
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
