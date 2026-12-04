import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../domain/gold_calculator.dart';
import 'transaction_detail_screen.dart';
import 'widgets/app_surface.dart';

/// صفحة المبيعات: تعرض الغرامات المباعة، صافي الربح، نسبة الربح لكل عملية، وتحديد التاريخ من وإلى.
class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy', 'en_US');
  static final _dateTimeFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');

  DateTime? _fromDate;
  DateTime? _toDate;
  String _preset = 'ALL'; // ALL | TODAY | WEEK | MONTH | CUSTOM

  void _applyPreset(String preset) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    setState(() {
      _preset = preset;
      switch (preset) {
        case 'TODAY':
          _fromDate = todayStart;
          _toDate = todayEnd;
        case 'WEEK':
          _fromDate = todayStart.subtract(const Duration(days: 6));
          _toDate = todayEnd;
        case 'MONTH':
          _fromDate = DateTime(now.year, now.month, 1);
          _toDate = todayEnd;
        default:
          _fromDate = null;
          _toDate = null;
      }
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom
        ? (_fromDate ?? DateTime.now().subtract(const Duration(days: 7)))
        : (_toDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _preset = 'CUSTOM';
      if (isFrom) {
        _fromDate = DateTime(picked.year, picked.month, picked.day);
        if (_toDate != null && _toDate!.isBefore(_fromDate!)) {
          _toDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
        }
      } else {
        _toDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
        if (_fromDate != null && _fromDate!.isAfter(_toDate!)) {
          _fromDate = DateTime(picked.year, picked.month, picked.day);
        }
      }
    });
  }

  Decimal _resolveCostMru(GoldTransaction tx, List<PaymentSplit> splits) {
    for (final s in splits) {
      final raw = s.receiptPath;
      if (raw != null && raw.startsWith('COST:')) {
        final parsed = Decimal.tryParse(raw.substring(5));
        if (parsed != null && parsed > Decimal.zero) return parsed;
      }
    }
    // في حال عمليات بيع سابقة بدون تكلفة مخزّنة، نحسبها من السعر المرجعي لحظة البيع
    return GoldCalculator.total(
      weightGrams: tx.weightGrams,
      karat: tx.measuredKarat,
      base22Price: tx.base22Mru,
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<GoldTransaction>>(
          stream: db.watchAllTransactions(),
          builder: (context, txSnap) {
            final allSalesAsc = (txSnap.data ?? const [])
                .where((t) => t.type == 'SELL')
                .toList();
            final saleNumById = <String, int>{
              for (var i = 0; i < allSalesAsc.length; i++)
                allSalesAsc[i].id: i + 1,
            };

            final filteredSales = allSalesAsc.reversed.where((t) {
              if (_fromDate != null && t.createdAt.isBefore(_fromDate!)) {
                return false;
              }
              if (_toDate != null && t.createdAt.isAfter(_toDate!)) {
                return false;
              }
              return true;
            }).toList();

            return StreamBuilder<List<PaymentSplit>>(
              stream: db.watchAllPaymentSplits(),
              builder: (context, splitSnap) {
                final splitsByTx = <String, List<PaymentSplit>>{};
                for (final s in splitSnap.data ?? const <PaymentSplit>[]) {
                  (splitsByTx[s.transactionId] ??= []).add(s);
                }

                return StreamBuilder<List<Customer>>(
                  stream: db.watchCustomers(),
                  builder: (context, custSnap) {
                    final customerNameById = <String, String>{
                      for (final c in custSnap.data ?? const <Customer>[])
                        c.id: c.fullName,
                    };

                    var totalSoldGrams = Decimal.zero;
                    var totalSalesMru = Decimal.zero;
                    var totalCostMru = Decimal.zero;

                    for (final tx in filteredSales) {
                      totalSoldGrams += tx.weightGrams;
                      totalSalesMru += tx.totalMru;
                      totalCostMru +=
                          _resolveCostMru(tx, splitsByTx[tx.id] ?? const []);
                    }

                    final totalProfitMru = totalSalesMru - totalCostMru;
                    final avgProfitPct = totalCostMru > Decimal.zero
                        ? (totalProfitMru.toDouble() / totalCostMru.toDouble()) *
                            100.0
                        : 0.0;

                    final salesDisp =
                        CurrencyConverter.toDisplay(totalSalesMru, unit);
                    final profitDisp =
                        CurrencyConverter.toDisplay(totalProfitMru, unit);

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
                                icon: Icons.sell_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'المبيعات',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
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
                                  '${filteredSales.length} عملية',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 2. بطاقة تحديد التاريخ (من — إلى) في الأعلى
                        AppCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.date_range_rounded,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'تحديد الفترة (من — إلى)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  if (_fromDate != null || _toDate != null)
                                    GestureDetector(
                                      onTap: () => _applyPreset('ALL'),
                                      child: const Text(
                                        'مسح',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _DatePickBox(
                                      label: 'من تاريخ',
                                      value: _fromDate == null
                                          ? 'البداية'
                                          : _dateFmt.format(_fromDate!),
                                      onTap: () => _pickDate(isFrom: true),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _DatePickBox(
                                      label: 'إلى تاريخ',
                                      value: _toDate == null
                                          ? 'اليوم'
                                          : _dateFmt.format(_toDate!),
                                      onTap: () => _pickDate(isFrom: false),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _PresetChip(
                                      label: 'الكل',
                                      selected: _preset == 'ALL',
                                      onTap: () => _applyPreset('ALL'),
                                    ),
                                    const SizedBox(width: 8),
                                    _PresetChip(
                                      label: 'اليوم',
                                      selected: _preset == 'TODAY',
                                      onTap: () => _applyPreset('TODAY'),
                                    ),
                                    const SizedBox(width: 8),
                                    _PresetChip(
                                      label: 'آخر 7 أيام',
                                      selected: _preset == 'WEEK',
                                      onTap: () => _applyPreset('WEEK'),
                                    ),
                                    const SizedBox(width: 8),
                                    _PresetChip(
                                      label: 'هذا الشهر',
                                      selected: _preset == 'MONTH',
                                      onTap: () => _applyPreset('MONTH'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 3. بطاقة ملخص المبيعات والغرامات والأرباح
                        AppCard(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: AppRecessedBox(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                        horizontal: 10,
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            'الغرامات المباعة',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  AppColors.textMuted(context),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${totalSoldGrams.toStringAsFixed(2)} غ',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: AppRecessedBox(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                        horizontal: 10,
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            'إجمالي المبيعات ($unitCode)',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  AppColors.textMuted(context),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _numFmt.format(salesDisp.toDouble()),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              AppRecessedBox(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'صافي الربح في الفترة',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted(context),
                                          ),
                                        ),
                                        Text(
                                          '${totalProfitMru >= Decimal.zero ? '+' : ''}${_numFmt.format(profitDisp.toDouble())} $unitCode',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: totalProfitMru >= Decimal.zero
                                                ? AppColors.okColor(context)
                                                : AppColors.dangerColor(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (avgProfitPct >= 0
                                                ? AppColors.okColor(context)
                                                : AppColors.dangerColor(context))
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${avgProfitPct >= 0 ? '+' : ''}${avgProfitPct.toStringAsFixed(2)}%',
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: avgProfitPct >= 0
                                              ? AppColors.okColor(context)
                                              : AppColors.dangerColor(context),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 4. قائمة عمليات البيع ونسبة الربح لكل عملية
                        if (filteredSales.isEmpty)
                          AppCard(
                            padding: const EdgeInsets.symmetric(
                              vertical: 38,
                              horizontal: 20,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.sell_outlined,
                                  size: 42,
                                  color: AppColors.textMuted(context),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'لا توجد مبيعات في هذه الفترة',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'من صفحة «العمليات» اضغط ضغطة مطولة على أي عملية لبيعها وستظهر هنا مع نسبة الربح.',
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
                          for (final tx in filteredSales) ...[
                            _SaleItemCard(
                              saleNumber: saleNumById[tx.id] ?? 0,
                              tx: tx,
                              buyerName: tx.customerId != null
                                  ? customerNameById[tx.customerId!]
                                  : null,
                              costMru: _resolveCostMru(
                                tx,
                                splitsByTx[tx.id] ?? const [],
                              ),
                              unit: unit,
                              unitCode: unitCode,
                              numFmt: _numFmt,
                              dateText: _dateTimeFmt.format(tx.createdAt),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TransactionDetailScreen(
                                    transaction: tx,
                                    customerName: tx.customerId != null
                                        ? customerNameById[tx.customerId!]
                                        : null,
                                    operationNumber: saleNumById[tx.id],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _DatePickBox extends StatelessWidget {
  const _DatePickBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppRecessedBox(
      radius: 13,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: AppColors.textMuted(context)),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: AppColors.textMuted(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.recessedBg(context),
          borderRadius: BorderRadius.circular(20),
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

class _SaleItemCard extends StatelessWidget {
  const _SaleItemCard({
    required this.saleNumber,
    required this.tx,
    required this.buyerName,
    required this.costMru,
    required this.unit,
    required this.unitCode,
    required this.numFmt,
    required this.dateText,
    required this.onTap,
  });

  final int saleNumber;
  final GoldTransaction tx;
  final String? buyerName;
  final Decimal costMru;
  final CurrencyUnit unit;
  final String unitCode;
  final NumberFormat numFmt;
  final String dateText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final profitMru = tx.totalMru - costMru;
    final profitPct = costMru > Decimal.zero
        ? (profitMru.toDouble() / costMru.toDouble()) * 100.0
        : 0.0;
    final saleDisp = CurrencyConverter.toDisplay(tx.totalMru, unit);
    final profitDisp = CurrencyConverter.toDisplay(profitMru, unit);
    final isPositive = profitMru >= Decimal.zero;
    final profitColor =
        isPositive ? AppColors.okColor(context) : AppColors.dangerColor(context);

    return AppCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        children: [
          Row(
            children: [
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
                  'بيع #$saleNumber',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  buyerName != null ? '$buyerName • $dateText' : dateText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: profitColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${profitPct >= 0 ? '+' : ''}${profitPct.toStringAsFixed(2)}%',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: profitColor,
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
                    vertical: 9,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'الغرامات',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tx.weightGrams} غ',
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
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'سعر البيع',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        numFmt.format(saleDisp.toDouble()),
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
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'الربح ($unitCode)',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${isPositive ? '+' : ''}${numFmt.format(profitDisp.toDouble())}',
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
        ],
      ),
    );
  }
}
