import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/services/subscription_service.dart';
import '../widgets/app_surface.dart';

enum _MerchantFilter { all, active, expired, trial }

/// لوحة إدارة التجار والاشتراكات بالتصميم الذهبي الاحترافي الموحّد.
class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  static final _dateFmt = DateFormat('dd/MM/yyyy', 'en_US');

  final _searchCtrl = TextEditingController();
  late Future<List<MerchantSubscription>> _future;
  _MerchantFilter _filter = _MerchantFilter.all;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
      final label = m.shopName.isEmpty ? m.ownerName : m.shopName;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value ? 'تم تفعيل حساب $label' : 'تم إيقاف حساب $label',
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

  Future<void> _contactMerchantWhatsApp(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$digits');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<List<MerchantSubscription>>(
          future: _future,
          builder: (context, snap) {
            final list = snap.data ?? const <MerchantSubscription>[];
            final activeCount = list.where((m) => m.hasAccess).length;
            final expiredCount = list.where((m) => !m.hasAccess).length;
            final trialCount = list.where((m) => m.plan == 'TRIAL').length;

            final q = _searchCtrl.text.trim().toLowerCase();
            final filtered = list.where((m) {
              if (q.isNotEmpty) {
                final hay =
                    '${m.shopName} ${m.ownerName} ${m.phone ?? ''}'.toLowerCase();
                if (!hay.contains(q)) return false;
              }
              return switch (_filter) {
                _MerchantFilter.all => true,
                _MerchantFilter.active => m.hasAccess,
                _MerchantFilter.expired => !m.hasAccess,
                _MerchantFilter.trial => m.plan == 'TRIAL',
              };
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 1. بطاقة الرأس العلوي
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const AppIconBadge(
                        icon: Icons.admin_panel_settings_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'إدارة التجار والاشتراكات',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      AppSquareIconButton(
                        icon: Icons.refresh_rounded,
                        tooltip: 'تحديث القائمة',
                        onTap: _busy ? null : () => setState(_reload),
                      ),
                    ],
                  ),
                ),

                if (_busy) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: AppColors.primary,
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // 2. بطاقة الإحصائيات السريعة
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _AdminStatTile(
                          label: 'الإجمالي',
                          value: '${list.length}',
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AdminStatTile(
                          label: 'نشط',
                          value: '$activeCount',
                          color: AppColors.okColor(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AdminStatTile(
                          label: 'موقوف / منتهي',
                          value: '$expiredCount',
                          color: AppColors.dangerColor(context),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3. شريط البحث وأزرار التصفية
                SizedBox(
                  height: 44,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم المحل أو التاجر أو الهاتف...',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.textMuted(context),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _AdminFilterPill(
                        label: 'الكل (${list.length})',
                        selected: _filter == _MerchantFilter.all,
                        onTap: () =>
                            setState(() => _filter = _MerchantFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _AdminFilterPill(
                        label: 'نشط ($activeCount)',
                        selected: _filter == _MerchantFilter.active,
                        onTap: () =>
                            setState(() => _filter = _MerchantFilter.active),
                      ),
                      const SizedBox(width: 8),
                      _AdminFilterPill(
                        label: 'منتهي / موقوف ($expiredCount)',
                        selected: _filter == _MerchantFilter.expired,
                        onTap: () =>
                            setState(() => _filter = _MerchantFilter.expired),
                      ),
                      const SizedBox(width: 8),
                      _AdminFilterPill(
                        label: 'تجريبي ($trialCount)',
                        selected: _filter == _MerchantFilter.trial,
                        onTap: () =>
                            setState(() => _filter = _MerchantFilter.trial),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 4. محتوى القائمة
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else if (snap.hasError)
                  AppCard(
                    child: Column(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 38,
                          color: AppColors.dangerColor(context),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'تعذّر تحميل القائمة: ${snap.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => setState(_reload),
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  )
                else if (filtered.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 38,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          size: 42,
                          color: AppColors.textMuted(context),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'لا توجد محلات مطابقة للعرض',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final m in filtered) ...[
                    _MerchantAdminCard(
                      merchant: m,
                      dateFmt: _dateFmt,
                      busy: _busy,
                      onToggleActive: (v) => _toggleActive(m, v),
                      onExtendMonthly: () => _extend(m, 30, 'MONTHLY'),
                      onExtendYearly: () => _extend(m, 365, 'YEARLY'),
                      onWhatsApp: (m.phone != null && m.phone!.isNotEmpty)
                          ? () => _contactMerchantWhatsApp(m.phone!)
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AdminStatTile extends StatelessWidget {
  const _AdminStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppRecessedBox(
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
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminFilterPill extends StatelessWidget {
  const _AdminFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.cardBorder(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textMuted(context),
          ),
        ),
      ),
    );
  }
}

class _MerchantAdminCard extends StatelessWidget {
  const _MerchantAdminCard({
    required this.merchant,
    required this.dateFmt,
    required this.busy,
    required this.onToggleActive,
    required this.onExtendMonthly,
    required this.onExtendYearly,
    this.onWhatsApp,
  });

  final MerchantSubscription merchant;
  final DateFormat dateFmt;
  final bool busy;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onExtendMonthly;
  final VoidCallback onExtendYearly;
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final title = merchant.shopName.isNotEmpty
        ? merchant.shopName
        : (merchant.ownerName.isNotEmpty ? merchant.ownerName : 'محل بدون اسم');
    final initial = title.characters.first.toUpperCase();
    final statusColor = merchant.hasAccess
        ? AppColors.okColor(context)
        : AppColors.dangerColor(context);

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft(context),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (merchant.ownerName.isNotEmpty || merchant.phone != null)
                      Text(
                        '${merchant.ownerName}${merchant.phone != null ? ' • ${merchant.phone}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                  ],
                ),
              ),
              if (onWhatsApp != null)
                IconButton(
                  tooltip: 'مراسلة عبر واتساب',
                  onPressed: onWhatsApp,
                  icon: Icon(
                    Icons.chat_outlined,
                    size: 20,
                    color: AppColors.okColor(context),
                  ),
                ),
              if (merchant.isAdmin)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'مدير',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                )
              else
                Switch(
                  value: merchant.isActive,
                  activeTrackColor: AppColors.primary,
                  onChanged: busy ? null : onToggleActive,
                ),
            ],
          ),

          const SizedBox(height: 12),

          AppRecessedBox(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الباقة الحالية',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted(context),
                      ),
                    ),
                    Text(
                      merchant.planLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    merchant.isExpired
                        ? 'منتهي (${dateFmt.format(merchant.endsAt)})'
                        : 'متبقي ${merchant.daysRemaining} يوم (${dateFmt.format(merchant.endsAt)})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (!merchant.isAdmin) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onExtendMonthly,
                    child: const Text(
                      'شهري (+30 يوم)',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: busy ? null : onExtendYearly,
                    child: const Text(
                      'سنوي (+365 يوم)',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
