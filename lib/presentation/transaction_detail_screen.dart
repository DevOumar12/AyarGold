import 'dart:io';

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
import 'widgets/app_surface.dart';

/// صفحة تفاصيل المعاملة الكاملة: بيانات الذهب، وسائل الدفع، صور الإيصالات، وسجل دفعات سداد الدين.
class TransactionDetailScreen extends ConsumerStatefulWidget {
  const TransactionDetailScreen({
    super.key,
    required this.transaction,
    this.customerName,
    this.operationNumber,
  });

  final GoldTransaction transaction;
  final String? customerName;
  final int? operationNumber;

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateTimeFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');
  static const _uuid = Uuid();

  static const _repayMethods = <({String key, String label})>[
    (key: 'CASH', label: 'نقداً (كاش)'),
    (key: 'BANKILY', label: 'بنكيلي'),
    (key: 'MASRVI', label: 'مصرفي'),
    (key: 'SEDAD', label: 'سداد'),
    (key: 'CLICK', label: 'كليك'),
  ];

  bool _sharingPdf = false;

  String _methodLabel(String method) {
    final clean = method.replaceFirst('REPAY_', '');
    return switch (clean) {
      'CASH' => 'نقداً (كاش)',
      'BANKILY' => 'بنكيلي',
      'MASRVI' => 'مصرفي',
      'SEDAD' => 'سداد',
      'CLICK' => 'كليك',
      'DEBT' => 'آجل (دين)',
      _ => clean,
    };
  }

  IconData _methodIcon(String method) {
    final clean = method.replaceFirst('REPAY_', '');
    return switch (clean) {
      'CASH' => Icons.payments_outlined,
      'DEBT' => Icons.schedule_rounded,
      _ => Icons.account_balance_outlined,
    };
  }

  Future<void> _showAddRepaymentDialog(Decimal remainingDebtMru) async {
    final customerId = widget.transaction.customerId;
    if (customerId == null) return;

    final unit = ref.read(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final remDisp = CurrencyConverter.toDisplay(remainingDebtMru, unit);
    final amountCtrl = TextEditingController(
      text: remDisp > Decimal.zero ? remDisp.round(scale: 2).toString() : '',
    );
    var selectedMethod = 'CASH';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('تسجيل دفعة سداد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: 'مبلغ السداد ($unitCode)',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(selectedMethod),
                initialValue: selectedMethod,
                decoration: const InputDecoration(labelText: 'وسيلة السداد'),
                items: [
                  for (final m in _repayMethods)
                    DropdownMenuItem(value: m.key, child: Text(m.label)),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => selectedMethod = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد السداد'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final parsed = Decimal.tryParse(
        amountCtrl.text.trim().replaceAll(',', '.'),
      );
      if (parsed != null && parsed > Decimal.zero) {
        final amountMru = CurrencyConverter.fromDisplay(parsed, unit);
        await ref.read(appDatabaseProvider).recordDebtRepayment(
              splitId: _uuid.v4(),
              transactionId: widget.transaction.id,
              customerId: customerId,
              paymentMethod: selectedMethod,
              amountMru: amountMru,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تسجيل دفعة السداد وتحديث الرصيد.')),
          );
        }
      }
    }
    amountCtrl.dispose();
  }

  Future<void> _shareInvoicePdf(List<PaymentSplit> initialSplits) async {
    setState(() => _sharingPdf = true);
    try {
      final unit = ref.read(currencyUnitProvider);
      final splitsMru = <String, Decimal>{};
      for (final s in initialSplits) {
        splitsMru[s.method] = (splitsMru[s.method] ?? Decimal.zero) + s.amountMru;
      }
      const pdf = PdfService();
      final file = await pdf.generatePurchaseInvoice(
        transactionId: widget.transaction.id,
        batchName: widget.operationNumber != null
            ? 'عملية #${widget.operationNumber}'
            : 'فاتورة عيار الذهب',
        weightGrams: widget.transaction.weightGrams,
        measuredKarat: widget.transaction.measuredKarat,
        base22Mru: widget.transaction.base22Mru,
        totalMru: widget.transaction.totalMru,
        splitsMru: splitsMru,
        unit: unit,
        customerName: widget.customerName,
      );
      await pdf.sharePdf(file, subject: 'تفاصيل معاملة — عيار الذهب');
    } finally {
      if (mounted) setState(() => _sharingPdf = false);
    }
  }

