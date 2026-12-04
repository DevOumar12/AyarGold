import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../core/providers.dart';
import '../core/theme.dart';
import '../data/services/subscription_service.dart';

/// شاشة القفل التلقائي عند انتهاء اشتراك المحل أو إيقافه من قِبل الإدارة.
class SubscriptionLockedScreen extends ConsumerWidget {
  const SubscriptionLockedScreen({super.key, required this.subscription});

  final MerchantSubscription subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final isSuspended = !subscription.isActive;

    return Theme(
      data: buildDarkTheme(),
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      isSuspended
                          ? Icons.block_outlined
                          : Icons.hourglass_disabled_outlined,
                      size: 72,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isSuspended
                          ? 'تم إيقاف حساب المحل مؤقتاً'
                          : 'انتهت صلاحية اشتراك المحل',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isSuspended
                          ? 'يرجى التواصل مع إدارة عيار الذهب لإعادة تفعيل حسابك.'
                          : 'انتهى اشتراكك (${subscription.planLabel}) بتاريخ ${dateFmt.format(subscription.endsAt)}.\nيرجى تجديد الاشتراك لمواصلة استخدام التطبيق والمزامنة السحابية.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.darkMuted),
                    ),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: () {
                        ref.invalidate(mySubscriptionProvider);
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('تحديث حالة الاشتراك'),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () async {
                        await ref.read(authRepositoryProvider).signOut();
                      },
                      icon: const Icon(Icons.logout, color: AppColors.danger),
                      label: const Text(
                        'تسجيل الخروج',
                        style: TextStyle(color: AppColors.danger),
                      ),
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
