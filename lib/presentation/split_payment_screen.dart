import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import '../domain/gold_calculator.dart';
import 'widgets/app_surface.dart';

class _PaymentLine {
  _PaymentLine({
    required this.method,
    required this.controller,
  });

  String method;
  final TextEditingController controller;
  String? receiptPath;
}

/// شاشة إتمام وتقسيم الدفع بتصميم منطقي ونظيف مستوحى من نماذج المعاملات الحديثة.
class SplitPaymentScreen extends ConsumerStatefulWidget {
  const SplitPaymentScreen({
    super.key,
    required this.batch,
    required this.currentBatchWeight,
    required this.weightGrams,
    required this.measuredKarat,
    required this.base22Mru,
    required this.totalMru,
  });

  final GoldBatche batch;
  final Decimal currentBatchWeight;
  final Decimal weightGrams;
  final Decimal measuredKarat;
  final Decimal base22Mru;
  final Decimal totalMru;

  @override
  ConsumerState<SplitPaymentScreen> createState() => _SplitPaymentScreenState();
}

class _SplitPaymentScreenState extends ConsumerState<SplitPaymentScreen> {
  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy', 'en_US');
  static const _uuid = Uuid();

  static const _methods = <({String key, String label, bool hasReceipt})>[
    (key: 'CASH', label: 'نقداً (كاش)', hasReceipt: false),
    (key: 'BANKILY', label: 'بنكيلي', hasReceipt: true),
    (key: 'MASRVI', label: 'مصرفي', hasReceipt: true),
    (key: 'SEDAD', label: 'سداد', hasReceipt: true),
    (key: 'CLICK', label: 'كليك', hasReceipt: true),
    (key: 'DEBT', label: 'آجل (دين)', hasReceipt: false),
  ];

  final List<_PaymentLine> _lines = [];
  final _noteCtrl = TextEditingController();
  final _picker = ImagePicker();

