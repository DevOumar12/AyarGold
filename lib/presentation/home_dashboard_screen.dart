import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../data/database.dart';
import 'account_profile_screen.dart';
import 'widgets/app_surface.dart';

/// الشاشة الرئيسية (لوحة التحكم اليومية) بالتصميم المحاسبي العصري.
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({
    super.key,
    required this.onOpenQuickBuy,
    required this.onSwitchTab,
  });

  final VoidCallback onOpenQuickBuy;
  final ValueChanged<int> onSwitchTab;

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _timeFmt = DateFormat('dd/MM • HH:mm', 'en_US');

  bool _hideSummary = false;
  bool _hideQuickAccess = false;
  bool _hideRecent = false;

  @override
  void initState() {
    super.initState();
    _hydrateLocalProfile();
  }

  Future<void> _hydrateLocalProfile() async {
    try {
      final storage = ref.read(secureStorageProvider);
      final fields = await storage.readProfileFields();
      final avatar = await storage.readAvatarPath();
      if (!mounted) return;
      final current = ref.read(merchantProfileProvider);
      if (current.ownerName.isEmpty &&
          current.shopName.isEmpty &&
          current.avatarPath == null) {
        ref.read(merchantProfileProvider.notifier).state = MerchantProfileState(
          ownerName: fields['owner_name'] ?? '',
          shopName: fields['shop_name'] ?? '',
          phone: fields['phone'] ?? '',
          companyEmail: fields['company_email'] ?? '',
          address: fields['address'] ?? '',
          avatarPath: avatar,
        );
      }
    } catch (_) {}
  }

  String _displayName(MerchantProfileState profile) {
    if (profile.ownerName.isNotEmpty) return profile.ownerName;
    if (profile.shopName.isNotEmpty) return profile.shopName;
    final user = SupabaseConfig.clientOrNull?.auth.currentUser;
    final meta = user?.userMetadata;
    final full = (meta?['owner_name'] ?? meta?['shop_name'])?.toString().trim();
    if (full != null && full.isNotEmpty) return full;
    final email = user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'محل عيار الذهب';
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final base22Mru = ref.watch(base22MruProvider);
    final profile = ref.watch(merchantProfileProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final name = _displayName(profile);
    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : 'ع';
    final avatarPath = profile.avatarPath;
    final hasAvatar =
        avatarPath != null && avatarPath.isNotEmpty && File(avatarPath).existsSync();

    return StreamBuilder<List<GoldBatche>>(
      stream: db.watchBatches(),
      builder: (context, batchSnap) {
        final openBatches = (batchSnap.data ?? const [])
            .where((b) => b.status == 'OPEN')
            .toList();
        final activeBatch = openBatches.isEmpty ? null : openBatches.first;

        return StreamBuilder<List<GoldTransaction>>(
          stream: db.watchRecentTransactions(limit: 30),
          builder: (context, txSnap) {
            final allRecent = txSnap.data ?? const [];
            final now = DateTime.now();
            final todayTxs = allRecent
                .where(
                  (t) =>
                      t.createdAt.year == now.year &&
                      t.createdAt.month == now.month &&
                      t.createdAt.day == now.day,
                )
                .toList();
            final todayTotalMru = todayTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.totalMru,
            );
            final todayWeight = todayTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.weightGrams,
            );
            final todayDisp = CurrencyConverter.toDisplay(todayTotalMru, unit);
            final base22Disp = CurrencyConverter.toDisplay(base22Mru, unit);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
              children: [
                // 1. بطاقة الترحيب والدفعة النشطة
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AccountProfileScreen(),
                          ),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1D8CE0),
                                shape: BoxShape.circle,
                                image: hasAvatar
                                    ? DecorationImage(
                                        image: FileImage(File(avatarPath)),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: hasAvatar
                                  ? null
                                  : Text(
                                      initial,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: AppColors.onlineDot,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.cardBg(context),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مرحباً بعودتك',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppRecessedBox(
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onTap: () => widget.onSwitchTab(2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الدفعة الحالية',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activeBatch?.name ?? 'لا توجد دفعة',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2. بطاقة ملخص اليوم
                AppCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: Icons.pie_chart_outline_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'ملخص اليوم',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _hideSummary = !_hideSummary),
                            icon: Icon(
                              _hideSummary
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: AppRecessedBox(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 16,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.calendar_today_outlined,
                                          size: 14,
                                          color: AppColors.textMuted(context),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'عمليات اليوم',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      _hideSummary ? '•••' : '${todayTxs.length}',
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: VerticalDivider(
                                width: 1,
                                color: AppColors.cardBorder(context),
                              ),
                            ),
                            Expanded(
                              child: AppRecessedBox(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 16,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.bar_chart_rounded,
                                          size: 16,
                                          color: AppColors.textMuted(context),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'أرصدة اليوم',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    if (_hideSummary)
                                      const Text(
                                        '••••••',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    else if (todayTxs.isEmpty)
                                      Text(
                                        'لا توجد أرصدة اليوم',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted(context),
                                        ),
                                      )
                                    else ...[
                                      Text(
                                        '${_numFmt.format(todayDisp.toDouble())} $unitCode',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.okColor(context),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${todayWeight.toStringAsFixed(2)} غ',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted(context),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. بطاقة الوصول السريع (3 بطاقات بإطار متقطع)
                AppCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: Icons.bolt_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'وصول سريع',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(
                              () => _hideQuickAccess = !_hideQuickAccess,
                            ),
                            icon: Icon(
                              _hideQuickAccess
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                      if (!_hideQuickAccess) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: AppDashedCard(
                                icon: Icons.add_rounded,
                                label: 'شراء ذهب\nسريع',
                                highlight: true,
                                onTap: widget.onOpenQuickBuy,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppDashedCard(
                                icon: Icons.people_outline_rounded,
                                label: 'دفتر\nالعملاء',
                                onTap: () => widget.onSwitchTab(1),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppDashedCard(
                                icon: Icons.currency_exchange_rounded,
                                label:
                                    'عيار 22\n${_numFmt.format(base22Disp.toDouble())}',
                                onTap: () => widget.onSwitchTab(3),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 4. بطاقة أحدث العمليات
                AppCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: Icons.format_list_bulleted_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'أحدث العمليات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _hideRecent = !_hideRecent),
                            icon: Icon(
                              _hideRecent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                      if (!_hideRecent) ...[
                        const SizedBox(height: 12),
                        if (allRecent.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Text(
                              'لا توجد عمليات مسجلة بعد — اضغط (+) لبدء أول عملية شراء.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          )
                        else
                          Column(
                            children: [
                              for (var i = 0;
                                  i < allRecent.take(5).length;
                                  i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 16,
                                    color: AppColors.cardBorder(context),
                                  ),
                                _RecentTxRow(
                                  tx: allRecent[i],
                                  unit: unit,
                                  unitCode: unitCode,
                                  timeText: _timeFmt.format(
                                    allRecent[i].createdAt,
                                  ),
                                  numFmt: _numFmt,
                                  hidden: _hideSummary,
                                ),
                              ],
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _RecentTxRow extends StatelessWidget {
  const _RecentTxRow({
    required this.tx,
    required this.unit,
    required this.unitCode,
    required this.timeText,
    required this.numFmt,
    required this.hidden,
  });

  final GoldTransaction tx;
  final CurrencyUnit unit;
  final String unitCode;
  final String timeText;
  final NumberFormat numFmt;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final disp = CurrencyConverter.toDisplay(tx.totalMru, unit);
    final isBuy = tx.type == 'BUY';
    return Row(
      children: [
        AppIconBadge(
          icon: isBuy ? Icons.scale_rounded : Icons.sell_outlined,
          color: isBuy ? AppColors.primary : AppColors.okColor(context),
          size: 38,
          iconSize: 18,
          circular: true,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${isBuy ? 'شراء' : 'بيع'} ${tx.weightGrams} غ • عيار ${tx.measuredKarat}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                timeText,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ),
        ),
        Text(
          hidden ? '••••' : '${numFmt.format(disp.toDouble())} $unitCode',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.okColor(context),
          ),
        ),
      ],
    );
  }
}
