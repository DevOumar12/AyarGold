import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/services/subscription_service.dart';

/// لوحة إدارة التجار والاشتراكات (تظهر لحسابات ADMIN فقط).
class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  static final _dateFmt = DateFormat('yyyy-MM-dd');

  late Future<List<MerchantSubscription>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref.read(subscriptionServiceProvider).listAllMerchants();
  }

  Future<void> _toggleActive(MerchantSubscription m, bool value) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(subscriptionServiceProvider)
          .setMerchantActive(merchantId: m.id, isActive: value);
      setState(_reload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'تم تفعيل حساب ${m.shopName.isEmpty ? m.ownerName : m.shopName}'
                : 'تم إيقاف حساب ${m.shopName.isEmpty ? m.ownerName : m.shopName}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _extend(MerchantSubscription m, int days, String plan) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(subscriptionServiceProvider)
          .extendSubscription(merchant: m, addDays: days, plan: plan);
      setState(_reload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تجديد الاشتراك بنجاح (+$days يوم).')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المحلات والاشتراكات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(_reload),
          ),
        ],
      ),
      body: FutureBuilder<List<MerchantSubscription>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('تعذّر تحميل القائمة: ${snap.error}'));
          }

          final list = snap.data ?? const [];
          final activeCount = list.where((m) => m.hasAccess).length;
          final expiredCount = list.where((m) => !m.hasAccess).length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    _StatBox(label: 'الإجمالي', value: '${list.length}', color: AppColors.gold),
                    const SizedBox(width: 8),
                    _StatBox(label: 'نشط', value: '$activeCount', color: AppColors.ok),
                    const SizedBox(width: 8),
                    _StatBox(label: 'موقوف/منتهي', value: '$expiredCount', color: AppColors.danger),
                  ],
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final m = list[idx];
                    final title = m.shopName.isNotEmpty
                        ? m.shopName
                        : (m.ownerName.isNotEmpty ? m.ownerName : 'محل بدون اسم');

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      if (m.ownerName.isNotEmpty || m.phone != null)
                                        Text(
                                          '${m.ownerName}${m.phone != null ? ' • ${m.phone}' : ''}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                    ],
                                  ),
                                ),
                                if (m.isAdmin)
                                  const Chip(
                                    label: Text('مدير', style: TextStyle(fontSize: 12)),
                                  )
                                else
                                  Switch(
                                    value: m.isActive,
                                    onChanged: _busy
                                        ? null
                                        : (v) => _toggleActive(m, v),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'الباقة: ${m.planLabel}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                                Text(
                                  m.isExpired
                                      ? 'منتهي (${_dateFmt.format(m.endsAt)})'
                                      : 'متبقي ${m.daysRemaining} يوم (${_dateFmt.format(m.endsAt)})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: m.hasAccess
                                        ? AppColors.ok
                                        : AppColors.danger,
                                  ),
                                ),
                              ],
                            ),
                            if (!m.isAdmin) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _extend(m, 30, 'MONTHLY'),
                                      child: const Text('تجديد شهري (+30 يوم)'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _extend(m, 365, 'YEARLY'),
                                      child: const Text('سنوي (+365 يوم)'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