  DateTime _txDate = DateTime.now();
  String? _selectedCustomerId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(currencyUnitProvider);
    final totalDisp =
        CurrencyConverter.toDisplay(widget.totalMru, unit).round(scale: 2);
    _lines.add(
      _PaymentLine(
        method: 'CASH',
        controller: TextEditingController(text: totalDisp.toString()),
      ),
    );
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.controller.dispose();
    }
    _noteCtrl.dispose();
    super.dispose();
  }

  Decimal _parseDisplay(String text) {
    final v = Decimal.tryParse(text.trim().replaceAll(',', '.'));
    if (v == null || v <= Decimal.zero) return Decimal.zero;
    return v;
  }

  void _onCurrencyChanged(CurrencyUnit next) {
    final prev = ref.read(currencyUnitProvider);
    if (prev == next) return;
    for (final line in _lines) {
      final oldDisp = _parseDisplay(line.controller.text);
      if (oldDisp > Decimal.zero) {
        final mru = CurrencyConverter.fromDisplay(oldDisp, prev);
        final newDisp = CurrencyConverter.toDisplay(mru, next).round(scale: 2);
        line.controller.text = newDisp.toString();
      }
    }
    ref.read(currencyUnitProvider.notifier).state = next;
    setState(() {});
  }

  void _addPaymentLine(Decimal remainingDisp) {
    final used = _lines.map((l) => l.method).toSet();
    final nextMethod = _methods
        .map((m) => m.key)
        .firstWhere((k) => !used.contains(k), orElse: () => 'BANKILY');
    final initialText = remainingDisp > Decimal.zero
        ? remainingDisp.round(scale: 2).toString()
        : '';
    setState(() {
      _lines.add(
        _PaymentLine(
          method: nextMethod,
          controller: TextEditingController(text: initialText),
        ),
      );
    });
  }

  void _removePaymentLine(int index) {
    if (_lines.length <= 1) return;
    setState(() {
      final removed = _lines.removeAt(index);
      removed.controller.dispose();
    });
  }

  Future<void> _pickReceiptForLine(_PaymentLine line) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('التقاط صورة الإيصال بالكاميرا'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('اختيار صورة من المعرض'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 80);
    if (picked != null && mounted) {
      setState(() => line.receiptPath = picked.path);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _txDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _txDate = picked);
    }
  }

  Future<void> _quickAddCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة عميل جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم العميل'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الهاتف (اختياري)'),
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
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final id = _uuid.v4();
      await ref.read(appDatabaseProvider).addCustomer(
            id: id,
            fullName: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
          );
      if (mounted) setState(() => _selectedCustomerId = id);
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _savePurchase(List<Customer> customers) async {
    final unit = ref.read(currencyUnitProvider);
    final splitsMru = <String, Decimal>{};
    final receiptsByMethod = <String, String?>{};

    for (final line in _lines) {
      final disp = _parseDisplay(line.controller.text);
      if (disp > Decimal.zero) {
        final mru = CurrencyConverter.fromDisplay(disp, unit);
        splitsMru[line.method] = (splitsMru[line.method] ?? Decimal.zero) + mru;
        if (line.receiptPath != null) {
          receiptsByMethod[line.method] = line.receiptPath;
        }
      }
    }

    final debtMru = splitsMru['DEBT'] ?? Decimal.zero;
    if (debtMru > Decimal.zero && _selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار العميل لتسجيل المبلغ الآجل.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final txId = _uuid.v4();
      final db = ref.read(appDatabaseProvider);

      await db.savePurchase(
        tx: TransactionsCompanion.insert(
          id: txId,
          batchId: widget.batch.id,
          customerId: drift.Value(_selectedCustomerId),
          type: 'BUY',
          weightGrams: widget.weightGrams,
          measuredKarat: widget.measuredKarat,
          base22Mru: widget.base22Mru,
          totalMru: widget.totalMru,
          syncStatus: const drift.Value('PENDING'),
          createdAt: _txDate,
        ),
        splits: [
          for (final entry in splitsMru.entries)
            PaymentSplitsCompanion.insert(
              id: _uuid.v4(),
              transactionId: txId,
              method: entry.key,
              amountMru: entry.value,
              receiptPath: drift.Value(receiptsByMethod[entry.key]),
            ),
        ],
        customerId: _selectedCustomerId,
        debtMru: debtMru,
      );

      unawaited(ref.read(syncServiceProvider).syncPending());

      final newBatchWeight = widget.currentBatchWeight + widget.weightGrams;
      final reachedTarget = newBatchWeight >= widget.batch.targetGrams;
      final customerName = _selectedCustomerId == null
          ? null
          : customers
              .where((c) => c.id == _selectedCustomerId)
              .map((c) => c.fullName)
              .firstOrNull;

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: Icon(
            reachedTarget ? Icons.workspace_premium : Icons.check_circle_rounded,
            color: reachedTarget ? AppColors.gold : AppColors.okColor(ctx),
            size: 48,
          ),
          title: Text(
            reachedTarget
                ? 'تم الحفظ — السبيكة جاهزة للبيع!'
                : 'تم حفظ العملية بنجاح',
          ),
          content: Text(
            reachedTarget
                ? 'بلغ وزن الدفعة "${widget.batch.name}" $newBatchWeight غ ووصل إلى الهدف (${widget.batch.targetGrams} غ).'
                : 'تم حفظ الفاتورة محلياً وتحديث الدفعة والديون.',
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () async {
                const pdf = PdfService();
                final file = await pdf.generatePurchaseInvoice(
                  transactionId: txId,
                  batchName: widget.batch.name,
                  weightGrams: widget.weightGrams,
                  measuredKarat: widget.measuredKarat,
                  base22Mru: widget.base22Mru,
                  totalMru: widget.totalMru,
                  splitsMru: splitsMru,
                  unit: unit,
                  customerName: customerName,
                );
                await pdf.sharePdf(
                  file,
                  subject: 'فاتورة شراء ذهب — عيار الذهب',
                );
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('مشاركة الفاتورة PDF'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('تم'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final totalDisp =
        CurrencyConverter.toDisplay(widget.totalMru, unit).round(scale: 2);
    final enteredSplits = _lines.map((l) => _parseDisplay(l.controller.text));
    final remaining = GoldCalculator.remaining(totalDisp, enteredSplits);
    final isBalanced = remaining.abs() <= Decimal.parse('0.05');
    final hasDebt = _lines.any(
      (l) => l.method == 'DEBT' && _parseDisplay(l.controller.text) > Decimal.zero,
    );
    final db = ref.watch(appDatabaseProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إتمام الدفع'),
      ),
      body: StreamBuilder<List<Customer>>(
        stream: db.watchCustomers(),
        builder: (context, custSnap) {
          final customers = custSnap.data ?? const [];

          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // شريط ملخص القطعة الذهبية
                AppRecessedBox(
                  radius: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${widget.weightGrams} غ • عيار ${widget.measuredKarat}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${_numFmt.format(totalDisp.toDouble())} $unitCode',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // البطاقة الرئيسية المستوحاة من الصورة المرجعية
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. العميل (Client)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _FieldLabel(
                            hasDebt ? 'العميل (مطلوب للآجل)' : 'العميل',
                          ),
                          InkWell(
                            onTap: _quickAddCustomer,
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    'عميل جديد',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        key: ValueKey(_selectedCustomerId),
                        initialValue: _selectedCustomerId,
                        isExpanded: true,
                        hint: Text(
                          'اختر عميلاً أو اتركه فارغاً',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        items: [
                          for (final c in customers)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                c.fullName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedCustomerId = v),
                      ),

                      const SizedBox(height: 16),

                      // 2. صف المبلغ + العملة + التاريخ (مطابق للصورة المرجعية)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // المبلغ الإجمالي
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    _FieldLabel('المبلغ'),
                                    SizedBox(width: 5),
                                    Icon(
                                      Icons.calculate_outlined,
                                      size: 15,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                AppRecessedBox(
                                  radius: 13,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 13,
                                  ),
                                  child: Text(
                                    _numFmt.format(totalDisp.toDouble()),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // العملة
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _FieldLabel('العملة'),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<CurrencyUnit>(
                                  key: ValueKey(unit),
                                  initialValue: unit,
                                  isDense: true,
                                  isExpanded: true,
                                  iconSize: 18,
                                  decoration: const InputDecoration(
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 12,
                                    ),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: CurrencyUnit.mro,
                                      child: Text(
                                        'MRO',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: CurrencyUnit.mru,
                                      child: Text(
                                        'MRU',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) _onCurrencyChanged(v);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // التاريخ
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _FieldLabel('التاريخ'),
                                const SizedBox(height: 6),
                                InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: _pickDate,
                                  child: Container(
                                    height: 48,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.cardBg(context),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: AppColors.cardBorder(context),
                                      ),
                                    ),
                                    child: Text(
                                      _dateFmt.format(_txDate),
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // 3. وسيلة الدفع (صف واحد افتراضياً مع إمكانية التقسيم عند الحاجة)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const _FieldLabel('وسيلة الدفع'),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isBalanced
                                  ? AppColors.okColor(context)
                                      .withValues(alpha: 0.12)
                                  : AppColors.dangerColor(context)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isBalanced
                                  ? 'متطابق تماماً'
                                  : remaining > Decimal.zero
                                      ? 'متبقي ${_numFmt.format(remaining.toDouble())} $unitCode'
                                      : 'زيادة ${_numFmt.format(remaining.abs().toDouble())} $unitCode',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isBalanced
                                    ? AppColors.okColor(context)
                                    : AppColors.dangerColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      for (var i = 0; i < _lines.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _PaymentLineRow(
                          line: _lines[i],
                          methods: _methods,
                          canRemove: _lines.length > 1,
                          onMethodChanged: (m) =>
                              setState(() => _lines[i].method = m),
                          onAmountChanged: () => setState(() {}),
                          onPickReceipt: () => _pickReceiptForLine(_lines[i]),
                          onRemove: () => _removePaymentLine(i),
                        ),
                      ],

                      const SizedBox(height: 10),

                      if (_lines.length < _methods.length)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => _addPaymentLine(remaining),
                            icon: const Icon(Icons.add_circle_outline_rounded,
                                size: 18),
                            label: const Text(
                              'إضافة وسيلة دفع أخرى (تقسيم الدفع)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),

                      const SizedBox(height: 12),

                      // 4. البيان / الملاحظة + زر المرفق (مطابق للصورة المرجعية)
                      const _FieldLabel('البيان / ملاحظة'),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _noteCtrl,
                              decoration: const InputDecoration(
                                hintText: 'مثال: دفعة شراء ذهب...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppSquareIconButton(
                            icon: _lines.any((l) => l.receiptPath != null)
                                ? Icons.check_circle_outline_rounded
                                : Icons.attach_file_rounded,
                            active: _lines.any((l) => l.receiptPath != null),
                            tooltip: 'إرفاق صورة إيصال',
                            onTap: () => _pickReceiptForLine(_lines.last),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),

                      // 5. أزرار التأكيد السفلية (أخضر للتأكيد + إلغاء نظيف)
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.okColor(context),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(50),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: (_saving || !isBalanced)
                                  ? null
                                  : () => _savePurchase(customers),
                              child: _saving
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('تأكيد وحفظ'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(50),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _saving
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                              child: const Text('إلغاء'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted(context),
      ),
    );
  }
}

class _PaymentLineRow extends StatelessWidget {
  const _PaymentLineRow({
    required this.line,
    required this.methods,
    required this.canRemove,
    required this.onMethodChanged,
    required this.onAmountChanged,
    required this.onPickReceipt,
    required this.onRemove,
  });

  final _PaymentLine line;
  final List<({String key, String label, bool hasReceipt})> methods;
  final bool canRemove;
  final ValueChanged<String> onMethodChanged;
  final VoidCallback onAmountChanged;
  final VoidCallback onPickReceipt;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasReceiptOption =
        methods.firstWhere((m) => m.key == line.method).hasReceipt;

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: DropdownButtonFormField<String>(
            key: ValueKey(line.method),
            initialValue: line.method,
            isDense: true,
            isExpanded: true,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 12,
              ),
            ),
            items: [
              for (final m in methods)
                DropdownMenuItem(
                  value: m.key,
                  child: Text(
                    m.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onMethodChanged(v);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: TextField(
            controller: line.controller,
            onChanged: (_) => onAmountChanged(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(
              hintText: '0',
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
        ),
        if (hasReceiptOption) ...[
          const SizedBox(width: 6),
          AppSquareIconButton(
            icon: line.receiptPath != null
                ? Icons.check_circle_rounded
                : Icons.attach_file_rounded,
            active: line.receiptPath != null,
            tooltip: 'إرفاق إيصال التحويل',
            onTap: onPickReceipt,
          ),
        ],
        if (canRemove) ...[
          const SizedBox(width: 4),
          IconButton(
            onPressed: onRemove,
            tooltip: 'إزالة',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.dangerColor(context),
            ),
          ),
        ],
      ],
    );
  }
}
