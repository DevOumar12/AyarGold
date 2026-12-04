import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' as drift;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import '../domain/gold_calculator.dart';

/// شاشة تقسيم الدفع المختلط (FR-UI-03 & UX 6.3):
/// كاش، بنكيلي، مصرفي، سداد، كليك، دين + إرفاق صور الإيصالات + حفظ ACID وتوليد PDF.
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
  static const _uuid = Uuid();
  static const _methods = <({String key, String label, bool hasReceipt})>[
    (key: 'CASH', label: 'نقداً (كاش)', hasReceipt: false),
    (key: 'BANKILY', label: 'بنكيلي (Bankily)', hasReceipt: true),
    (key: 'MASRVI', label: 'مصرفي (Masrvi)', hasReceipt: true),
    (key: 'SEDAD', label: 'سداد (Sedad)', hasReceipt: true),
    (key: 'CLICK', label: 'كليك (Click)', hasReceipt: true),
    (key: 'DEBT', label: 'آجل (دين)', hasReceipt: false),
  ];

  final Map<String, TextEditingController> _controllers = {
    for (final m in _methods) m.key: TextEditingController(),
  };
  final Map<String, String?> _receiptPaths = {};
  final _picker = ImagePicker();

  String? _selectedCustomerId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // تعبئة المبلغ كاملاً في الكاش افتراضياً لتقليل النقرات (UX 6.3)
    final unit = ref.read(currencyUnitProvider);
    final totalDisp =
        CurrencyConverter.toDisplay(widget.totalMru, unit).round(scale: 2);
    _controllers['CASH']!.text = totalDisp.toString();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Decimal _parseDisplay(String text) {
    final v = Decimal.tryParse(text.trim().replaceAll(',', '.'));
    if (v == null || v <= Decimal.zero) return Decimal.zero;
    return v;
  }

  Future<void> _pickReceipt(String methodKey) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('التقاط صورة بالكاميرا'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('اختيار من المعرض'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 80);
    if (picked != null && mounted) {
      setState(() => _receiptPaths[methodKey] = picked.path);
    }
  }

  Future<void> _quickAddCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة عميل سريع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم العميل'),
            ),
            const SizedBox(height: 8),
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
    for (final m in _methods) {
      final disp = _parseDisplay(_controllers[m.key]!.text);
      if (disp > Decimal.zero) {
        splitsMru[m.key] = CurrencyConverter.fromDisplay(disp, unit);
      }
    }

    final debtMru = splitsMru['DEBT'] ?? Decimal.zero;
    if (debtMru > Decimal.zero && _selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار العميل لتسجيل مبلغ الدين.')),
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
          createdAt: DateTime.now(),
        ),
        splits: [
          for (final entry in splitsMru.entries)
            PaymentSplitsCompanion.insert(
              id: _uuid.v4(),
              transactionId: txId,
              method: entry.key,
              amountMru: entry.value,
              receiptPath: drift.Value(_receiptPaths[entry.key]),
            ),
        ],
        customerId: _selectedCustomerId,
        debtMru: debtMru,
      );

      // تشغيل المزامنة السحابية في الخلفية دون تعطيل الواجهة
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
            reachedTarget ? Icons.workspace_premium : Icons.check_circle,
            color: reachedTarget ? AppColors.gold : AppColors.ok,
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
                : 'تم حفظ الفاتورة محلياً (Offline-First) وتحديث الدفعة والديون.',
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
                await pdf.sharePdf(file, subject: 'فاتورة شراء ذهب');
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('مشاركة الفاتورة PDF'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
              child: const Text('إنهاء'),
            ),
          ],
        ),
      );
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

    final enteredDisplays = [
      for (final m in _methods) _parseDisplay(_controllers[m.key]!.text),
    ];
    final remainingDisp = GoldCalculator.remaining(totalDisp, enteredDisplays);
    final isBalanced = remainingDisp.abs() <= Decimal.parse('0.01');
    final hasDebt = _parseDisplay(_controllers['DEBT']!.text) > Decimal.zero;

    return Scaffold(
      appBar: AppBar(title: const Text('تقسيم الدفع')),
      body: StreamBuilder<List<Customer>>(
        stream: ref.watch(appDatabaseProvider).watchCustomers(),
        builder: (context, snap) {
          final customers = snap.data ?? const [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // بطاقة الإجمالي والمتبقي (تنبيه فوري بالأحمر عند عدم التطابق — UX 6.3)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('الإجمالي المطلوب:'),
                          Text(
                            '${_numFmt.format(totalDisp.toDouble())} $unitCode',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.gold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: (isBalanced ? AppColors.ok : AppColors.danger)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isBalanced ? AppColors.ok : AppColors.danger,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isBalanced
                                  ? 'المجموع متطابق تماماً'
                                  : remainingDisp > Decimal.zero
                                      ? 'المتبقي غير الموزّع:'
                                      : 'زيادة عن المبلغ الإجمالي:',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isBalanced
                                    ? AppColors.ok
                                    : AppColors.danger,
                              ),
                            ),
                            Text(
                              '${_numFmt.format(remainingDisp.abs().toDouble())} $unitCode',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isBalanced
                                    ? AppColors.ok
                                    : AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              for (final m in _methods) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controllers[m.key],
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            textDirection: TextDirection.ltr,
                            decoration: InputDecoration(
                              labelText: '${m.label} ($unitCode)',
                              border: InputBorder.none,
                              hintText: '0',
                            ),
                          ),
                        ),
                        if (m.hasReceipt)
                          IconButton(
                            tooltip: 'إرفاق صورة الإيصال',
                            icon: Icon(
                              _receiptPaths[m.key] != null
                                  ? Icons.check_circle
                                  : Icons.camera_alt_outlined,
                              color: _receiptPaths[m.key] != null
                                  ? AppColors.ok
                                  : AppColors.gold,
                            ),
                            onPressed: () => _pickReceipt(m.key),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (hasDebt) ...[
                const SizedBox(height: 6),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'العميل المرتبط بالدين:',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextButton.icon(
                              onPressed: _quickAddCustomer,
                              icon: const Icon(Icons.person_add_alt_1, size: 18),
                              label: const Text('عميل جديد'),
                            ),
                          ],
                        ),
                        DropdownButtonFormField<String>(
                          key: ValueKey(_selectedCustomerId),
                          initialValue: _selectedCustomerId,
                          hint: const Text('اختر العميل من دفتر الديون'),
                          items: [
                            for (final c in customers)
                              DropdownMenuItem(
                                value: c.id,
                                child: Text(c.fullName),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedCustomerId = v),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: (_saving || !isBalanced)
                    ? null
                    : () => _savePurchase(customers),
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.ink,
                        ),
                      )
                    : const Text('تأكيد وحفظ العملية'),
              ),
            ],
          );
        },
      ),
    );
  }
}
