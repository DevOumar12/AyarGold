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
import 'widgets/app_surface.dart';

const _kPayMethods = <({String key, String label})>[
  (key: 'CASH', label: 'نقداً (كاش)'),
  (key: 'BANKILY', label: 'بنكيلي'),
  (key: 'MASRVI', label: 'مصرفي'),
  (key: 'SEDAD', label: 'سداد'),
  (key: 'CLICK', label: 'كليك'),
];

String _payMethodLabel(String key) {
  if (key == 'GOLD') return 'ذهب من المخزون';
  for (final m in _kPayMethods) {
    if (m.key == key) return m.label;
  }
  return key;
}

/// صفحة المستثمرين — سهلة وبسيطة لإدارة المبالغ المستلمة والدفعات أو التسوية بذهب من المخزون.
class InvestorsScreen extends ConsumerStatefulWidget {
  const InvestorsScreen({super.key});

  @override
  ConsumerState<InvestorsScreen> createState() => _InvestorsScreenState();
}

class _InvestorsScreenState extends ConsumerState<InvestorsScreen> {
  static const _uuid = Uuid();
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddInvestorDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final initialCtrl = TextEditingController();
    var method = 'CASH';
    final unit = ref.read(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppIconBadge(
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'إضافة مستثمر جديد',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'اسم المستثمر',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'رقم الهاتف (اختياري)',
                      prefixIcon: Icon(Icons.phone_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: initialCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textDirection: TextDirection.ltr,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: 'المبلغ المرسل مبدئياً ($unitCode) — اختياري',
                      prefixIcon: const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey(method),
                    initialValue: method,
                    decoration: const InputDecoration(labelText: 'وسيلة الاستلام'),
                    items: [
                      for (final m in _kPayMethods)
                        DropdownMenuItem(value: m.key, child: Text(m.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setSheetState(() => method = v);
                    },
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () {
                      if (nameCtrl.text.trim().isEmpty) return;
                      Navigator.pop(ctx, true);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('حفظ المستثمر'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      final rawInit = Decimal.tryParse(
        initialCtrl.text.trim().replaceAll(',', '.'),
      );
      final initMru = (rawInit != null && rawInit > Decimal.zero)
          ? CurrencyConverter.fromDisplay(rawInit, unit)
          : Decimal.zero;

      await ref.read(appDatabaseProvider).addInvestor(
            id: _uuid.v4(),
            fullName: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
            initialAmountMru: initMru,
            initialEntryId: initMru > Decimal.zero ? _uuid.v4() : null,
            initialMethod: method,
          );
    }

    nameCtrl.dispose();
    phoneCtrl.dispose();
    initialCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Investor>>(
          stream: db.watchInvestors(),
          builder: (context, snap) {
            final all = snap.data ?? const <Investor>[];
            final q = _searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? all
                : all
                    .where((inv) =>
                        inv.fullName.toLowerCase().contains(q) ||
                        (inv.phone?.toLowerCase().contains(q) ?? false))
                    .toList();

            var totalOwedToInvestorsMru = Decimal.zero; // له عندك (موجب)
            var totalOwedByInvestorsMru = Decimal.zero; // عليه لك (سالب)
            for (final inv in all) {
              if (inv.balanceMru > Decimal.zero) {
                totalOwedToInvestorsMru += inv.balanceMru;
              } else if (inv.balanceMru < Decimal.zero) {
                totalOwedByInvestorsMru += inv.balanceMru.abs();
              }
            }

            final owedToDisp =
                CurrencyConverter.toDisplay(totalOwedToInvestorsMru, unit);
            final owedByDisp =
                CurrencyConverter.toDisplay(totalOwedByInvestorsMru, unit);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 1. الرأس العلوي
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const AppIconBadge(
                      icon: Icons.handshake_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'المستثمرين',
                      style: TextStyle(
                        fontSize: 21,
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
                        '${all.length}',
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
                          onTap: _showAddInvestorDialog,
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
                                  'مستثمر',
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

                // 2. ملخص إجمالي المستثمرين (له / عليه)
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppRecessedBox(
                          radius: 14,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 10,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'للمستثمرين (لهم)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_numFmt.format(owedToDisp.toDouble())} $unitCode',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.okColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppRecessedBox(
                          radius: 14,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 10,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'على المستثمرين (عليهم)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_numFmt.format(owedByDisp.toDouble())} $unitCode',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.dangerColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3. شريط البحث
                SizedBox(
                  height: 44,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن مستثمر بالاسم أو الهاتف...',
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

                const SizedBox(height: 14),

                // 4. قائمة المستثمرين
                if (filtered.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 38,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.handshake_outlined,
                          size: 44,
                          color: AppColors.textMuted(context),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'لا يوجد مستثمرون بعد',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط «+ مستثمر» لإضافة مستثمر ومتابعة المبالغ والدفعات أو تسليم الذهب من المخزون.',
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
                  for (final inv in filtered) ...[
                    _InvestorTile(
                      investor: inv,
                      unit: unit,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              InvestorDetailScreen(investorId: inv.id),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InvestorTile extends StatelessWidget {
  const _InvestorTile({
    required this.investor,
    required this.unit,
    required this.onTap,
  });

  final Investor investor;
  final CurrencyUnit unit;
  final VoidCallback onTap;

  static final _numFmt = NumberFormat('#,##0', 'en_US');

  @override
  Widget build(BuildContext context) {
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final balDisp = CurrencyConverter.toDisplay(investor.balanceMru, unit);
    final isCredit = investor.balanceMru > Decimal.zero; // له
    final isDebit = investor.balanceMru < Decimal.zero; // عليه
    final statusLabel = isCredit
        ? 'له'
        : isDebit
            ? 'عليه'
            : 'مصفّر';
    final statusColor = isCredit
        ? AppColors.okColor(context)
        : isDebit
            ? AppColors.dangerColor(context)
            : AppColors.textMuted(context);
    final initial = investor.fullName.trim().isNotEmpty
        ? investor.fullName.trim().substring(0, 1)
        : 'م';

    return AppCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primarySoft(context),
              shape: BoxShape.circle,
            ),
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  investor.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (investor.phone != null && investor.phone!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    investor.phone!,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_numFmt.format(balDisp.abs().toDouble())} $unitCode',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: statusColor,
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
  }
}

/// صفحة تفاصيل مستثمر واحد: عرض الرصيد (له / عليه) + 3 أزرار بسيطة + سجل الحركات.
class InvestorDetailScreen extends ConsumerStatefulWidget {
  const InvestorDetailScreen({super.key, required this.investorId});

  final String investorId;

  @override
  ConsumerState<InvestorDetailScreen> createState() =>
      _InvestorDetailScreenState();
}

class _InvestorDetailScreenState extends ConsumerState<InvestorDetailScreen> {
  static const _uuid = Uuid();
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');

  /// نافذة بسيطة لتسجيل استلام مبلغ أو إرسال دفعة للمستثمر.
  Future<void> _openCashMovementSheet({required bool isReceived}) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var method = 'CASH';
    final unit = ref.read(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      AppIconBadge(
                        icon: isReceived
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        color: isReceived
                            ? AppColors.okColor(ctx)
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isReceived
                              ? 'استلام مبلغ من المستثمر'
                              : 'إرسال دفعة للمستثمر',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountCtrl,
                    autofocus: true,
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
                      labelText: 'المبلغ ($unitCode)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey(method),
                    initialValue: method,
                    decoration: const InputDecoration(labelText: 'وسيلة التحويل'),
                    items: [
                      for (final m in _kPayMethods)
                        DropdownMenuItem(value: m.key, child: Text(m.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setSheetState(() => method = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                      prefixIcon: Icon(Icons.notes_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isReceived
                          ? AppColors.okColor(ctx)
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final val = Decimal.tryParse(
                        amountCtrl.text.trim().replaceAll(',', '.'),
                      );
                      if (val == null || val <= Decimal.zero) return;
                      Navigator.pop(ctx, true);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      isReceived ? 'تأكيد الاستلام' : 'تأكيد إرسال الدفعة',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (ok == true) {
      final raw = Decimal.tryParse(
        amountCtrl.text.trim().replaceAll(',', '.'),
      );
      if (raw != null && raw > Decimal.zero) {
        final amountMru = CurrencyConverter.fromDisplay(raw, unit);
        await ref.read(appDatabaseProvider).recordInvestorCashMovement(
              entryId: _uuid.v4(),
              investorId: widget.investorId,
              type: isReceived ? 'RECEIVED' : 'PAID_CASH',
              amountMru: amountMru,
              paymentMethod: method,
              note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isReceived
                    ? 'تم تسجيل المبلغ المستلم بنجاح.'
                    : 'تم تسجيل الدفعة المرسلة بنجاح.',
              ),
            ),
          );
        }
      }
    }

    amountCtrl.dispose();
    noteCtrl.dispose();
  }

  /// نافذة تسليم ذهب من المخزون المتاح للمستثمر.
  Future<void> _openGoldFromStockSheet() async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _InvestorGoldFromStockSheet(
        investorId: widget.investorId,
      ),
    );
  }

  Future<void> _editInvestor(Investor inv) async {
    final nameCtrl = TextEditingController(text: inv.fullName);
    final phoneCtrl = TextEditingController(text: inv.phone ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بيانات المستثمر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الهاتف'),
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
      await ref.read(appDatabaseProvider).updateInvestor(
            id: inv.id,
            fullName: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
          );
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _confirmDelete(Investor inv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المستثمر'),
        content: Text(
          'هل تريد حذف المستثمر «${inv.fullName}» وجميع حركاته نهائياً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerColor(ctx),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(appDatabaseProvider).deleteInvestor(inv.id);
      if (mounted) Navigator.pop(context);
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
        child: StreamBuilder<Investor?>(
          stream: db.watchInvestor(widget.investorId),
          builder: (context, invSnap) {
            final inv = invSnap.data;
            if (inv == null) {
              return const Center(child: CircularProgressIndicator());
            }

            final balDisp = CurrencyConverter.toDisplay(inv.balanceMru, unit);
            final isCredit = inv.balanceMru > Decimal.zero; // له
            final isDebit = inv.balanceMru < Decimal.zero; // عليه
            final statusText = isCredit
                ? 'له لدى المحل'
                : isDebit
                    ? 'عليه للمحل'
                    : 'الحساب مصفّر';
            final statusColor = isCredit
                ? AppColors.okColor(context)
                : isDebit
                    ? AppColors.dangerColor(context)
                    : AppColors.textMuted(context);

            return StreamBuilder<List<InvestorEntry>>(
              stream: db.watchInvestorEntries(inv.id),
              builder: (context, entriesSnap) {
                final entries = entriesSnap.data ?? const <InvestorEntry>[];
                final totalReceivedMru = entries
                    .where((e) => e.type == 'RECEIVED')
                    .fold<Decimal>(Decimal.zero, (s, e) => s + e.amountMru);
                final totalPaidMru = entries
                    .where((e) => e.type != 'RECEIVED')
                    .fold<Decimal>(Decimal.zero, (s, e) => s + e.amountMru);

                final recvDisp =
                    CurrencyConverter.toDisplay(totalReceivedMru, unit);
                final paidDisp =
                    CurrencyConverter.toDisplay(totalPaidMru, unit);

                return Column(
                  children: [
                    // 1. الرأس العلوي
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  inv.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (inv.phone != null && inv.phone!.isNotEmpty)
                                  Text(
                                    inv.phone!,
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'edit') _editInvestor(inv);
                              if (v == 'delete') _confirmDelete(inv);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('تعديل البيانات'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('حذف المستثمر'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                        children: [
                          // 2. بطاقة الرصيد الصافي (له / عليه)
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppRecessedBox(
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 18,
                                    horizontal: 14,
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          statusText,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: statusColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        _numFmt.format(
                                          balDisp.abs().toDouble(),
                                        ),
                                        style: TextStyle(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          color: statusColor,
                                        ),
                                      ),
                                      Text(
                                        unitLabel,
                                        style: TextStyle(
                                          fontSize: 12,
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
                                          horizontal: 8,
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              'أرسل لك ($unitCode)',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: AppColors.textMuted(
                                                  context,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _numFmt.format(
                                                recvDisp.toDouble(),
                                              ),
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color:
                                                    AppColors.okColor(context),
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
                                              'أرسلت له / ذهب ($unitCode)',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: AppColors.textMuted(
                                                  context,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _numFmt.format(
                                                paidDisp.toDouble(),
                                              ),
                                              style: const TextStyle(
                                                fontSize: 13,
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

                                const SizedBox(height: 14),

                                // 3. أزرار العمليات الثلاثة البسيطة
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              AppColors.okColor(context),
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size.fromHeight(46),
                                        ),
                                        onPressed: () => _openCashMovementSheet(
                                          isReceived: true,
                                        ),
                                        icon: const Icon(
                                          Icons.arrow_downward_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('استلام مبلغ'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size.fromHeight(46),
                                        ),
                                        onPressed: () => _openCashMovementSheet(
                                          isReceived: false,
                                        ),
                                        icon: const Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('إرسال دفعة'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.primary,
                                      width: 1.3,
                                    ),
                                    minimumSize: const Size.fromHeight(46),
                                  ),
                                  onPressed: _openGoldFromStockSheet,
                                  icon: const Icon(
                                    Icons.diamond_outlined,
                                    size: 19,
                                  ),
                                  label: const Text(
                                    'تسليم ذهب من المخزون',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 4. سجل الحركات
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
                              Text(
                                'سجل الحركات (${entries.length})',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          if (entries.isEmpty)
                            AppCard(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'لا توجد حركات مسجلة لهذا المستثمر بعد.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                            )
                          else
                            AppCard(
                              padding: EdgeInsets.zero,
                              radius: 18,
                              child: Column(
                                children: [
                                  for (var i = 0; i < entries.length; i++) ...[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        color: AppColors.cardBorder(context),
                                      ),
                                    _EntryRow(
                                      entry: entries[i],
                                      unit: unit,
                                      dateFmt: _dateFmt,
                                      numFmt: _numFmt,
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

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.unit,
    required this.dateFmt,
    required this.numFmt,
  });

  final InvestorEntry entry;
  final CurrencyUnit unit;
  final DateFormat dateFmt;
  final NumberFormat numFmt;

  @override
  Widget build(BuildContext context) {
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final amtDisp = CurrencyConverter.toDisplay(entry.amountMru, unit);
    final isReceived = entry.type == 'RECEIVED';
    final isGold = entry.type == 'PAID_GOLD';

    final color = isReceived
        ? AppColors.okColor(context)
        : isGold
            ? AppColors.primary
            : AppColors.dangerColor(context);
    final icon = isReceived
        ? Icons.arrow_downward_rounded
        : isGold
            ? Icons.diamond_outlined
            : Icons.arrow_upward_rounded;
    final title = isReceived
        ? 'استلام مبلغ'
        : isGold
            ? 'تسليم ذهب من المخزون'
            : 'إرسال دفعة';

    final subParts = <String>[
      if (isGold &&
          entry.goldWeightGrams != null &&
          entry.goldKarat != null)
        '${entry.goldWeightGrams!.toStringAsFixed(2)} غ • عيار ${entry.goldKarat!.toStringAsFixed(2)}'
      else
        _payMethodLabel(entry.paymentMethod),
      dateFmt.format(entry.createdAt),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subParts.join(' • '),
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted(context),
                  ),
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    entry.note!,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isReceived ? '+' : '-'}${numFmt.format(amtDisp.toDouble())} $unitCode',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// نافذة تسليم سبيكة كاملة أو جزء منها (بالغرام) من المخزون المتاح للمستثمر.
class _InvestorGoldFromStockSheet extends ConsumerStatefulWidget {
  const _InvestorGoldFromStockSheet({required this.investorId});

  final String investorId;

  @override
  ConsumerState<_InvestorGoldFromStockSheet> createState() =>
      _InvestorGoldFromStockSheetState();
}

class _InvestorGoldFromStockSheetState
    extends ConsumerState<_InvestorGoldFromStockSheet> {
  static const _uuid = Uuid();
  static final _numFmt = NumberFormat('#,##0', 'en_US');

  String? _selectedBatchId;
  bool _isFullBatch = true;
  final _gramsCtrl = TextEditingController();
  final _valueCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _manualValueEdited = false;
  bool _saving = false;

  @override
  void dispose() {
    _gramsCtrl.dispose();
    _valueCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _recomputeSuggestedValue({
    required Decimal grams,
    required Decimal karat,
    required Decimal liveBase22Mru,
    required CurrencyUnit unit,
  }) {
    if (_manualValueEdited) return;
    final marketMru = grams > Decimal.zero && karat > Decimal.zero
        ? GoldCalculator.total(
            weightGrams: grams,
            karat: karat,
            base22Price: liveBase22Mru,
          )
        : Decimal.zero;
    final disp = CurrencyConverter.toDisplay(marketMru, unit).round(scale: 2);
    _valueCtrl.text = disp > Decimal.zero ? disp.toString() : '';
  }

  Future<void> _confirm({
    required GoldBatche batch,
    required List<GoldTransaction> batchBuys,
    required Decimal availableWeight,
    required Decimal weightedKarat,
    required Decimal totalBatchCostMru,
    required Decimal liveBase22Mru,
    required CurrencyUnit unit,
  }) async {
    final deliverGrams = _isFullBatch
        ? availableWeight
        : Decimal.tryParse(_gramsCtrl.text.trim().replaceAll(',', '.'));

    if (deliverGrams == null ||
        deliverGrams <= Decimal.zero ||
        deliverGrams > availableWeight) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'يرجى إدخال وزن صحيح بين 0.01 و ${availableWeight.toStringAsFixed(2)} غ.',
          ),
        ),
      );
      return;
    }

    final rawVal = Decimal.tryParse(
      _valueCtrl.text.trim().replaceAll(',', '.'),
    );
    if (rawVal == null || rawVal <= Decimal.zero) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال قيمة الذهب بشكل صحيح.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final isActuallyFull = _isFullBatch || deliverGrams >= availableWeight;
      final ratio = isActuallyFull || availableWeight == Decimal.zero
          ? Decimal.one
          : (deliverGrams / availableWeight)
              .toDecimal(scaleOnInfinitePrecision: 10);
      final proportionalCostMru = totalBatchCostMru * ratio;
      final valueMru = CurrencyConverter.fromDisplay(rawVal, unit);

      final userNote = _noteCtrl.text.trim();
      final autoTag = isActuallyFull
          ? 'تسليم ${batch.name} بالكامل'
          : 'تسليم جزء من ${batch.name} (${deliverGrams.toStringAsFixed(2)} غ)';
      final finalNote = userNote.isEmpty ? autoTag : '$autoTag — $userNote';

      await ref.read(appDatabaseProvider).recordInvestorGoldSettlement(
            entryId: _uuid.v4(),
            investorId: widget.investorId,
            buyTransactionIds: batchBuys.map((t) => t.id).toList(),
            sellTransactionId: _uuid.v4(),
            batchId: batch.id,
            totalWeightGrams: deliverGrams,
            weightedKarat: weightedKarat,
            base22Mru: liveBase22Mru,
            valueMru: valueMru,
            totalCostMru: proportionalCostMru,
            splitId: _uuid.v4(),
            isFullBatch: isActuallyFull,
            note: finalNote,
          );

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم خصم الذهب من المخزون وتسجيله في حساب المستثمر.'),
          ),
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
    final liveBase22Mru = ref.watch(base22MruProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: StreamBuilder<List<GoldBatche>>(
          stream: db.watchBatches(),
          builder: (context, batchSnap) {
            final allBatches = batchSnap.data ?? const <GoldBatche>[];
            return StreamBuilder<List<GoldTransaction>>(
              stream: db.watchAllTransactions(),
              builder: (context, txSnap) {
                final availableBuys = (txSnap.data ?? const <GoldTransaction>[])
                    .where((t) => t.type == 'BUY')
                    .toList();

                // تجميع الذهب المتاح حسب السبيكة
                final stockByBatch = <({
                  GoldBatche batch,
                  List<GoldTransaction> buys,
                  Decimal totalWeight,
                  Decimal weightedKarat,
                  Decimal totalCostMru,
                })>[];

                for (final b in allBatches) {
                  final bBuys =
                      availableBuys.where((t) => t.batchId == b.id).toList();
                  if (bBuys.isEmpty) continue;
                  final w = bBuys.fold<Decimal>(
                    Decimal.zero,
                    (s, t) => s + t.weightGrams,
                  );
                  if (w <= Decimal.zero) continue;
                  final cost = bBuys.fold<Decimal>(
                    Decimal.zero,
                    (s, t) => s + t.totalMru,
                  );
                  final k = GoldCalculator.weightedAverageKarat(
                    bBuys.map(
                      (t) => (weight: t.weightGrams, karat: t.measuredKarat),
                    ),
                  );
                  stockByBatch.add((
                    batch: b,
                    buys: bBuys,
                    totalWeight: w,
                    weightedKarat: k,
                    totalCostMru: cost,
                  ));
                }

                final selected = stockByBatch
                    .where((s) => s.batch.id == _selectedBatchId)
                    .firstOrNull;

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: Icons.diamond_outlined,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'تسليم ذهب من المخزون',
                              style: TextStyle(
                                fontSize: 17,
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
                      const SizedBox(height: 12),
                      if (stockByBatch.isEmpty)
                        AppRecessedBox(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'لا توجد سبائك متاحة في المخزون حالياً.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        )
                      else ...[
                        Text(
                          'اختر السبيكة (${stockByBatch.length} متاحة في المخزون):',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final item in stockByBatch) ...[
                          Builder(
                            builder: (_) {
                              final isSel =
                                  _selectedBatchId == item.batch.id;
                              final liveValMru = GoldCalculator.total(
                                weightGrams: item.totalWeight,
                                karat: item.weightedKarat,
                                base22Price: liveBase22Mru,
                              );
                              final liveValDisp = CurrencyConverter.toDisplay(
                                liveValMru,
                                unit,
                              );
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    setState(() {
                                      _selectedBatchId = item.batch.id;
                                      _isFullBatch = true;
                                      _gramsCtrl.text = item.totalWeight
                                          .toStringAsFixed(2);
                                      _manualValueEdited = false;
                                      _recomputeSuggestedValue(
                                        grams: item.totalWeight,
                                        karat: item.weightedKarat,
                                        liveBase22Mru: liveBase22Mru,
                                        unit: unit,
                                      );
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? AppColors.primarySoft(context)
                                          : AppColors.recessedBg(context),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSel
                                            ? AppColors.primary
                                            : AppColors.cardBorder(context),
                                        width: isSel ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isSel
                                              ? Icons.radio_button_checked_rounded
                                              : Icons.radio_button_off_rounded,
                                          color: isSel
                                              ? AppColors.primary
                                              : AppColors.textMuted(context),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.batch.name,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'المتاح: ${item.totalWeight.toStringAsFixed(2)} غ • عيار ${item.weightedKarat.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppColors.textMuted(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${_numFmt.format(liveValDisp.toDouble())} $unitCode',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        if (selected != null) ...[
                          const SizedBox(height: 6),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: true,
                                label: Text('السبيكة بالكامل'),
                              ),
                              ButtonSegment(
                                value: false,
                                label: Text('جزء منها (بالغرام)'),
                              ),
                            ],
                            selected: {_isFullBatch},
                            onSelectionChanged: (s) {
                              setState(() {
                                _isFullBatch = s.first;
                                _manualValueEdited = false;
                                if (_isFullBatch) {
                                  _gramsCtrl.text =
                                      selected.totalWeight.toStringAsFixed(2);
                                  _recomputeSuggestedValue(
                                    grams: selected.totalWeight,
                                    karat: selected.weightedKarat,
                                    liveBase22Mru: liveBase22Mru,
                                    unit: unit,
                                  );
                                } else {
                                  _gramsCtrl.clear();
                                  _valueCtrl.clear();
                                }
                              });
                            },
                          ),
                          if (!_isFullBatch) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _gramsCtrl,
                              autofocus: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              textDirection: TextDirection.ltr,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]'),
                                ),
                              ],
                              onChanged: (v) {
                                final g = Decimal.tryParse(
                                  v.trim().replaceAll(',', '.'),
                                );
                                _manualValueEdited = false;
                                _recomputeSuggestedValue(
                                  grams: g ?? Decimal.zero,
                                  karat: selected.weightedKarat,
                                  liveBase22Mru: liveBase22Mru,
                                  unit: unit,
                                );
                                setState(() {});
                              },
                              decoration: InputDecoration(
                                labelText:
                                    'الوزن المسلّم بالغرام (المتاح ${selected.totalWeight.toStringAsFixed(2)} غ)',
                                prefixIcon: const Icon(
                                  Icons.scale_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: _valueCtrl,
                            onChanged: (_) => _manualValueEdited = true,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textDirection: TextDirection.ltr,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                            decoration: InputDecoration(
                              labelText: 'القيمة المحتسبة للمستثمر ($unitCode)',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _noteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'ملاحظة (اختياري)',
                              prefixIcon: Icon(Icons.notes_rounded, size: 20),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _saving
                                ? null
                                : () => _confirm(
                                      batch: selected.batch,
                                      batchBuys: selected.buys,
                                      availableWeight: selected.totalWeight,
                                      weightedKarat: selected.weightedKarat,
                                      totalBatchCostMru: selected.totalCostMru,
                                      liveBase22Mru: liveBase22Mru,
                                      unit: unit,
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
                            label: Text(
                              _isFullBatch
                                  ? 'تأكيد تسليم السبيكة بالكامل'
                                  : 'تأكيد تسليم الجزء من السبيكة',
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
