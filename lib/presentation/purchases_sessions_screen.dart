import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import '../domain/gold_calculator.dart';
import 'quick_buy_screen.dart';
import 'transaction_detail_screen.dart';
import 'widgets/app_surface.dart';

/// صفحة المشتريات (قائمة السبائك: السبيكة 0001، السبيكة 0002، ...).
class PurchasesSessionsScreen extends ConsumerStatefulWidget {
  const PurchasesSessionsScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<PurchasesSessionsScreen> createState() =>
      _PurchasesSessionsScreenState();
}

class _PurchasesSessionsScreenState
    extends ConsumerState<PurchasesSessionsScreen> {
  static const _uuid = Uuid();
  final _searchCtrl = TextEditingController();
  bool _sortOldestFirst = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _createNewSession(List<GoldBatche> existing) async {
    final nextNum = existing.length + 1;
    final formatted = nextNum.toString().padLeft(4, '0');
    final name = 'السبيكة $formatted';
    final id = _uuid.v4();

    await ref.read(appDatabaseProvider).createBatch(
          id: id,
          name: name,
          targetGrams: Decimal.fromInt(500),
        );

    if (!mounted) return;
    final created = GoldBatche(
      id: id,
      name: name,
      targetGrams: Decimal.fromInt(500),
      status: 'OPEN',
      createdAt: DateTime.now(),
    );
    _openSession(created);
  }

  void _openSession(GoldBatche session) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PurchaseSessionDetailScreen(session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);

    final content = StreamBuilder<List<GoldBatche>>(
      stream: db.watchBatches(),
      builder: (context, snap) {
        final all = List<GoldBatche>.of(snap.data ?? const []);
        if (_sortOldestFirst) {
          all.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        }
        final q = _searchCtrl.text.trim().toLowerCase();
        final filtered = q.isEmpty
            ? all
            : all.where((b) => b.name.toLowerCase().contains(q)).toList();

        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            widget.showBackButton ? 32 : 110,
          ),
          children: [
            // 1. الرأس العلوي: المشتريات + زر (+ سبيكة جديدة) الذهبي
            Row(
              children: [
                if (widget.showBackButton)
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  )
                else ...[
                  const AppIconBadge(
                    icon: Icons.shopping_bag_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                ],
                const Text(
                  'المشتريات',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.recessedBg(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${all.length} سبيكة',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x44C89B1E),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _createNewSession(all),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'سبيكة جديدة',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // 2. شريط البحث والأزرار المربعة
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن السبيكة...',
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
                ),
                const SizedBox(width: 8),
                AppSquareIconButton(
                  icon: Icons.swap_vert_rounded,
                  tooltip: 'ترتيب السبائك',
                  active: _sortOldestFirst,
                  onTap: () =>
                      setState(() => _sortOldestFirst = !_sortOldestFirst),
                ),
                const SizedBox(width: 8),
                AppSquareIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'تحديث',
                  onTap: () => setState(() {}),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // 3. قائمة السبائك (السبيكة 0002، السبيكة 0001...)
            if (filtered.isEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 38,
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.shopping_bag_outlined,
                      size: 42,
                      color: AppColors.textMuted(context),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'لا توجد سبائك بعد',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اضغط «+ سبيكة جديدة» لفتح سبيكة جديدة وتسجيل عمليات الشراء بداخلها.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted(context),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final session in filtered) ...[
                _SessionRowCard(
                  session: session,
                  onTap: () => _openSession(session),
                ),
                const SizedBox(height: 12),
              ],
          ],
        );
      },
    );

    if (!widget.showBackButton) return content;
    return Scaffold(body: SafeArea(child: content));
  }
}

class _SessionRowCard extends ConsumerWidget {
  const _SessionRowCard({
    required this.session,
    required this.onTap,
  });

