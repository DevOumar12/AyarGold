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
import '../domain/gold_calculator.dart';
import 'transaction_detail_screen.dart';
import 'widgets/app_surface.dart';

enum _OpFilter { all, available, sold }

/// شاشة العمليات المرقّمة (#1, #2, ...) مع التحديد بالضغط المطول للبيع وحساب نسبة الربح.
class BatchesScreen extends ConsumerStatefulWidget {
  const BatchesScreen({super.key});

  @override
  ConsumerState<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends ConsumerState<BatchesScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');

  final Set<String> _selectedIds = {};
  _OpFilter _filter = _OpFilter.all;

  bool get _selectionMode => _selectedIds.isNotEmpty;

  void _toggleSelect(GoldTransaction tx) {
    if (tx.type != 'BUY') return;
    setState(() {
      if (_selectedIds.contains(tx.id)) {
        _selectedIds.remove(tx.id);
      } else {
        _selectedIds.add(tx.id);
      }
    });
  }

  void _clearSelection() => setState(_selectedIds.clear);

  void _selectAllAvailable(List<GoldTransaction> available) {
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(available.map((t) => t.id));
    });
  }

  Future<void> _openSellSheet(List<GoldTransaction> selectedTxs) async {
    if (selectedTxs.isEmpty) return;
    final sold = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SellOperationsSheet(selectedTxs: selectedTxs),
    );
    if (sold == true && mounted) {
      _clearSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchAllTransactions(),
      builder: (context, snap) {
        final allTxs = snap.data ?? const [];
        // عمليات الشراء فقط (المتاحة BUY والمباعة SOLD) بترقيم تسلسلي ثابت #1, #2...
        final buyOps = allTxs
            .where((t) => t.type == 'BUY' || t.type == 'SOLD')
            .toList();
        final numberById = <String, int>{
          for (var i = 0; i < buyOps.length; i++) buyOps[i].id: i + 1,
        };
        // عرض الأحدث أولاً
        final orderedDesc = buyOps.reversed.toList();
        final availableOps =
            orderedDesc.where((t) => t.type == 'BUY').toList();

        // تنظيف التحديد من أي عملية لم تعد متاحة
        _selectedIds.removeWhere(
          (id) => !availableOps.any((t) => t.id == id),
        );

        final filtered = switch (_filter) {
          _OpFilter.all => orderedDesc,
          _OpFilter.available => availableOps,
          _OpFilter.sold =>
            orderedDesc.where((t) => t.type == 'SOLD').toList(),
        };

        final selectedTxs = availableOps
            .where((t) => _selectedIds.contains(t.id))
            .toList();
        final selectedWeight = selectedTxs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.weightGrams,
        );
        final selectedCostMru = selectedTxs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.totalMru,
        );
        final selectedKarat = GoldCalculator.weightedAverageKarat(
          selectedTxs.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
        );

        return Stack(
          children: [
            ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                _selectionMode ? 190 : 110,
              ),
              children: [
                // 1. الرأس العلوي (عادي أو وضع التحديد)
                if (_selectionMode)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _clearSelection,
                          icon: const Icon(Icons.close_rounded),
                        ),
                        Expanded(
                          child: Text(
                            'تم تحديد ${selectedTxs.length} عملية',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: selectedTxs.length == availableOps.length
                              ? _clearSelection
                              : () => _selectAllAvailable(availableOps),
                          child: Text(
                            selectedTxs.length == availableOps.length
                                ? 'إلغاء الكل'
                                : 'تحديد الكل',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      const AppIconBadge(
                        icon: Icons.inventory_2_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'العمليات',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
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
                          '${buyOps.length} عملية',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 14),

                // 2. أزرار التصفية (الكل / متاحة / مباعة)
                Row(
                  children: [
                    _FilterPill(
                      label: 'الكل (${buyOps.length})',
                      selected: _filter == _OpFilter.all,
                      onTap: () => setState(() => _filter = _OpFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'متاحة (${availableOps.length})',
                      selected: _filter == _OpFilter.available,
                      onTap: () =>
                          setState(() => _filter = _OpFilter.available),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: 'مباعة (${buyOps.length - availableOps.length})',
                      selected: _filter == _OpFilter.sold,
                      onTap: () => setState(() => _filter = _OpFilter.sold),
                    ),
                  ],
                ),

                if (availableOps.isNotEmpty && !_selectionMode) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.touch_app_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'اضغط ضغطة مطولة على أي عملية (أو عدة عمليات) لبيعها وحساب نسبة الربح.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // 3. قائمة العمليات المرقّمة
                if (filtered.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 38,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 42,
                          color: AppColors.textMuted(context),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'لا توجد عمليات هنا بعد',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط زر (+) بالأسفل لتسجيل أول عملية شراء ذهب.',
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
                  for (final tx in filtered) ...[
                    _OperationCard(
                      number: numberById[tx.id] ?? 0,
                      tx: tx,
                      unit: unit,
                      unitCode: unitCode,
                      numFmt: _numFmt,
                      dateText: _dateFmt.format(tx.createdAt),
                      selected: _selectedIds.contains(tx.id),
                      selectionMode: _selectionMode,
                      onLongPress: () => _toggleSelect(tx),
                      onTap: () {
                        if (_selectionMode) {
                          _toggleSelect(tx);
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TransactionDetailScreen(
                                transaction: tx,
                                operationNumber: numberById[tx.id],
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),

            // 4. شريط البيع العائم عند تحديد عملية أو أكثر
            if (_selectionMode)
              Positioned(
                left: 16,
                right: 16,
                bottom: 94,
                child: AppCard(
                  radius: 20,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${selectedWeight.toStringAsFixed(2)} غ • عيار ${selectedKarat.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'التكلفة: ${_numFmt.format(CurrencyConverter.toDisplay(selectedCostMru, unit).toDouble())} $unitCode',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.okColor(context),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => _openSellSheet(selectedTxs),
                        icon: const Icon(Icons.sell_outlined),
                        label: Text('بيع المحدد (${selectedTxs.length})'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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

class _OperationCard extends StatelessWidget {
  const _OperationCard({
    required this.number,
    required this.tx,
    required this.unit,
    required this.unitCode,
    required this.numFmt,
    required this.dateText,
    required this.selected,
    required this.selectionMode,
    required this.onLongPress,
    required this.onTap,
  });

  final int number;
  final GoldTransaction tx;
  final CurrencyUnit unit;
  final String unitCode;
  final NumberFormat numFmt;
  final String dateText;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onLongPress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isSold = tx.type == 'SOLD';
    final costDisp = CurrencyConverter.toDisplay(tx.totalMru, unit);
    final isDark = AppColors.isDark(context);

    return GestureDetector(
      onLongPress: isSold ? null : onLongPress,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primarySoft(context)
              : AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.cardBorder(context),
            width: selected ? 1.8 : 1,
          ),
          boxShadow: isDark
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x0B0F172A),
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                if (selectionMode && !isSold) ...[
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? AppColors.primary
                        : AppColors.textMuted(context),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'عملية #$number',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dateText,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSold
                        ? AppColors.okColor(context).withValues(alpha: 0.14)
                        : AppColors.recessedBg(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isSold ? 'مباعة' : 'متاحة',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isSold
                          ? AppColors.okColor(context)
                          : AppColors.textMuted(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppRecessedBox(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'الوزن',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${tx.weightGrams} غ',
                          style: const TextStyle(
                            fontSize: 14,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'العيار',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tx.measuredKarat.toString(),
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
                  flex: 2,
                  child: AppRecessedBox(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'المبلغ ($unitCode)',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          numFmt.format(costDisp.toDouble()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    );
  }
}

/// نافذة بيع العملية / العمليات المحددة: تعرض نسبة الربح، وسيلة الدفع، وبيانات المشتري.
class _SellOperationsSheet extends ConsumerStatefulWidget {
  const _SellOperationsSheet({required this.selectedTxs});

  final List<GoldTransaction> selectedTxs;

  @override
  ConsumerState<_SellOperationsSheet> createState() =>
      _SellOperationsSheetState();
}

class _SellOperationsSheetState extends ConsumerState<_SellOperationsSheet> {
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
        buyTransactionIds: widget.selectedTxs.map((t) => t.id).toList(),
        sellTransactionId: _uuid.v4(),
        batchId: widget.selectedTxs.first.batchId,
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
          const SnackBar(content: Text('تم تسجيل عملية البيع بنجاح.')),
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

    final totalWeight = widget.selectedTxs.fold<Decimal>(
      Decimal.zero,
      (sum, t) => sum + t.weightGrams,
    );
    final totalCostMru = widget.selectedTxs.fold<Decimal>(
      Decimal.zero,
      (sum, t) => sum + t.totalMru,
    );
    final weightedKarat = GoldCalculator.weightedAverageKarat(
      widget.selectedTxs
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
                          'بيع ${widget.selectedTxs.length} عملية محددة',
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

                  // ملخص المحدد
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MiniStat(
                          label: 'الوزن الإجمالي',
                          value: '${totalWeight.toStringAsFixed(2)} غ',
                        ),
                        _MiniStat(
                          label: 'العيار الموزون',
                          value: weightedKarat.toStringAsFixed(3),
                        ),
                        _MiniStat(
                          label: 'التكلفة ($unitCode)',
                          value: _numFmt.format(costDisp.toDouble()),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // سعر البيع الإجمالي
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
                      hintText: _numFmt.format(costDisp.toDouble()),
                    ),
                  ),

                  // صندوق صافي الربح ونسبة الربح %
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
                                'صافي الربح',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted(context),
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

                  // وسيلة الدفع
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

                  // بيانات المشتري (اختيار من العملاء أو إدخال مباشر)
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
