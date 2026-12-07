import 'package:decimal/decimal.dart';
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

/// صفحة المشتريات (قائمة جلسات الشراء: الجلسة 0001، الجلسة 0002، ...).
class PurchasesSessionsScreen extends ConsumerStatefulWidget {
  const PurchasesSessionsScreen({super.key});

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
    final name = 'الجلسة $formatted';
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

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<GoldBatche>>(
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 1. الرأس العلوي: زر رجوع + المشتريات + زر (+ جلسة شراء) الذهبي
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Text(
                      'المشتريات',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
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
                                  'جلسة شراء',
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
                            hintText: 'ابحث عن الجلسة...',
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
                      tooltip: 'ترتيب الجلسات',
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

                // 3. قائمة الجلسات (الجلسة 0002، الجلسة 0001...)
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
                          'لا توجد جلسات شراء بعد',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط «+ جلسة شراء» لفتح جلسة جديدة وتسجيل عمليات الشراء بداخلها.',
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
        ),
      ),
    );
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

        return AppCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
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
                      const SizedBox(height: 3),
                      Text(
                        '${txs.length} عملية • ${totalWeight.toStringAsFixed(2)} غ',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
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

/// صفحة تفاصيل جلسة الشراء (مطابقة للتصميم المرجعي: ملخص الحساب + زر + عملية شراء + جدول العمليات).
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

  Future<void> _exportSessionPdf({
    required List<GoldTransaction> items,
    required Decimal totalWeight,
    required Decimal weightedKarat,
    required Decimal totalCostMru,
  }) async {
    setState(() => _exporting = true);
    try {
      final unit = ref.read(currencyUnitProvider);
      const pdf = PdfService();
      final file = await pdf.generateBatchReport(
        batch: widget.session,
        items: items,
        totalWeight: totalWeight,
        weightedKarat: weightedKarat,
        totalCostMru: totalCostMru,
        unit: unit,
      );
      await pdf.sharePdf(file, subject: 'تقرير ${widget.session.name}');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<GoldTransaction>>(
          stream: db.watchBatchTransactions(widget.session.id),
          builder: (context, txSnap) {
            final allSessionTxs = (txSnap.data ?? const [])
                .where((t) => t.type == 'BUY' || t.type == 'SOLD')
                .toList();

            final totalWeight = allSessionTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.weightGrams,
            );
            final totalCostMru = allSessionTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.totalMru,
            );
            final weightedKarat = GoldCalculator.weightedAverageKarat(
              allSessionTxs.map(
                (t) => (weight: t.weightGrams, karat: t.measuredKarat),
              ),
            );
            final totalCostDisp =
                CurrencyConverter.toDisplay(totalCostMru, unit);

            return StreamBuilder<List<PaymentSplit>>(
              stream: db.watchAllPaymentSplits(),
              builder: (context, splitSnap) {
                final sessionTxIds = allSessionTxs.map((t) => t.id).toSet();
                final splits = (splitSnap.data ?? const [])
                    .where((s) => sessionTxIds.contains(s.transactionId))
                    .toList();
                final totalDebtMru = splits
                    .where((s) => s.method == 'DEBT')
                    .fold<Decimal>(Decimal.zero, (s, p) => s + p.amountMru);
                final totalRepaidMru = splits
                    .where((s) => s.method.startsWith('REPAY_'))
                    .fold<Decimal>(Decimal.zero, (s, p) => s + p.amountMru);
                final remainingDebtMru = totalDebtMru > totalRepaidMru
                    ? totalDebtMru - totalRepaidMru
                    : Decimal.zero;
                final heroMru = remainingDebtMru > Decimal.zero
                    ? remainingDebtMru
                    : totalCostMru;
                final heroDisp = CurrencyConverter.toDisplay(heroMru, unit);

                final visibleTxs = List<GoldTransaction>.of(allSessionTxs);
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
                    // 1. الرأس العلوي: زر رجوع + اسم الجلسة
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
                          // 2. بطاقة ملخص الحساب + زر (+ عملية شراء)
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
                                        'ملخص الحساب',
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
                                AppRecessedBox(
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                    horizontal: 16,
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        _numFmt.format(heroDisp.toDouble()),
                                        style: TextStyle(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          color: remainingDebtMru > Decimal.zero
                                              ? AppColors.dangerColor(context)
                                              : AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        remainingDebtMru > Decimal.zero
                                            ? '$unitLabel (متبقي آجل)'
                                            : unitLabel,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: AppRecessedBox(
                                        radius: 12,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 10,
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              'إجمالي الغرامات',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textMuted(
                                                  context,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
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
                                          horizontal: 10,
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              'إجمالي المعاملات ($unitCode)',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textMuted(
                                                  context,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _numFmt.format(
                                                totalCostDisp.toDouble(),
                                              ),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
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
                                      contentPadding:
                                          const EdgeInsets.symmetric(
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
                                onTap: () =>
                                    setState(() => _sortAsc = !_sortAsc),
                              ),
                              const SizedBox(width: 8),
                              AppSquareIconButton(
                                icon: Icons.picture_as_pdf_outlined,
                                tooltip: 'تصدير تقرير الجلسة PDF',
                                onTap: _exporting
                                    ? null
                                    : () => _exportSessionPdf(
                                          items: allSessionTxs,
                                          totalWeight: totalWeight,
                                          weightedKarat: weightedKarat,
                                          totalCostMru: totalCostMru,
                                        ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // 4. جدول عمليات الجلسة (التاريخ | البيان | المبلغ)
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
                                      'لا توجد عمليات شراء في هذه الجلسة بعد — اضغط «+ عملية شراء».',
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
                                          builder: (_) =>
                                              TransactionDetailScreen(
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
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            AppColors.okColor(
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
            );
          },
        ),
      ),
    );
  }
}