  final GoldBatche session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final base22Mru = ref.watch(base22MruProvider);

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchBatchTransactions(session.id),
      builder: (context, txSnap) {
        final txs = (txSnap.data ?? const [])
            .where((t) => t.type == 'BUY' || t.type == 'SOLD')
            .toList();
        final totalWeight = txs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.weightGrams,
        );
        final totalCostMru = txs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.totalMru,
        );
        final weightedKarat = GoldCalculator.weightedAverageKarat(
          txs.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
        );
        final marketValMru = totalWeight > Decimal.zero
            ? GoldCalculator.total(
                weightGrams: totalWeight,
                karat: weightedKarat,
                base22Price: base22Mru,
              )
            : Decimal.zero;
        final profitPct = totalCostMru > Decimal.zero
            ? ((marketValMru - totalCostMru).toDouble() /
                    totalCostMru.toDouble()) *
                100.0
            : 0.0;
        final isProfit = profitPct >= 0;

        return AppCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (txs.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${txs.length} عملية • ${totalWeight.toStringAsFixed(2)} غ • عيار ${weightedKarat.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (txs.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isProfit
                            ? AppColors.okColor(context)
                            : AppColors.dangerColor(context))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${isProfit ? 'رابح' : 'خاسر'} ${isProfit ? '+' : ''}${profitPct.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isProfit
                          ? AppColors.okColor(context)
                          : AppColors.dangerColor(context),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.chevron_left_rounded,
                color: AppColors.textMuted(context),
                size: 24,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// صفحة تفاصيل السبيكة مع تحليل الربح والخسارة (رابح / خاسر + %) بناءً على مجموع الغرامات والعيار.
class PurchaseSessionDetailScreen extends ConsumerStatefulWidget {
  const PurchaseSessionDetailScreen({super.key, required this.session});

  final GoldBatche session;

  @override
  ConsumerState<PurchaseSessionDetailScreen> createState() =>
      _PurchaseSessionDetailScreenState();
}

class _PurchaseSessionDetailScreenState
    extends ConsumerState<PurchaseSessionDetailScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy', 'en_US');

  final _searchCtrl = TextEditingController();
  bool _sortAsc = false;
  bool _exporting = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _addPurchaseToSession() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuickBuyScreen(
          asModalPage: true,
          fixedBatch: widget.session,
        ),
      ),
    );
  }

  Future<void> _openSellSessionSheet(
    List<GoldTransaction> unsoldTxs,
    Decimal suggestedValueMru,
  ) async {
    if (unsoldTxs.isEmpty) return;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SellSessionSheet(
        session: widget.session,
        unsoldTxs: unsoldTxs,
        suggestedValueMru: suggestedValueMru,
      ),
    );
  }

  Future<void> _exportSessionPdf({
    required List<GoldTransaction> items,
    required Decimal totalWeight,
    required Decimal weightedKarat,
    required Decimal totalCostMru,
  }) async {
    setState(() => _exporting = true);
    try {
      final unit = ref.read(currencyUnitProvider);
      var profile = ref.read(merchantProfileProvider);
      if (profile.shopName.isEmpty && profile.ownerName.isEmpty) {
        final userKey = ref.read(activeUserKeyProvider);
        final storage = ref.read(secureStorageProvider);
        final fields = await storage.readProfileFields(userKey);
        final avatarPath = await storage.readAvatarPath(userKey);
        profile = MerchantProfileState(
          ownerName: fields['owner_name'] ?? '',
          shopName: fields['shop_name'] ?? '',
          phone: fields['phone'] ?? '',
          companyEmail: fields['company_email'] ?? '',
          address: fields['address'] ?? '',
          avatarPath: avatarPath,
        );
      }

      const pdf = PdfService();
      final file = await pdf.generateBatchReport(
        batch: widget.session,
        items: items,
        totalWeight: totalWeight,
        weightedKarat: weightedKarat,
        totalCostMru: totalCostMru,
        unit: unit,
        shopName: profile.shopName.trim().isNotEmpty
            ? profile.shopName.trim()
            : 'محل عيار الذهب',
        ownerName: profile.ownerName,
        shopPhone: profile.phone,
        shopAddress: profile.address,
        shopEmail: profile.companyEmail,
        logoPath: profile.avatarPath,
      );
      await pdf.sharePdf(file, subject: 'تقرير ${widget.session.name}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير ملف PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final liveBase22Mru = ref.watch(base22MruProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<GoldTransaction>>(
          stream: db.watchBatchTransactions(widget.session.id),
          builder: (context, txSnap) {
            final allTxs = txSnap.data ?? const [];
            final buyTxs = allTxs
                .where((t) => t.type == 'BUY' || t.type == 'SOLD')
                .toList();
            final unsoldTxs = buyTxs.where((t) => t.type == 'BUY').toList();
            final sellTxs = allTxs.where((t) => t.type == 'SELL').toList();

            final totalWeight = buyTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.weightGrams,
            );
            final totalCostMru = buyTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.totalMru,
            );
            final weightedKarat = GoldCalculator.weightedAverageKarat(
              buyTxs.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
            );

            // القيمة الحالية بناءً على إجمالي الغرامات والعيار الموزون بسعر السوق اللحظي
            final liveMarketValueMru = totalWeight > Decimal.zero
                ? GoldCalculator.total(
                    weightGrams: totalWeight,
                    karat: weightedKarat,
                    base22Price: liveBase22Mru,
                  )
                : Decimal.zero;

            // إذا تم بيع السبيكة بالكامل نحسب الربح المحقق من المبيعات، وإلا الربح/الخسارة التقديرية بالسعر الحالي
            final soldRevenueMru = sellTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.totalMru,
            );
            final allSold = buyTxs.isNotEmpty && unsoldTxs.isEmpty && sellTxs.isNotEmpty;
            final referenceValueMru = allSold ? soldRevenueMru : liveMarketValueMru;
            final profitMru = referenceValueMru - totalCostMru;
            final profitPct = totalCostMru > Decimal.zero
                ? (profitMru.toDouble() / totalCostMru.toDouble()) * 100.0
                : 0.0;
            final isProfit = profitMru >= Decimal.zero;
            final profitColor = profitMru == Decimal.zero
                ? AppColors.textMuted(context)
                : (isProfit
                    ? AppColors.okColor(context)
                    : AppColors.dangerColor(context));

            final totalCostDisp =
                CurrencyConverter.toDisplay(totalCostMru, unit);
            final refValueDisp =
                CurrencyConverter.toDisplay(referenceValueMru, unit);
            final profitDisp = CurrencyConverter.toDisplay(profitMru, unit);

            final visibleTxs = List<GoldTransaction>.of(buyTxs);
            if (_sortAsc) {
              visibleTxs.sort((a, b) => a.createdAt.compareTo(b.createdAt));
            }
            final q = _searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? visibleTxs
                : visibleTxs.where((t) {
                    return t.weightGrams.toString().contains(q) ||
                        t.measuredKarat.toString().contains(q);
                  }).toList();

            return Column(
              children: [
                // 1. الرأس العلوي: زر رجوع + اسم السبيكة
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(
                        child: Text(
                          widget.session.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                    children: [
                      // 2. بطاقة ملخص السبيكة وتحليل الربح والخسارة (رابح / خاسر + %)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 3.5,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'ملخص السبيكة والربح',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _addPurchaseToSession,
                                  icon: const Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'عملية شراء',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // الصندوق الرئيسي: حالة الربح/الخسارة + المبلغ + النسبة %
                            AppRecessedBox(
                              radius: 16,
                              padding: const EdgeInsets.symmetric(
                                vertical: 18,
                                horizontal: 16,
                              ),
                              child: Column(
                                children: [
                                  if (buyTxs.isEmpty) ...[
                                    Text(
                                      '0',
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                    Text(
                                      unitLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ] else ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: profitColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isProfit
                                                ? Icons.trending_up_rounded
                                                : Icons.trending_down_rounded,
                                            size: 16,
                                            color: profitColor,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            profitMru == Decimal.zero
                                                ? 'متعادل (0.00%)'
                                                : '${isProfit ? 'رابح' : 'خاسر'} (${isProfit ? '+' : ''}${profitPct.toStringAsFixed(2)}%)',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: profitColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      '${isProfit ? '+' : ''}${_numFmt.format(profitDisp.toDouble())}',
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        color: profitColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      allSold
                                          ? '$unitLabel (ربح محقق من البيع)'
                                          : '$unitLabel (الفرق بين القيمة الحالية وتكلفة الشراء)',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            const SizedBox(height: 10),

                            // 3 صناديق: إجمالي الغرامات | العيار الموزون | القيمة الحالية vs التكلفة
                            Row(
                              children: [
                                Expanded(
                                  child: AppRecessedBox(
                                    radius: 12,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 8,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          'إجمالي الغرامات',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${totalWeight.toStringAsFixed(2)} غ',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: AppRecessedBox(
                                    radius: 12,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 8,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          'العيار الموزون',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          weightedKarat == Decimal.zero
                                              ? '—'
                                              : weightedKarat
                                                  .toStringAsFixed(2),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 8),

                            Row(
                              children: [
                                Expanded(
                                  child: AppRecessedBox(
                                    radius: 12,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 8,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          'تكلفة الشراء ($unitCode)',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _numFmt.format(
                                            totalCostDisp.toDouble(),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: AppRecessedBox(
                                    radius: 12,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 8,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          allSold
                                              ? 'سعر البيع ($unitCode)'
                                              : 'القيمة الحالية ($unitCode)',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _numFmt.format(
                                            refValueDisp.toDouble(),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: profitColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            if (unsoldTxs.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.okColor(context),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                onPressed: () => _openSellSessionSheet(
                                  unsoldTxs,
                                  liveMarketValueMru,
                                ),
                                icon: const Icon(Icons.sell_outlined, size: 19),
                                label: Text(
                                  'بيع السبيكة (${unsoldTxs.length} عملية)',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 3. شريط البحث + الفرز + تصدير PDF
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: 'بحث بالوزن أو العيار...',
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
                          ),
                          const SizedBox(width: 8),
                          AppSquareIconButton(
                            icon: Icons.swap_vert_rounded,
                            tooltip: 'ترتيب بالتاريخ',
                            active: _sortAsc,
                            onTap: () => setState(() => _sortAsc = !_sortAsc),
                          ),
                          const SizedBox(width: 8),
                          AppSquareIconButton(
                            icon: Icons.picture_as_pdf_outlined,
                            tooltip: 'تصدير تقرير السبيكة PDF',
                            onTap: _exporting
                                ? null
                                : () => _exportSessionPdf(
                                      items: buyTxs,
                                      totalWeight: totalWeight,
                                      weightedKarat: weightedKarat,
                                      totalCostMru: totalCostMru,
                                    ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // 4. جدول عمليات السبيكة (التاريخ | البيان | المبلغ)
                      AppCard(
                        padding: EdgeInsets.zero,
                        radius: 18,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'التاريخ',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'البيان',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'المبلغ ($unitCode)',
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              color: AppColors.cardBorder(context),
                            ),
                            if (filtered.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(26),
                                child: Text(
                                  'لا توجد عمليات شراء في هذه السبيكة بعد — اضغط «+ عملية شراء».',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textMuted(context),
                                  ),
                                ),
                              )
                            else
                              for (var i = 0; i < filtered.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    color: AppColors.cardBorder(context),
                                  ),
                                InkWell(
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => TransactionDetailScreen(
                                        transaction: filtered[i],
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            _dateFmt.format(
                                              filtered[i].createdAt,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            '${filtered[i].weightGrams} غ • عيار ${filtered[i].measuredKarat}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '+ ${_numFmt.format(CurrencyConverter.toDisplay(filtered[i].totalMru, unit).toDouble())}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.okColor(
                                                      context,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.chevron_left_rounded,
                                                size: 16,
                                                color: AppColors.textMuted(
                                                  context,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// نافذة بيع السبيكة بالكامل مع حساب نسبة الربح/الخسارة ووسيلة الدفع وبيانات المشتري.
class _SellSessionSheet extends ConsumerStatefulWidget {
  const _SellSessionSheet({
    required this.session,
    required this.unsoldTxs,
    required this.suggestedValueMru,
  });

  final GoldBatche session;
  final List<GoldTransaction> unsoldTxs;
  final Decimal suggestedValueMru;

  @override
  ConsumerState<_SellSessionSheet> createState() => _SellSessionSheetState();
}

class _SellSessionSheetState extends ConsumerState<_SellSessionSheet> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static const _uuid = Uuid();
  static const _methods = <({String key, String label})>[
    (key: 'CASH', label: 'نقداً (كاش)'),
    (key: 'BANKILY', label: 'بنكيلي'),
    (key: 'MASRVI', label: 'مصرفي'),
    (key: 'SEDAD', label: 'سداد'),
    (key: 'CLICK', label: 'كليك'),
    (key: 'DEBT', label: 'آجل (دين)'),
  ];

  final _salePriceCtrl = TextEditingController();
  final _buyerNameCtrl = TextEditingController();
  final _buyerPhoneCtrl = TextEditingController();

  String _paymentMethod = 'CASH';
  String? _selectedBuyerId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(currencyUnitProvider);
    final suggestedDisp =
        CurrencyConverter.toDisplay(widget.suggestedValueMru, unit)
            .round(scale: 2);
    if (suggestedDisp > Decimal.zero) {
      _salePriceCtrl.text = suggestedDisp.toString();
    }
  }

  @override
  void dispose() {
    _salePriceCtrl.dispose();
    _buyerNameCtrl.dispose();
    _buyerPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmSale({
    required Decimal totalWeight,
    required Decimal weightedKarat,
    required Decimal totalCostMru,
  }) async {
    final unit = ref.read(currencyUnitProvider);
    final rawSale = Decimal.tryParse(
      _salePriceCtrl.text.trim().replaceAll(',', '.'),
    );
    if (rawSale == null || rawSale <= Decimal.zero) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال سعر البيع بشكل صحيح.')),
      );
      return;
    }

    final buyerName = _buyerNameCtrl.text.trim();
    if (_paymentMethod == 'DEBT' &&
        _selectedBuyerId == null &&
        buyerName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار المشتري أو كتابة اسمه للبيع الآجل.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      var buyerId = _selectedBuyerId;
      if (buyerId == null && buyerName.isNotEmpty) {
        buyerId = _uuid.v4();
        await db.addCustomer(
          id: buyerId,
          fullName: buyerName,
          phone: _buyerPhoneCtrl.text.trim().isEmpty
              ? null
              : _buyerPhoneCtrl.text.trim(),
        );
      }

      final saleMru = CurrencyConverter.fromDisplay(rawSale, unit);
      final base22Mru = ref.read(base22MruProvider);

      await db.sellOperations(
        buyTransactionIds: widget.unsoldTxs.map((t) => t.id).toList(),
        sellTransactionId: _uuid.v4(),
        batchId: widget.session.id,
        totalWeightGrams: totalWeight,
        weightedKarat: weightedKarat,
        base22Mru: base22Mru,
        salePriceMru: saleMru,
        totalCostMru: totalCostMru,
        paymentMethod: _paymentMethod,
        splitId: _uuid.v4(),
        buyerCustomerId: buyerId,
      );

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم بيع السبيكة وتسجيل العملية بنجاح.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    final totalWeight = widget.unsoldTxs.fold<Decimal>(
      Decimal.zero,
      (sum, t) => sum + t.weightGrams,
    );
    final totalCostMru = widget.unsoldTxs.fold<Decimal>(
      Decimal.zero,
      (sum, t) => sum + t.totalMru,
    );
    final weightedKarat = GoldCalculator.weightedAverageKarat(
      widget.unsoldTxs
          .map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
    );
    final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);

    final rawSale = Decimal.tryParse(
      _salePriceCtrl.text.trim().replaceAll(',', '.'),
    );
    final profitDisp = rawSale != null ? rawSale - costDisp : null;
    final profitPercent = (profitDisp != null && costDisp > Decimal.zero)
        ? (profitDisp.toDouble() / costDisp.toDouble()) * 100.0
        : null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: StreamBuilder<List<Customer>>(
          stream: db.watchCustomers(),
          builder: (context, custSnap) {
            final customers = custSnap.data ?? const [];

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppIconBadge(
                        icon: Icons.sell_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'بيع ${widget.session.name}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MiniStat(
                          label: 'الغرامات',
                          value: '${totalWeight.toStringAsFixed(2)} غ',
                        ),
                        _MiniStat(
                          label: 'العيار الموزون',
                          value: weightedKarat.toStringAsFixed(2),
                        ),
                        _MiniStat(
                          label: 'التكلفة ($unitCode)',
                          value: _numFmt.format(costDisp.toDouble()),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _salePriceCtrl,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textDirection: TextDirection.ltr,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      labelText: 'سعر البيع الإجمالي ($unitCode)',
                    ),
                  ),
                  if (profitDisp != null) ...[
                    const SizedBox(height: 12),
                    AppRecessedBox(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profitDisp >= Decimal.zero
                                    ? 'أنت رابح'
                                    : 'أنت خاسر',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: profitDisp >= Decimal.zero
                                      ? AppColors.okColor(context)
                                      : AppColors.dangerColor(context),
                                ),
                              ),
                              Text(
                                '${profitDisp >= Decimal.zero ? '+' : ''}${_numFmt.format(profitDisp.toDouble())} $unitCode',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: profitDisp >= Decimal.zero
                                      ? AppColors.okColor(context)
                                      : AppColors.dangerColor(context),
                                ),
                              ),
                            ],
                          ),
                          if (profitPercent != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: (profitPercent >= 0
                                        ? AppColors.okColor(context)
                                        : AppColors.dangerColor(context))
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${profitPercent >= 0 ? '+' : ''}${profitPercent.toStringAsFixed(2)}%',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: profitPercent >= 0
                                      ? AppColors.okColor(context)
                                      : AppColors.dangerColor(context),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_paymentMethod),
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(labelText: 'وسيلة الدفع'),
                    items: [
                      for (final m in _methods)
                        DropdownMenuItem(value: m.key, child: Text(m.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _paymentMethod = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  if (customers.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      key: ValueKey(_selectedBuyerId),
                      initialValue: _selectedBuyerId,
                      decoration: const InputDecoration(
                        labelText: 'المشتري (من العملاء المسجلين)',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('مشتري جديد / إدخال يدوي'),
                        ),
                        for (final c in customers)
                          DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text(c.fullName),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedBuyerId = v),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_selectedBuyerId == null) ...[
                    TextField(
                      controller: _buyerNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم المشتري',
                        prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _buyerPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رقم هاتف المشتري (اختياري)',
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.okColor(context),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saving
                        ? null
                        : () => _confirmSale(
                              totalWeight: totalWeight,
                              weightedKarat: weightedKarat,
                              totalCostMru: totalCostMru,
                            ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text('تأكيد البيع'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: AppColors.textMuted(context)),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