  void _previewReceipt(String path) {
    final file = File(path);
    if (!file.existsSync()) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
              child: Image.file(file, fit: BoxFit.contain),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';
    final tx = widget.transaction;
    final totalDisp = CurrencyConverter.toDisplay(tx.totalMru, unit);
    final gramPriceDisp = tx.weightGrams > Decimal.zero
        ? totalDisp.toDouble() / tx.weightGrams.toDouble()
        : CurrencyConverter.toDisplay(tx.base22Mru, unit).toDouble();

    final typeLabel = switch (tx.type) {
      'SELL' => 'عملية بيع',
      'SOLD' => 'عملية شراء (مباعة)',
      _ => 'عملية شراء',
    };

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<PaymentSplit>>(
          stream: db.watchTransactionSplits(tx.id),
          builder: (context, splitSnap) {
            final allSplits = splitSnap.data ?? const [];
            final initialSplits = allSplits
                .where((s) => !s.method.startsWith('REPAY_'))
                .toList();
            final repayments = allSplits
                .where((s) => s.method.startsWith('REPAY_'))
                .toList();

            final debtMru = initialSplits
                .where((s) => s.method == 'DEBT')
                .fold<Decimal>(Decimal.zero, (sum, s) => sum + s.amountMru);
            final totalRepaidMru = repayments.fold<Decimal>(
              Decimal.zero,
              (sum, s) => sum + s.amountMru,
            );
            final remainingDebtMru = debtMru > totalRepaidMru
                ? debtMru - totalRepaidMru
                : Decimal.zero;
            final hasDebt = debtMru > Decimal.zero;
            final repayProgress = hasDebt
                ? (totalRepaidMru.toDouble() / debtMru.toDouble())
                    .clamp(0.0, 1.0)
                : 0.0;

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
                        icon: Icons.receipt_long_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.operationNumber != null
                                  ? 'تفاصيل عملية #${widget.operationNumber}'
                                  : 'تفاصيل المعاملة',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _dateTimeFmt.format(tx.createdAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppSquareIconButton(
                        icon: Icons.picture_as_pdf_outlined,
                        tooltip: 'مشاركة الفاتورة PDF',
                        onTap: _sharingPdf
                            ? null
                            : () => _shareInvoicePdf(initialSplits),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. بطاقة المبلغ الإجمالي والبيانات الأساسية
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft(context),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              typeLabel,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (widget.customerName != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person_outline_rounded,
                                  size: 15,
                                  color: AppColors.textMuted(context),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.customerName!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppRecessedBox(
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 16,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'المبلغ الإجمالي',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _numFmt.format(totalDisp.toDouble()),
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              unitLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: AppRecessedBox(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 8,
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
                                vertical: 10,
                                horizontal: 8,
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
                            child: AppRecessedBox(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 8,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'سعر الغرام',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _numFmt.format(gramPriceDisp),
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
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3. بطاقة تفاصيل وسائل الدفع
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
                          const Text(
                            'تفاصيل وسائل الدفع',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (initialSplits.isEmpty)
                        Text(
                          'لا توجد تفاصيل دفع مسجلة لهذه المعاملة.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted(context),
                          ),
                        )
                      else
                        for (var i = 0; i < initialSplits.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 16,
                              color: AppColors.cardBorder(context),
                            ),
                          Row(
                            children: [
                              AppIconBadge(
                                icon: _methodIcon(initialSplits[i].method),
                                color: initialSplits[i].method == 'DEBT'
                                    ? AppColors.dangerColor(context)
                                    : AppColors.primary,
                                size: 36,
                                iconSize: 18,
                                circular: true,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _methodLabel(initialSplits[i].method),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (initialSplits[i].receiptPath != null &&
                                  File(initialSplits[i].receiptPath!)
                                      .existsSync())
                                TextButton.icon(
                                  onPressed: () => _previewReceipt(
                                    initialSplits[i].receiptPath!,
                                  ),
                                  icon: const Icon(
                                    Icons.image_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('الإيصال'),
                                ),
                              Text(
                                '${_numFmt.format(CurrencyConverter.toDisplay(initialSplits[i].amountMru, unit).toDouble())} $unitCode',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: initialSplits[i].method == 'DEBT'
                                      ? AppColors.dangerColor(context)
                                      : AppColors.textPrimary(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                    ],
                  ),
                ),

                // 4. بطاقة دفعات سداد الدين (تظهر عند وجود دين في المعاملة)
                if (hasDebt) ...[
                  const SizedBox(height: 14),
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
                                color: remainingDebtMru == Decimal.zero
                                    ? AppColors.okColor(context)
                                    : AppColors.dangerColor(context),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'دفعات سداد الدين',
                                style: TextStyle(
                                  fontSize: 15,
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
                                color: (remainingDebtMru == Decimal.zero
                                        ? AppColors.okColor(context)
                                        : AppColors.dangerColor(context))
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                remainingDebtMru == Decimal.zero
                                    ? 'مسدد بالكامل'
                                    : 'متبقي ${_numFmt.format(CurrencyConverter.toDisplay(remainingDebtMru, unit).toDouble())} $unitCode',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: remainingDebtMru == Decimal.zero
                                      ? AppColors.okColor(context)
                                      : AppColors.dangerColor(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: repayProgress,
                            minHeight: 7,
                            backgroundColor: AppColors.recessedBg(context),
                            color: remainingDebtMru == Decimal.zero
                                ? AppColors.okColor(context)
                                : AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'المسدد: ${_numFmt.format(CurrencyConverter.toDisplay(totalRepaidMru, unit).toDouble())} $unitCode',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.okColor(context),
                              ),
                            ),
                            Text(
                              'أصل الدين: ${_numFmt.format(CurrencyConverter.toDisplay(debtMru, unit).toDouble())} $unitCode',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (repayments.isEmpty)
                          AppRecessedBox(
                            child: Text(
                              'لم يتم تسجيل أي دفعة سداد لهذا الدين بعد.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          )
                        else
                          Column(
                            children: [
                              for (var i = 0; i < repayments.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 14,
                                    color: AppColors.cardBorder(context),
                                  ),
                                _RepaymentRow(
                                  index: i + 1,
                                  split: repayments[i],
                                  methodLabel:
                                      _methodLabel(repayments[i].method),
                                  unit: unit,
                                  unitCode: unitCode,
                                  numFmt: _numFmt,
                                  dateFmt: _dateTimeFmt,
                                ),
                              ],
                            ],
                          ),
                        if (remainingDebtMru > Decimal.zero &&
                            tx.customerId != null) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () =>
                                _showAddRepaymentDialog(remainingDebtMru),
                            icon: const Icon(Icons.add_card_rounded),
                            label: const Text('تسجيل دفعة سداد'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RepaymentRow extends StatelessWidget {
  const _RepaymentRow({
    required this.index,
    required this.split,
    required this.methodLabel,
    required this.unit,
    required this.unitCode,
    required this.numFmt,
    required this.dateFmt,
  });

  final int index;
  final PaymentSplit split;
  final String methodLabel;
  final CurrencyUnit unit;
  final String unitCode;
  final NumberFormat numFmt;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    final parsedDate = split.receiptPath != null
        ? DateTime.tryParse(split.receiptPath!)
        : null;
    final amountDisp = CurrencyConverter.toDisplay(split.amountMru, unit);

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.okColor(context).withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$index',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.okColor(context),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'سداد عبر $methodLabel',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (parsedDate != null)
                Text(
                  dateFmt.format(parsedDate),
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted(context),
                  ),
                ),
            ],
          ),
        ),
        Text(
          '+ ${numFmt.format(amountDisp.toDouble())} $unitCode',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppColors.okColor(context),
          ),
        ),
      ],
    );
  }
}
