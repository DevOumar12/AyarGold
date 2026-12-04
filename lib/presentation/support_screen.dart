import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import 'widgets/app_surface.dart';

/// صفحة الدعم الفني (مطابقة للقطة الشاشة الخامسة) مع زر واتساب مباشر للرقم +22231094142.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const whatsappDisplay = '+222 31 09 41 42';
  static const whatsappDigits = '22231094142';

  Future<void> _openWhatsApp(BuildContext context) async {
    final uri = Uri.parse(
      'https://wa.me/$whatsappDigits?text=${Uri.encodeComponent('مرحباً، أحتاج مساعدة في تطبيق عيار الذهب.')}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّر فتح واتساب. الرقم المباشر: $whatsappDisplay'),
        ),
      );
    }
  }

  static void showAppGuideSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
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
                      icon: Icons.menu_book_rounded,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'دليل استخدام عيار الذهب',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _GuideStep(
                  number: '1',
                  title: 'الشراء السريع (+)',
                  body:
                      'اضغط زر (+) في الشريط السفلي، أدخل الوزن بالغرام والعيار المقاس ليُحسب السعر تلقائياً حسب عيار 22.',
                ),
                const SizedBox(height: 12),
                const _GuideStep(
                  number: '2',
                  title: 'إتمام وتقسيم الدفع',
                  body:
                      'اختر وسيلة الدفع (نقداً، بنكيلي، مصرفي، سداد، كليك، أو آجل)، ويمكنك إضافة وسيلة أخرى لتقسيم المبلغ وإرفاق صورة الإيصال.',
                ),
                const SizedBox(height: 12),
                const _GuideStep(
                  number: '3',
                  title: 'إدارة الدفعات والسبائك',
                  body:
                      'تابع الوزن المجمع والعيار المتوسط الموزون لكل سبيكة، وعند البيع أغلق الدفعة لحساب صافي الربح وتصدير تقرير PDF.',
                ),
                const SizedBox(height: 12),
                const _GuideStep(
                  number: '4',
                  title: 'دفتر العملاء والديون',
                  body:
                      'اضغط على أي عميل لعرض كشف حسابه التفصيلي، تسوية الرصيد، أو مشاركة كشف الحساب بصيغة PDF.',
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('فهمت'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. بطاقة الرأس العلوي
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left_rounded, size: 28),
                  ),
                  const AppIconBadge(
                    icon: Icons.support_agent_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'الدعم الفني',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 2. البطاقة الزرقاء الترحيبية (مطابقة للقطة الشاشة 5)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF4F73F8), Color(0xFF355AE8)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x3D3B63F6),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'تحتاج مساعدة؟',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'راسلنا مباشرة على واتساب وسنرشدك خطوة بخطوة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      whatsappDisplay,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 3. بطاقة أزرار التواصل والدليل
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _openWhatsApp(context),
                    icon: const Icon(Icons.chat_rounded),
                    label: const Text('تواصل معنا عبر واتساب'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => showAppGuideSheet(context),
                    icon: const Icon(
                      Icons.menu_book_outlined,
                      color: AppColors.primary,
                    ),
                    label: const Text('الذهاب إلى دليل التطبيق'),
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

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.title,
    required this.body,
  });

  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AppRecessedBox(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted(context),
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
