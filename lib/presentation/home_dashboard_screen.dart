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
import 'cashbox_screen.dart';
import 'daily_gold_price_screen.dart';
import 'investors_screen.dart';
import 'purchases_sessions_screen.dart';
import 'sales_screen.dart';
import 'transaction_detail_screen.dart';
import 'widgets/app_surface.dart';

/// الشاشة الرئيسية (لوحة التحكم اليومية) تعرض إجمالي الغرامات وإجمالي المبلغ وأحدث العمليات.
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
  String? _hydratedUserKey;

  Future<void> _hydrateLocalProfile(String userKey) async {
    _hydratedUserKey = userKey;
    try {
      final storage = ref.read(secureStorageProvider);
      final fields = await storage.readProfileFields(userKey);
      final avatar = await storage.readAvatarPath(userKey);
      final savedManualStr = await storage.readManualBase22Mru(userKey);
      final savedManual = savedManualStr != null
          ? Decimal.tryParse(savedManualStr)
          : null;
      if (savedManual != null && savedManual > Decimal.zero && mounted) {
        ref.read(base22MruProvider.notifier).state = savedManual;
      }
      var ownerName = fields['owner_name'] ?? '';
      var shopName = fields['shop_name'] ?? '';
      var phone = fields['phone'] ?? '';

      final client = SupabaseConfig.clientOrNull;
      final user = client?.auth.currentUser;
      if (client != null && user != null && user.id == userKey) {
        try {
          final row = await client
              .from('merchants')
              .select(
                'owner_name, shop_name, phone, currency_type, manual_base_22k, is_dark_mode',
              )
              .eq('id', user.id)
              .maybeSingle();
          if (row != null) {
            final rOwner = (row['owner_name'] as String?) ?? '';
            final rShop = (row['shop_name'] as String?) ?? '';
            final rPhone = (row['phone'] as String?) ?? '';
            if (rOwner.isNotEmpty) ownerName = rOwner;
            if (rShop.isNotEmpty) shopName = rShop;
            if (rPhone.isNotEmpty) phone = rPhone;

            final rCurrency = row['currency_type'] as String?;
            if (rCurrency == 'MRU') {
              ref.read(currencyUnitProvider.notifier).state = CurrencyUnit.mru;
            } else if (rCurrency == 'MRO') {
              ref.read(currencyUnitProvider.notifier).state = CurrencyUnit.mro;
            }

            if (savedManual == null && row['manual_base_22k'] != null) {
              final cloudManual =
                  Decimal.tryParse(row['manual_base_22k'].toString());
              if (cloudManual != null && cloudManual > Decimal.zero && mounted) {
                ref.read(base22MruProvider.notifier).state = cloudManual;
                await storage.saveManualBase22Mru(
                  userKey,
                  cloudManual.toString(),
                );
              }
            }
          }
        } catch (_) {}
      }

      if (!mounted || _hydratedUserKey != userKey) return;
      ref.read(merchantProfileProvider.notifier).state = MerchantProfileState(
        ownerName: ownerName,
        shopName: shopName,
        phone: phone,
        companyEmail: fields['company_email'] ?? '',
        address: fields['address'] ?? '',
        avatarPath: avatar,
      );
    } catch (_) {}
  }

  String _displayName(MerchantProfileState profile, String? localEmail) {
    if (profile.ownerName.isNotEmpty) return profile.ownerName;
    if (profile.shopName.isNotEmpty) return profile.shopName;
    final user = SupabaseConfig.clientOrNull?.auth.currentUser;
    final meta = user?.userMetadata;
    final full = (meta?['owner_name'] ??
            meta?['full_name'] ??
            meta?['name'] ??
            meta?['shop_name'])
        ?.toString()
        .trim();
    if (full != null && full.isNotEmpty) return full;
    final email = user?.email ?? localEmail;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'محل عيار الذهب';
  }

  @override
  Widget build(BuildContext context) {
    final userKey = ref.watch(activeUserKeyProvider);
    if (_hydratedUserKey != userKey) {
      Future.microtask(() => _hydrateLocalProfile(userKey));
    }
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final globalRate = ref.watch(latestMarketRateProvider).valueOrNull;
    final profile = ref.watch(merchantProfileProvider);
    final localEmail = ref.watch(localActiveEmailProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final name = _displayName(profile, localEmail);
    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : 'ع';
    final avatarPath = profile.avatarPath;
    final hasAvatar =
        avatarPath != null && avatarPath.isNotEmpty && File(avatarPath).existsSync();

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchAllTransactions(),
      builder: (context, txSnap) {
        final allAsc = txSnap.data ?? const [];
        final buyOpsAsc = allAsc
            .where((t) => t.type == 'BUY' || t.type == 'SOLD')
            .toList();
        final numberById = <String, int>{
          for (var i = 0; i < buyOpsAsc.length; i++) buyOpsAsc[i].id: i + 1,
        };

        // العمليات المتاحة حالياً في المخزون (غير مباعة)
        final availableOps = allAsc.where((t) => t.type == 'BUY').toList();
        final totalGrams = availableOps.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.weightGrams,
        );
        final totalAmountMru = availableOps.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.totalMru,
        );
        final totalAmountDisp =
            CurrencyConverter.toDisplay(totalAmountMru, unit);
        final global24Disp = globalRate != null
            ? CurrencyConverter.toDisplay(globalRate.base22kMru, unit)
                    .toDouble() *
                (24 / 22)
            : null;

        final recentDesc = allAsc.reversed.take(5).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            // 1. بطاقة الترحيب وإجمالي المخزون بالغرامات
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
                            color: AppColors.primary,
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
                          'العمليات المتاحة',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${availableOps.length} عملية',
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

            // 2. بطاقة ملخص اليوم والمخزون (إجمالي الغرامات + إجمالي المبلغ)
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
                            onTap: () => widget.onSwitchTab(2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.scale_outlined,
                                      size: 15,
                                      color: AppColors.textMuted(context),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'إجمالي الغرامات',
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
                                  _hideSummary
                                      ? '••••'
                                      : '${totalGrams.toStringAsFixed(2)} غ',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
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
                            onTap: () => widget.onSwitchTab(2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 15,
                                      color: AppColors.textMuted(context),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'إجمالي المبلغ',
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
                                  _hideSummary
                                      ? '••••••'
                                      : _numFmt
                                          .format(totalAmountDisp.toDouble()),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.okColor(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  unitCode,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted(context),
                                  ),
                                ),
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

            // 2.5 بطاقة الصندوق ورأس المال والمصاريف
            StreamBuilder<List<CashboxEntry>>(
              stream: db.watchCashboxEntries(),
              builder: (context, cbSnap) {
                final cbEntries = cbSnap.data ?? const <CashboxEntry>[];
                final balanceMru = computeCashboxBalance(cbEntries);
                final balanceDisp =
                    CurrencyConverter.toDisplay(balanceMru, unit);
                final isPositive = balanceMru >= Decimal.zero;

                return AppCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CashboxScreen(),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const AppIconBadge(
                        icon: Icons.account_balance_wallet_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'الصندوق (رأس المال)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'إدارة رأس المال، المشتريات، المبيعات والمصاريف',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _hideSummary
                                ? '••••••'
                                : _numFmt.format(balanceDisp.toDouble()),
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isPositive
                                  ? AppColors.okColor(context)
                                  : AppColors.dangerColor(context),
                            ),
                          ),
                          Text(
                            unitCode,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 20,
                        color: AppColors.textMuted(context),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // 3. بطاقة الوصول السريع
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
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'الصندوق والمصاريف',
                            highlight: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const CashboxScreen(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppDashedCard(
                            icon: Icons.shopping_bag_outlined,
                            label: 'المشتريات',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const PurchasesSessionsScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppDashedCard(
                            icon: Icons.sell_outlined,
                            label: 'المبيعات والأرباح',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const SalesScreen(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppDashedCard(
                            icon: Icons.handshake_outlined,
                            label: 'المستثمرين',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const InvestorsScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppDashedCard(
                            icon: Icons.public_rounded,
                            label: global24Disp != null
                                ? 'السعر العالمي • ${_numFmt.format(global24Disp)}'
                                : 'السعر العالمي للذهب',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const DailyGoldPriceScreen(),
                              ),
                            ),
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
                    if (recentDesc.isEmpty)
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
                          for (var i = 0; i < recentDesc.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 16,
                                color: AppColors.cardBorder(context),
                              ),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TransactionDetailScreen(
                                    transaction: recentDesc[i],
                                    operationNumber:
                                        numberById[recentDesc[i].id],
                                  ),
                                ),
                              ),
                              child: _RecentTxRow(
                                tx: recentDesc[i],
                                opNumber: numberById[recentDesc[i].id],
                                unit: unit,
                                unitCode: unitCode,
                                timeText: _timeFmt.format(
                                  recentDesc[i].createdAt,
                                ),
                                numFmt: _numFmt,
                                hidden: _hideSummary,
                              ),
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
  }
}

class _RecentTxRow extends StatelessWidget {
  const _RecentTxRow({
    required this.tx,
    required this.opNumber,
    required this.unit,
    required this.unitCode,
    required this.timeText,
    required this.numFmt,
    required this.hidden,
  });

  final GoldTransaction tx;
  final int? opNumber;
  final CurrencyUnit unit;
  final String unitCode;
  final String timeText;
  final NumberFormat numFmt;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final disp = CurrencyConverter.toDisplay(tx.totalMru, unit);
    final isSell = tx.type == 'SELL';
    final titlePrefix = isSell
        ? 'بيع'
        : (opNumber != null ? 'عملية #$opNumber' : 'شراء');
    return Row(
      children: [
        AppIconBadge(
          icon: isSell ? Icons.sell_outlined : Icons.scale_rounded,
          color: isSell ? AppColors.okColor(context) : AppColors.primary,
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
                '$titlePrefix • ${tx.weightGrams} غ (عيار ${tx.measuredKarat})',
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
