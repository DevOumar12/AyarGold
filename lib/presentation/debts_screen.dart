import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';

/// شاشة دفتر الديون (له / عليه) وتصدير كشوفات الحساب PDF وإرسال تنبيهات Brevo (FR-UI-05 / UC-7).
class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
  static const _uuid = Uuid();

  Future<void> _showAddCustomerDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final balanceCtrl = TextEditingController(text: '0');
    var isOwedToShop = true; // عليه للمحل (+) أو له لدى المحل (-)

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('إضافة عميل / مورد جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'الاسم الكامل'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رقم الهاتف (+222...)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: balanceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'الرصيد الافتتاحي (اختياري)',
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('عليه (مدين)')),
                    ButtonSegment(value: false, label: Text('له (دائن)')),
                  ],
                  selected: {isOwedToShop},
                  onSelectionChanged: (s) =>
                      setLocal(() => isOwedToShop = s.first),
                ),
              ],
            ),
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
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      final unit = ref.read(currencyUnitProvider);
      final raw = Decimal.tryParse(balanceCtrl.text.trim()) ?? Decimal.zero;
      final mru = CurrencyConverter.fromDisplay(raw.abs(), unit);
      final signed = isOwedToShop ? mru : -mru;

      await ref.read(appDatabaseProvider).addCustomer(
            id: _uuid.v4(),
            fullName: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
            initialBalanceMru: signed,
          );
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    balanceCtrl.dispose();
  }

  void _openCustomerDetails(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CustomerDetailSheet(customer: customer),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return Scaffold(
      appBar: AppBar(title: const Text('دفتر الديون')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddCustomerDialog(context, ref),
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.ink,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('عميل جديد'),
      ),
      body: StreamBuilder<List<Customer>>(
        stream: db.watchCustomers(),
        builder: (context, snapshot) {
          final customers = snapshot.data ?? const [];

          final totalReceivableMru = customers
              .where((c) => c.balanceMru > Decimal.zero)
              .fold<Decimal>(Decimal.zero, (s, c) => s + c.balanceMru);
          final totalPayableMru = customers
              .where((c) => c.balanceMru < Decimal.zero)
              .fold<Decimal>(Decimal.zero, (s, c) => s + c.balanceMru.abs());

          final recDisp =
              CurrencyConverter.toDisplay(totalReceivableMru, unit);
          final payDisp = CurrencyConverter.toDisplay(totalPayableMru, unit);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('لك في السوق (عليه)',
                                  style: TextStyle(fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(
                                '${_numFmt.format(recDisp.toDouble())} $unitCode',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.ok,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('عليك للموردين (له)',
                                  style: TextStyle(fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(
                                '${_numFmt.format(payDisp.toDouble())} $unitCode',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: customers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.receipt_long_outlined,
                                size: 56, color: AppColors.gold),
                            const SizedBox(height: 12),
                            const Text(
                              'دفتر الديون فارغ حالياً',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () =>
                                  _showAddCustomerDialog(context, ref),
                              icon: const Icon(Icons.person_add_alt_1),
                              label: const Text('إضافة أول عميل'),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        itemCount: customers.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final c = customers[idx];
                          final disp =
                              CurrencyConverter.toDisplay(c.balanceMru, unit);
                          final isDebtor = c.balanceMru > Decimal.zero;
                          final isCreditor = c.balanceMru < Decimal.zero;

                          return Card(
                            child: ListTile(
                              onTap: () => _openCustomerDetails(context, ref, c),
                              leading: CircleAvatar(
                                backgroundColor:
                                    AppColors.gold.withValues(alpha: 0.2),
                                child: Text(
                                  c.fullName.characters.first,
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(
                                c.fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(c.phone ?? 'بدون رقم هاتف'),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${_numFmt.format(disp.abs().toDouble())} $unitCode',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: isDebtor
                                          ? AppColors.ok
                                          : isCreditor
                                              ? AppColors.danger
                                              : AppColors.muted,
                                    ),
                                  ),
                                  Text(
                                    isDebtor
                                        ? 'عليه'
                                        : isCreditor
                                            ? 'له'
                                            : 'مصفّر',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CustomerDetailSheet extends ConsumerStatefulWidget {
  const _CustomerDetailSheet({required this.customer});

  final Customer customer;

  @override
  ConsumerState<_CustomerDetailSheet> createState() =>
      _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends ConsumerState<_CustomerDetailSheet> {
  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
  static final _dateFmt = DateFormat('yyyy-MM-dd HH:mm');

  final _amountCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _adjustBalance({required bool isPaymentFromCustomer}) async {
    final parsed = Decimal.tryParse(_amountCtrl.text.trim());
    if (parsed == null || parsed <= Decimal.zero) return;

    final unit = ref.read(currencyUnitProvider);
    final mru = CurrencyConverter.fromDisplay(parsed, unit);
    final delta = isPaymentFromCustomer ? -mru : mru;

    await ref.read(appDatabaseProvider).adjustCustomerBalance(
          customerId: widget.customer.id,
          deltaMru: delta,
        );
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _exportPdf() async {
    setState(() => _busy = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final unit = ref.read(currencyUnitProvider);
      final history = await db.getCustomerTransactions(widget.customer.id);
      const pdf = PdfService();
      final file = await pdf.generateCustomerStatement(
        customer: widget.customer,
        history: history,
        unit: unit,
      );
      await pdf.sharePdf(
        file,
        subject: 'كشف حساب ${widget.customer.fullName}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendBrevoNotice() async {
    final client = SupabaseConfig.clientOrNull;
    final phone = widget.customer.phone?.trim();
    if (client == null || phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تأكد من ربط Supabase وتوفر رقم هاتف العميل.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await client.functions.invoke(
        'send-debt-notice',
        body: {
          'customer_id': widget.customer.id,
          'channel': 'SMS',
          'recipient': phone,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال إشعار الرصيد عبر Brevo بنجاح.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر الإرسال: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final balanceDisp =
        CurrencyConverter.toDisplay(widget.customer.balanceMru, unit);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.customer.fullName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'الرصيد الحالي: ${_numFmt.format(balanceDisp.abs().toDouble())} $unitCode '
              '(${widget.customer.balanceMru >= Decimal.zero ? 'عليه' : 'له'})',
              style: const TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: 'مبلغ التسوية أو الإضافة ($unitCode)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        _adjustBalance(isPaymentFromCustomer: true),
                    child: const Text('تسجيل سداد (قبض)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _adjustBalance(isPaymentFromCustomer: false),
                    child: const Text('إضافة دين جديد'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _exportPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('كشف حساب PDF'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _sendBrevoNotice,
                    icon: const Icon(Icons.sms_outlined),
                    label: const Text('إشعار عبر Brevo'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<GoldTransaction>>(
              future: ref
                  .read(appDatabaseProvider)
                  .getCustomerTransactions(widget.customer.id),
              builder: (context, snap) {
                final items = snap.data ?? const [];
                if (items.isEmpty) {
                  return const Text(
                    'لا توجد عمليات ذهب مرتبطة بهذا العميل بعد.',
                    style: TextStyle(fontSize: 12),
                  );
                }
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final tx = items[i];
                      final totalDisp =
                          CurrencyConverter.toDisplay(tx.totalMru, unit);
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${tx.weightGrams}غ — عيار ${tx.measuredKarat}',
                        ),
                        subtitle: Text(_dateFmt.format(tx.createdAt)),
                        trailing: Text(
                          '${_numFmt.format(totalDisp.toDouble())} $unitCode',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
