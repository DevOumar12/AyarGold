import 'dart:async';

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
import 'widgets/app_surface.dart';

bool isCashboxInflow(String type) =>
    type == 'CAPITAL_IN' || type == 'GOLD_SELL' || type == 'DEBT_REPAY_IN';

Decimal computeCashboxBalance(Iterable<CashboxEntry> entries) {
  var total = Decimal.zero;
  for (final e in entries) {
    if (isCashboxInflow(e.type)) {
      total += e.amountMru;
    } else {
      total -= e.amountMru;
    }
  }
  return total;
}

/// شاشة الصندوق: إدارة رأس المال، متابعة خصم مشتريات الذهب وإضافة مبيعات السبائك، وتسجيل المصاريف.
class CashboxScreen extends ConsumerStatefulWidget {
  const CashboxScreen({super.key});

  @override
  ConsumerState<CashboxScreen> createState() => _CashboxScreenState();
}

class _CashboxScreenState extends ConsumerState<CashboxScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateTimeFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');
  static const _uuid = Uuid();

  String _filter = 'ALL'; // ALL | CAPITAL | BUY | SELL | EXPENSE

  static const _paymentMethods = <({String key, String label})>[
    (key: 'CASH', label: 'نقداً (كاش)'),
    (key: 'BANKILY', label: 'بنكيلي'),
    (key: 'MASRVI', label: 'مصرفي'),
    (key: 'SEDAD', label: 'سداد'),
    (key: 'CLICK', label: 'كليك'),
  ];

  static const _expenseCategories = <String>[
    'إيجار المحل',
    'كهرباء وماء',
    'رواتب',
    'صهر وتنقية',
    'نقل ومواصلات',
    'ضيافة ونثريات',
    'أخرى',
  ];

  String _methodLabel(String key) {
    for (final m in _paymentMethods) {
      if (m.key == key) return m.label;
    }
    return key;
  }

  Future<void> _openEntrySheet({required String type}) async {
    final unit = ref.read(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final customCatCtrl = TextEditingController();
    var method = 'CASH';
    var selectedCategory =
        type == 'EXPENSE' ? _expenseCategories.first : '';

    final title = switch (type) {
      'CAPITAL_IN' => 'إيداع رأس مال في الصندوق',
      'CAPITAL_OUT' => 'سحب من الصندوق',
      _ => 'تسجيل مصروف جديد',
    };

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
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
                            icon: type == 'CAPITAL_IN'
                                ? Icons.add_card_rounded
                                : type == 'CAPITAL_OUT'
                                    ? Icons.outbox_rounded
                                    : Icons.receipt_long_rounded,
                            color: type == 'CAPITAL_IN'
                                ? AppColors.okColor(ctx)
                                : AppColors.dangerColor(ctx),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              title,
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
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          labelText: 'المبلغ ($unitCode)',
                          hintText: unit == CurrencyUnit.mro ? '100000' : '10000',
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (type == 'EXPENSE') ...[
                        Text(
                          'فئة المصروف',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted(ctx),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cat in _expenseCategories)
                              ChoiceChip(
                                label: Text(cat),
                                selected: selectedCategory == cat,
                                onSelected: (_) => setSheetState(
                                  () => selectedCategory = cat,
                                ),
                              ),
                          ],
                        ),
                        if (selectedCategory == 'أخرى') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: customCatCtrl,
                            decoration: const InputDecoration(
                              labelText: 'اسم المصروف',
                              hintText: 'مثال: صيانة الميزان',
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                      ],
                      DropdownButtonFormField<String>(
                        key: ValueKey(method),
                        initialValue: method,
                        decoration: const InputDecoration(
                          labelText: 'وسيلة الدفع',
                        ),
                        items: [
                          for (final m in _paymentMethods)
                            DropdownMenuItem(value: m.key, child: Text(m.label)),
                        ],
                        onChanged: (v) {
                          if (v != null) setSheetState(() => method = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: noteCtrl,
                        decoration: InputDecoration(
                          labelText: 'ملاحظة (اختياري)',
                          hintText: type == 'CAPITAL_IN'
                              ? 'مثال: رأس المال الافتتاحي'
                              : type == 'CAPITAL_OUT'
                                  ? 'مثال: سحب شخصي'
                                  : 'تفاصيل إضافية...',
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: type == 'CAPITAL_IN'
                              ? AppColors.okColor(ctx)
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () async {
                          final raw = Decimal.tryParse(
                            amountCtrl.text.trim().replaceAll(',', '.'),
                          );
                          if (raw == null || raw <= Decimal.zero) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('يرجى إدخال مبلغ صحيح أكبر من صفر.'),
                              ),
                            );
                            return;
                          }
                          final amountMru =
                              CurrencyConverter.fromDisplay(raw, unit);
                          final category = switch (type) {
                            'CAPITAL_IN' => 'إيداع رأس مال',
                            'CAPITAL_OUT' => 'سحب من الصندوق',
                            _ => selectedCategory == 'أخرى' &&
                                    customCatCtrl.text.trim().isNotEmpty
                                ? customCatCtrl.text.trim()
                                : selectedCategory,
                          };
                          await ref.read(appDatabaseProvider).addCashboxEntry(
                                id: _uuid.v4(),
                                type: type,
                                amountMru: amountMru,
                                paymentMethod: method,
                                category: category,
                                note: noteCtrl.text.trim().isEmpty
                                    ? null
                                    : noteCtrl.text.trim(),
                              );
                          unawaited(ref.read(syncServiceProvider).syncPending());
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('حفظ في الصندوق'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    amountCtrl.dispose();
    noteCtrl.dispose();
    customCatCtrl.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث الصندوق بنجاح.')),
      );
    }
  }

  Future<void> _confirmDelete(CashboxEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحركة'),
        content: const Text('هل تريد حذف هذه الحركة من سجل الصندوق؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerColor(ctx),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(appDatabaseProvider).deleteCashboxEntry(entry.id);
    }
  }

  bool _matchesFilter(CashboxEntry e) {
    return switch (_filter) {
      'CAPITAL' => e.type == 'CAPITAL_IN' || e.type == 'CAPITAL_OUT',
      'BUY' => e.type == 'GOLD_BUY' || e.type == 'DEBT_REPAY_OUT',
      'SELL' => e.type == 'GOLD_SELL' || e.type == 'DEBT_REPAY_IN',
      'EXPENSE' => e.type == 'EXPENSE',
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<CashboxEntry>>(
          stream: db.watchCashboxEntries(),
          builder: (context, snap) {
            final entries = snap.data ?? const <CashboxEntry>[];

            var capitalNetMru = Decimal.zero;
            var buysTotalMru = Decimal.zero;
            var sellsTotalMru = Decimal.zero;
            var expensesTotalMru = Decimal.zero;

            for (final e in entries) {
              switch (e.type) {
                case 'CAPITAL_IN':
                  capitalNetMru += e.amountMru;
                case 'CAPITAL_OUT':
                  capitalNetMru -= e.amountMru;
                case 'GOLD_BUY':
                case 'DEBT_REPAY_OUT':
                  buysTotalMru += e.amountMru;
                case 'GOLD_SELL':
                case 'DEBT_REPAY_IN':
                  sellsTotalMru += e.amountMru;
                case 'EXPENSE':
                  expensesTotalMru += e.amountMru;
              }
            }

            final balanceMru = computeCashboxBalance(entries);
            final balanceDisp = CurrencyConverter.toDisplay(balanceMru, unit);
            final capitalDisp =
                CurrencyConverter.toDisplay(capitalNetMru, unit);
            final buysDisp = CurrencyConverter.toDisplay(buysTotalMru, unit);
            final sellsDisp = CurrencyConverter.toDisplay(sellsTotalMru, unit);
            final expensesDisp =
                CurrencyConverter.toDisplay(expensesTotalMru, unit);

            final filtered = entries.where(_matchesFilter).toList();
            final isPositive = balanceMru >= Decimal.zero;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 1. الرأس العلوي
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
                        icon: Icons.account_balance_wallet_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'الصندوق والمصاريف',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          ref.read(currencyUnitProvider.notifier).state =
                              unit == CurrencyUnit.mro
                                  ? CurrencyUnit.mru
                                  : CurrencyUnit.mro;
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            unitCode,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. بطاقة رصيد الصندوق وتفصيل الحركات
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppRecessedBox(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                          vertical: 18,
                          horizontal: 16,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'الرصيد الحالي في الصندوق',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _numFmt.format(balanceDisp.toDouble()),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: isPositive
                                    ? AppColors.okColor(context)
                                    : AppColors.dangerColor(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$unitLabel ($unitCode)',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: 'رأس المال',
                              value: _numFmt.format(capitalDisp.toDouble()),
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatTile(
                              label: 'مبيعات السبائك (+)',
                              value: _numFmt.format(sellsDisp.toDouble()),
                              color: AppColors.okColor(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: 'مشتريات الذهب (-)',
                              value: _numFmt.format(buysDisp.toDouble()),
                              color: AppColors.dangerColor(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatTile(
                              label: 'المصاريف (-)',
                              value: _numFmt.format(expensesDisp.toDouble()),
                              color: AppColors.dangerColor(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3. أزرار الإجراءات السريعة (رأس مال / مصروف / سحب)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.okColor(context),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _openEntrySheet(type: 'CAPITAL_IN'),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'إيداع رأس مال',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerColor(context),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _openEntrySheet(type: 'EXPENSE'),
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        label: const Text(
                          'إضافة مصروف',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _openEntrySheet(type: 'CAPITAL_OUT'),
                  icon: const Icon(Icons.outbox_rounded, size: 18),
                  label: const Text('سحب من الصندوق'),
                ),

                const SizedBox(height: 16),

                // 4. فلاتر السجل
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        label: 'الكل',
                        selected: _filter == 'ALL',
                        onTap: () => setState(() => _filter = 'ALL'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'رأس المال',
                        selected: _filter == 'CAPITAL',
                        onTap: () => setState(() => _filter = 'CAPITAL'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'المشتريات',
                        selected: _filter == 'BUY',
                        onTap: () => setState(() => _filter = 'BUY'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'المبيعات',
                        selected: _filter == 'SELL',
                        onTap: () => setState(() => _filter = 'SELL'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'المصاريف',
                        selected: _filter == 'EXPENSE',
                        onTap: () => setState(() => _filter = 'EXPENSE'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 5. سجل حركات الصندوق
                if (filtered.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 34,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 40,
                          color: AppColors.textMuted(context),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'لا توجد حركات في الصندوق بعد',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'ابدأ بإيداع رأس المال، وستنقص مشتريات الذهب والمصاريف وتُضاف مبيعات السبائك تلقائياً.',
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
                  for (final entry in filtered) ...[
                    _CashboxEntryCard(
                      entry: entry,
                      unit: unit,
                      unitCode: unitCode,
                      numFmt: _numFmt,
                      dateText: _dateTimeFmt.format(entry.createdAt),
                      methodLabel: _methodLabel(entry.paymentMethod),
                      onDelete: (entry.type == 'CAPITAL_IN' ||
                              entry.type == 'CAPITAL_OUT' ||
                              entry.type == 'EXPENSE')
                          ? () => _confirmDelete(entry)
                          : null,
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppRecessedBox(
      radius: 12,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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

class _CashboxEntryCard extends StatelessWidget {
  const _CashboxEntryCard({
    required this.entry,
    required this.unit,
    required this.unitCode,
    required this.numFmt,
    required this.dateText,
    required this.methodLabel,
    this.onDelete,
  });

  final CashboxEntry entry;
  final CurrencyUnit unit;
  final String unitCode;
  final NumberFormat numFmt;
  final String dateText;
  final String methodLabel;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final inflow = isCashboxInflow(entry.type);
    final color =
        inflow ? AppColors.okColor(context) : AppColors.dangerColor(context);
    final disp = CurrencyConverter.toDisplay(entry.amountMru, unit);

    final icon = switch (entry.type) {
      'CAPITAL_IN' => Icons.add_card_rounded,
      'CAPITAL_OUT' => Icons.outbox_rounded,
      'GOLD_BUY' => Icons.shopping_bag_outlined,
      'GOLD_SELL' => Icons.sell_outlined,
      'EXPENSE' => Icons.receipt_long_rounded,
      _ => Icons.sync_alt_rounded,
    };

    final title = entry.category?.trim().isNotEmpty == true
        ? entry.category!.trim()
        : switch (entry.type) {
            'CAPITAL_IN' => 'إيداع رأس مال',
            'CAPITAL_OUT' => 'سحب من الصندوق',
            'GOLD_BUY' => 'شراء ذهب',
            'GOLD_SELL' => 'بيع سبيكة',
            'EXPENSE' => 'مصروف',
            'DEBT_REPAY_IN' => 'تحصيل دين',
            _ => 'سداد دين',
          };

    final subtitleParts = <String>[
      if (entry.note != null && entry.note!.trim().isNotEmpty)
        entry.note!.trim(),
      methodLabel,
      dateText,
    ];

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AppIconBadge(
            icon: icon,
            color: color,
            size: 40,
            iconSize: 19,
            circular: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleParts.join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
                '${inflow ? '+' : '-'}${numFmt.format(disp.toDouble())}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                unitCode,
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ),
          if (onDelete != null) ...[
            const SizedBox(width: 4),
            IconButton(
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: AppColors.textMuted(context),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }
}
