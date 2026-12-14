import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import 'transaction_detail_screen.dart';
import 'widgets/app_surface.dart';

const _kSettlementMethods = <({String key, String label})>[
  (key: 'CASH', label: 'نقداً (كاش)'),
  (key: 'BANKILY', label: 'بنكيلي'),
  (key: 'MASRVI', label: 'مصرفي'),
  (key: 'SEDAD', label: 'سداد'),
  (key: 'CLICK', label: 'كليك'),
];

String _settlementMethodLabel(String key) {
  for (final m in _kSettlementMethods) {
    if (m.key == key) return m.label;
  }
  return key;
}

String _settlementKindLabel(String kind) => switch (kind) {
      'PAY_TO_CUSTOMER' => 'تسديد للعميل',
      'ADD_SHOP_DEBT' => 'زيادة دين على المحل',
      'RECEIVE_FROM_CUSTOMER' => 'سداد من العميل',
      'ADD_CLIENT_DEBT' => 'زيادة دين على العميل',
      _ => 'تسوية',
    };

enum _ClientFilter { all, owedToShop, owedByShop }

/// شاشة العملاء ودفتر الديون (مطابقة لتصميم قائمة العملاء وكشف الحساب).
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static const _uuid = Uuid();

  final _searchCtrl = TextEditingController();
  _ClientFilter _filter = _ClientFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddOrEditCustomerDialog({Customer? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final balanceCtrl = TextEditingController(text: '0');
    var isOwedToShop = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing == null ? 'إضافة عميل جديد' : 'تعديل بيانات العميل',
          ),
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
                if (existing == null) ...[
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
                  const SizedBox(height: 12),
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
      final db = ref.read(appDatabaseProvider);
      if (existing != null) {
        await db.updateCustomer(
          id: existing.id,
          fullName: nameCtrl.text.trim(),
          phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
        );
      } else {
        final unit = ref.read(currencyUnitProvider);
        final raw = Decimal.tryParse(balanceCtrl.text.trim()) ?? Decimal.zero;
        final mru = CurrencyConverter.fromDisplay(raw.abs(), unit);
        final signed = isOwedToShop ? mru : -mru;
        await db.addCustomer(
          id: _uuid.v4(),
          fullName: nameCtrl.text.trim(),
          phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
          initialBalanceMru: signed,
        );
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    balanceCtrl.dispose();
  }

  Future<void> _showQuickAdjustDialog(Customer customer) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CustomerSettlementSheet(customer: customer),
    );
  }

  Future<void> _confirmDeleteCustomer(Customer customer) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العميل'),
        content: Text('هل تريد حذف "${customer.fullName}" من قائمة العملاء؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(appDatabaseProvider).deleteCustomer(customer.id);
    }
  }

  void _cycleFilter() {
    setState(() {
      _filter = switch (_filter) {
        _ClientFilter.all => _ClientFilter.owedToShop,
        _ClientFilter.owedToShop => _ClientFilter.owedByShop,
        _ClientFilter.owedByShop => _ClientFilter.all,
      };
    });
  }

  void _openAccountPage(Customer customer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClientAccountScreen(customerId: customer.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    return StreamBuilder<List<Customer>>(
      stream: db.watchCustomers(),
      builder: (context, snap) {
        final all = snap.data ?? const [];
        final q = _searchCtrl.text.trim().toLowerCase();
        final filtered = all.where((c) {
          if (q.isNotEmpty && !c.fullName.toLowerCase().contains(q)) {
            return false;
          }
          if (_filter == _ClientFilter.owedToShop) {
            return c.balanceMru > Decimal.zero;
          }
          if (_filter == _ClientFilter.owedByShop) {
            return c.balanceMru < Decimal.zero;
          }
          return true;
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            // 1. الرأس العلوي: أيقونة + العنوان + عدد العملاء + زر إضافة عميل
            Row(
              children: [
                const AppIconBadge(
                  icon: Icons.people_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                const Text(
                  'العملاء',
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
                    '${all.length} عميل',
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
                      onTap: () => _showAddOrEditCustomerDialog(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                color: Colors.white, size: 18),
                            SizedBox(width: 4),
                            Text(
                              'إضافة عميل',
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

            const SizedBox(height: 16),

            // 2. شريط البحث والأدوات المربعة
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'ابحث باسم العميل...',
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
                  icon: Icons.filter_list_rounded,
                  tooltip: switch (_filter) {
                    _ClientFilter.all => 'الكل',
                    _ClientFilter.owedToShop => 'مدينون (عليهم)',
                    _ClientFilter.owedByShop => 'دائنون (لهم)',
                  },
                  active: _filter != _ClientFilter.all,
                  onTap: _cycleFilter,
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

            // 3. قائمة بطاقات العملاء
            if (filtered.isEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 36,
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 42,
                      color: AppColors.textMuted(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      all.isEmpty
                          ? 'لا يوجد عملاء مسجلون بعد'
                          : 'لا توجد نتائج مطابقة للبحث',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اضغط "إضافة عميل" لفتح حساب جديد وتتبع الديون والسداد.',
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
              for (final customer in filtered) ...[
                _ClientRowCard(
                  customer: customer,
                  unit: unit,
                  unitLabel: unitLabel,
                  numFmt: _numFmt,
                  onTap: () => _openAccountPage(customer),
                  onQuickAdjust: () => _showQuickAdjustDialog(customer),
                  onEdit: () => _showAddOrEditCustomerDialog(existing: customer),
                  onDelete: () => _confirmDeleteCustomer(customer),
                ),
                const SizedBox(height: 12),
              ],
          ],
        );
      },
    );
  }
}

class _ClientRowCard extends ConsumerWidget {
  const _ClientRowCard({
    required this.customer,
    required this.unit,
    required this.unitLabel,
    required this.numFmt,
    required this.onTap,
    required this.onQuickAdjust,
    required this.onEdit,
    required this.onDelete,
  });

  final Customer customer;
  final CurrencyUnit unit;
  final String unitLabel;
  final NumberFormat numFmt;
  final VoidCallback onTap;
  final VoidCallback onQuickAdjust;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final balDisp = CurrencyConverter.toDisplay(customer.balanceMru, unit);
    final isNegative = customer.balanceMru < Decimal.zero;
    final balanceColor = customer.balanceMru == Decimal.zero
        ? AppColors.textMuted(context)
        : (isNegative
            ? AppColors.dangerColor(context)
            : AppColors.okColor(context));

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchCustomerTransactions(customer.id),
      builder: (context, txSnap) {
        final txCount = txSnap.data?.length ?? 0;
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          onTap: onTap,
          child: Row(
            children: [
              // زر التسوية السريعة (+)
              IconButton(
                onPressed: onQuickAdjust,
                tooltip: 'تسوية / إضافة حركة',
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 4),
              // اسم العميل + شارة العدد + أيقونات التحكم الخفيفة
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            customer.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.recessedBg(context),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$txCount',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MiniIconBtn(
                          icon: Icons.edit_outlined,
                          onTap: onEdit,
                        ),
                        const SizedBox(width: 14),
                        _MiniIconBtn(
                          icon: Icons.delete_outline_rounded,
                          onTap: onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // الرصيد والعملة
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    numFmt.format(balDisp.abs().toDouble()),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: balanceColor,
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
            ],
          ),
        );
      },
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 17, color: AppColors.textMuted(context)),
      ),
    );
  }
}

/// شاشة تفاصيل حساب العميل وكشف المعاملات الجدولي (مطابقة للقطة الشاشة الخامسة).
class ClientAccountScreen extends ConsumerStatefulWidget {
  const ClientAccountScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<ClientAccountScreen> createState() =>
      _ClientAccountScreenState();
}

class _ClientAccountScreenState extends ConsumerState<ClientAccountScreen> {
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static final _dateFmt = DateFormat('dd/MM/yyyy', 'en_US');

  final _searchCtrl = TextEditingController();
  bool _busy = false;
  bool _sortAsc = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(Customer customer) async {
    setState(() => _busy = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final unit = ref.read(currencyUnitProvider);
      final history = await db.getCustomerTransactions(customer.id);
      const pdf = PdfService();
      final file = await pdf.generateCustomerStatement(
        customer: customer,
        history: history,
        unit: unit,
      );
      await pdf.sharePdf(file, subject: 'كشف حساب — ${customer.fullName}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendReminder(Customer customer) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضف مفاتيح Supabase لتفعيل الإرسال السحابي.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final unit = ref.read(currencyUnitProvider);
      final balDisp = CurrencyConverter.toDisplay(customer.balanceMru, unit);
      final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
      await client.functions.invoke(
        'send-debt-alert',
        body: {
          'customer_name': customer.fullName,
          'balance_text':
              '${_numFmt.format(balDisp.abs().toDouble())} $unitCode',
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال إشعار الرصيد بنجاح.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إرسال الإشعار: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _adjustBalance(Customer customer) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CustomerSettlementSheet(customer: customer),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    return StreamBuilder<List<Customer>>(
      stream: db.watchCustomers(),
      builder: (context, custSnap) {
        final customer = (custSnap.data ?? const [])
            .where((c) => c.id == widget.customerId)
            .firstOrNull;
        if (customer == null) {
          return const Scaffold(
            body: Center(child: Text('العميل غير موجود')),
          );
        }

        final balDisp = CurrencyConverter.toDisplay(customer.balanceMru, unit);
        final isNeg = customer.balanceMru < Decimal.zero;
        final balColor = customer.balanceMru == Decimal.zero
            ? AppColors.textMuted(context)
            : (isNeg
                ? AppColors.dangerColor(context)
                : AppColors.okColor(context));

        return StreamBuilder<List<GoldTransaction>>(
          stream: db.watchCustomerTransactions(customer.id),
          builder: (context, txSnap) {
            final rawTxs = List<GoldTransaction>.of(txSnap.data ?? const []);
            if (_sortAsc) {
              rawTxs.sort((a, b) => a.createdAt.compareTo(b.createdAt));
            }
            final q = _searchCtrl.text.trim().toLowerCase();
            final txs = q.isEmpty
                ? rawTxs
                : rawTxs.where((t) {
                    return t.id.toLowerCase().contains(q) ||
                        t.measuredKarat.toString().contains(q) ||
                        t.weightGrams.toString().contains(q);
                  }).toList();

            return Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    // 1. الرأس العلوي: زر رجوع + الاسم + عدد العمليات
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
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
                                  customer.fullName,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${rawTxs.length} معاملة',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                    ),

                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          // 2. بطاقة ملخص الحساب الاحترافية بعرض كامل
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
                                      onPressed: () => _adjustBalance(customer),
                                      icon: const Icon(
                                        Icons.add_card_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'تسوية',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                AppRecessedBox(
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                    horizontal: 16,
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        _numFmt.format(balDisp.abs().toDouble()),
                                        style: TextStyle(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          color: balColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        customer.balanceMru == Decimal.zero
                                            ? '$unitLabel (الرصيد متعادل)'
                                            : '$unitLabel (${customer.balanceMru > Decimal.zero ? 'عليه للمحل' : 'له لدى المحل'})',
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
                                              '${rawTxs.fold<Decimal>(Decimal.zero, (s, t) => s + t.weightGrams).toStringAsFixed(2)} غ',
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
                                                CurrencyConverter.toDisplay(
                                                  rawTxs.fold<Decimal>(
                                                    Decimal.zero,
                                                    (s, t) => s + t.totalMru,
                                                  ),
                                                  unit,
                                                ).toDouble(),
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

                          // 3. شريط البحث + الفرز + الإرسال + تصدير PDF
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
                                icon: Icons.send_outlined,
                                tooltip: 'إرسال إشعار بالرصيد',
                                onTap: _busy
                                    ? null
                                    : () => _sendReminder(customer),
                              ),
                              const SizedBox(width: 8),
                              AppSquareIconButton(
                                icon: Icons.picture_as_pdf_outlined,
                                tooltip: 'تصدير كشف حساب PDF',
                                onTap:
                                    _busy ? null : () => _exportPdf(customer),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // 4. جدول كشف الحساب النظيف (التاريخ | البيان | المبلغ | العيار)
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
                                if (txs.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      'لا توجد حركات مسجلة لهذا العميل حتى الآن.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  )
                                else
                                  for (var i = 0; i < txs.length; i++) ...[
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
                                            transaction: txs[i],
                                            customerName: customer.fullName,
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
                                                _dateFmt
                                                    .format(txs[i].createdAt),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 3,
                                              child: Text(
                                                '${txs[i].weightGrams} غ • عيار ${txs[i].measuredKarat}',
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
                                                      '+ ${_numFmt.format(CurrencyConverter.toDisplay(txs[i].totalMru, unit).toDouble())}',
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
                                                    Icons.chevron_right_rounded,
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

                          const SizedBox(height: 16),

                          // 5. سجل التسويات والدفعات (مع وسيلة الدفع وصورة الإيصال والملاحظة)
                          StreamBuilder<List<CustomerSettlement>>(
                            stream: db.watchCustomerSettlements(customer.id),
                            builder: (context, setSnap) {
                              final settlements = setSnap.data ??
                                  const <CustomerSettlement>[];
                              if (settlements.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 3.5,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          color: AppColors.primary,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'سجل التسويات والدفعات (${settlements.length})',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  AppCard(
                                    padding: EdgeInsets.zero,
                                    radius: 18,
                                    child: Column(
                                      children: [
                                        for (var i = 0;
                                            i < settlements.length;
                                            i++) ...[
                                          if (i > 0)
                                            Divider(
                                              height: 1,
                                              color:
                                                  AppColors.cardBorder(context),
                                            ),
                                          _SettlementRow(
                                            settlement: settlements[i],
                                            unit: unit,
                                            numFmt: _numFmt,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SettlementRow extends StatelessWidget {
  const _SettlementRow({
    required this.settlement,
    required this.unit,
    required this.numFmt,
  });

  final CustomerSettlement settlement;
  final CurrencyUnit unit;
  final NumberFormat numFmt;

  static final _dtFmt = DateFormat('dd/MM/yyyy • HH:mm', 'en_US');

  void _viewReceipt(BuildContext context, String path) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: const Text('صورة الإيصال'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('تعذّر تحميل صورة الإيصال.'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final amtDisp = CurrencyConverter.toDisplay(settlement.amountMru, unit);
    final isPayOut = settlement.kind == 'PAY_TO_CUSTOMER' ||
        settlement.kind == 'ADD_CLIENT_DEBT';
    final color = isPayOut
        ? AppColors.okColor(context)
        : AppColors.dangerColor(context);
    final hasReceipt = settlement.receiptPath != null &&
        settlement.receiptPath!.isNotEmpty &&
        File(settlement.receiptPath!).existsSync();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPayOut
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _settlementKindLabel(settlement.kind),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_settlementMethodLabel(settlement.paymentMethod)} • ${_dtFmt.format(settlement.createdAt)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted(context),
                  ),
                ),
                if (settlement.note != null && settlement.note!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    settlement.note!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ],
                if (hasReceipt) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _viewReceipt(context, settlement.receiptPath!),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.file(
                            File(settlement.receiptPath!),
                            width: 34,
                            height: 34,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'عرض الإيصال',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${numFmt.format(amtDisp.toDouble())} $unitCode',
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

/// نافذة التسوية الدقيقة للعميل: نوع التسوية + المبلغ + وسيلة الدفع + صورة الإيصال + ملاحظة.
class _CustomerSettlementSheet extends ConsumerStatefulWidget {
  const _CustomerSettlementSheet({required this.customer});

  final Customer customer;

  @override
  ConsumerState<_CustomerSettlementSheet> createState() =>
      _CustomerSettlementSheetState();
}

class _CustomerSettlementSheetState
    extends ConsumerState<_CustomerSettlementSheet> {
  static const _uuid = Uuid();
  static final _numFmt = NumberFormat('#,##0', 'en_US');
  final _picker = ImagePicker();

  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late String _kind;
  String _paymentMethod = 'CASH';
  String? _receiptPath;
  bool _saving = false;

  bool get _isShopOwesCustomer => widget.customer.balanceMru <= Decimal.zero;

  @override
  void initState() {
    super.initState();
    _kind = _isShopOwesCustomer ? 'PAY_TO_CUSTOMER' : 'RECEIVE_FROM_CUSTOMER';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked != null && mounted) {
      setState(() => _receiptPath = picked.path);
    }
  }

  Future<void> _confirm() async {
    final unit = ref.read(currencyUnitProvider);
    final raw = Decimal.tryParse(
      _amountCtrl.text.trim().replaceAll(',', '.'),
    );
    if (raw == null || raw <= Decimal.zero) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال مبلغ صحيح.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final amountMru = CurrencyConverter.fromDisplay(raw, unit);
      await ref.read(appDatabaseProvider).recordCustomerSettlement(
            settlementId: _uuid.v4(),
            customerId: widget.customer.id,
            kind: _kind,
            amountMru: amountMru,
            paymentMethod: _paymentMethod,
            receiptPath: _receiptPath,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          );
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تسجيل ${_settlementKindLabel(_kind)} بنجاح.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final balDisp = CurrencyConverter.toDisplay(widget.customer.balanceMru, unit);
    final balStatus = widget.customer.balanceMru < Decimal.zero
        ? 'له لدى المحل'
        : widget.customer.balanceMru > Decimal.zero
            ? 'عليه للمحل'
            : 'الحساب مصفّر';

    final segments = _isShopOwesCustomer
        ? const [
            ButtonSegment<String>(
              value: 'PAY_TO_CUSTOMER',
              label: Text('تسديد للعميل'),
            ),
            ButtonSegment<String>(
              value: 'ADD_SHOP_DEBT',
              label: Text('زيادة دين على المحل'),
            ),
          ]
        : const [
            ButtonSegment<String>(
              value: 'RECEIVE_FROM_CUSTOMER',
              label: Text('سداد من العميل'),
            ),
            ButtonSegment<String>(
              value: 'ADD_CLIENT_DEBT',
              label: Text('زيادة دين عليه'),
            ),
          ];

    final helperText = switch (_kind) {
      'PAY_TO_CUSTOMER' =>
        'أعطيت العميل هذا المبلغ — سينقص الدين المستحق له على المحل.',
      'ADD_SHOP_DEBT' =>
        'العميل ترك عندك هذا المبلغ — سيزداد الدين المستحق له على المحل.',
      'RECEIVE_FROM_CUSTOMER' =>
        'استلمت هذا المبلغ من العميل — سينقص الدين الذي عليه للمحل.',
      _ => 'أضفت هذا المبلغ على العميل — سيزداد الدين الذي عليه للمحل.',
    };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const AppIconBadge(
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تسوية — ${widget.customer.fullName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'الرصيد الحالي: ${_numFmt.format(balDisp.abs().toDouble())} $unitCode ($balStatus)',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: segments,
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 8),
              Text(
                helperText,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted(context),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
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
                key: ValueKey(_paymentMethod),
                initialValue: _paymentMethod,
                decoration: const InputDecoration(labelText: 'وسيلة الدفع'),
                items: [
                  for (final m in _kSettlementMethods)
                    DropdownMenuItem(value: m.key, child: Text(m.label)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 12),
              // إرفاق صورة الإيصال (اختياري)
              if (_receiptPath != null) ...[
                AppRecessedBox(
                  radius: 14,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(_receiptPath!),
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'تم إرفاق صورة الإيصال',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _receiptPath = null),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.dangerColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickReceipt(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('صورة الإيصال'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickReceipt(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('تصوير الإيصال'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.notes_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _confirm,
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
                label: const Text('تأكيد التسوية'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
