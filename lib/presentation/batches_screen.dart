import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import '../domain/gold_calculator.dart';
import 'widgets/app_surface.dart';

/// شاشة إدارة الدفعات (السبائك) وحساب العيار المتوسط الموزون وصافي الربح.
class BatchesScreen extends ConsumerWidget {
  const BatchesScreen({super.key});

  static final _numFmt = NumberFormat('#,##0', 'en_US');
  static const _uuid = Uuid();

  Future<void> _showCreateBatchDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(
      text: 'سبيكة ${DateTime.now().day}/${DateTime.now().month}',
    );
    var targetGrams = 500;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('إنشاء دفعة (سبيكة) جديدة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم الدفعة'),
              ),
              const SizedBox(height: 14),
              const Text('الوزن المستهدف:'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [500, 1000].map((g) {
                  return ChoiceChip(
                    label: Text(g == 1000 ? '1 كغ (1000g)' : '500 غرام'),
                    selected: targetGrams == g,
                    onSelected: (_) => setLocal(() => targetGrams = g),
                  );
                }).toList(),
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
              child: const Text('إنشاء'),
            ),
          ],
        ),
      ),
    );

    if (created == true && nameCtrl.text.trim().isNotEmpty) {
      await ref.read(appDatabaseProvider).createBatch(
            id: _uuid.v4(),
            name: nameCtrl.text.trim(),
            targetGrams: Decimal.fromInt(targetGrams),
          );
    }
    nameCtrl.dispose();
  }

  Future<void> _showCloseBatchDialog({
    required BuildContext context,
    required WidgetRef ref,
    required GoldBatche batch,
    required Decimal totalCostMru,
  }) async {
    final unit = ref.read(currencyUnitProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final saleCtrl = TextEditingController();
    final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final parsedSale = Decimal.tryParse(saleCtrl.text.trim());
          final saleMru = parsedSale != null
              ? CurrencyConverter.fromDisplay(parsedSale, unit)
              : null;
          final profitDisp = saleMru != null
              ? CurrencyConverter.toDisplay(saleMru - totalCostMru, unit)
              : null;

          return AlertDialog(
            title: Text('إغلاق الدفعة: ${batch.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إجمالي تكلفة الشراء: ${_numFmt.format(costDisp.toDouble())} $unitCode',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: saleCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textDirection: TextDirection.ltr,
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(
                    labelText: 'سعر البيع الإجمالي ($unitCode)',
                  ),
                ),
                if (profitDisp != null) ...[
                  const SizedBox(height: 12),
                  AppRecessedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('صافي الربح المتوقع:'),
                        Text(
                          '${_numFmt.format(profitDisp.toDouble())} $unitCode',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: profitDisp >= Decimal.zero
                                ? AppColors.okColor(ctx)
                                : AppColors.dangerColor(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: parsedSale != null && parsedSale > Decimal.zero
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('إغلاق وتثبيت الربح'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      final parsed = Decimal.tryParse(saleCtrl.text.trim());
      if (parsed != null && parsed > Decimal.zero) {
        final saleMru = CurrencyConverter.fromDisplay(parsed, unit);
        await ref.read(appDatabaseProvider).closeBatch(
              batchId: batch.id,
              salePriceMru: saleMru,
            );
      }
    }
    saleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final unit = ref.watch(currencyUnitProvider);

    return StreamBuilder<List<GoldBatche>>(
      stream: db.watchBatches(),
      builder: (context, snap) {
        final batches = snap.data ?? const [];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            // 1. الرأس العلوي
            Row(
              children: [
                const AppIconBadge(
                  icon: Icons.inventory_2_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                const Text(
                  'الدفعات',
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
                    '${batches.length} سبيكة',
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
                        color: Color(0x443B63F6),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showCreateBatchDialog(context, ref),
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
                              'دفعة جديدة',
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

            if (batches.isEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 36,
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.layers_outlined,
                      size: 42,
                      color: AppColors.textMuted(context),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'لا توجد دفعات (سبائك) بعد',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أنشئ دفعة 500غ أو 1كغ لتجميع المشتريات وحساب العيار الموزون وصافي الربح.',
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
              for (final batch in batches) ...[
                _BatchCard(
                  batch: batch,
                  unit: unit,
                  onClose: (costMru) => _showCloseBatchDialog(
                    context: context,
                    ref: ref,
                    batch: batch,
                    totalCostMru: costMru,
                  ),
                ),
                const SizedBox(height: 14),
              ],
          ],
        );
      },
    );
  }
}

class _BatchCard extends ConsumerWidget {
  const _BatchCard({
    required this.batch,
    required this.unit,
    required this.onClose,
  });

  final GoldBatche batch;
  final CurrencyUnit unit;
  final ValueChanged<Decimal> onClose;

  static final _numFmt = NumberFormat('#,##0', 'en_US');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchBatchTransactions(batch.id),
      builder: (context, txSnap) {
        final items = (txSnap.data ?? const [])
            .where((t) => t.type == 'BUY')
            .toList();
        final totalWeight = items.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.weightGrams,
        );
        final totalCostMru = items.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.totalMru,
        );
        final weightedKarat = GoldCalculator.weightedAverageKarat(
          items.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
        );
        final progress = batch.targetGrams > Decimal.zero
            ? (totalWeight.toDouble() / batch.targetGrams.toDouble())
                .clamp(0.0, 1.0)
            : 0.0;
        final isClosed = batch.status == 'CLOSED';
        final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);
        final profitDisp = batch.salePriceMru != null
            ? CurrencyConverter.toDisplay(
                batch.salePriceMru! - totalCostMru,
                unit,
              )
            : null;

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 3.5,
                    height: 18,
                    decoration: BoxDecoration(
                      color: isClosed
                          ? AppColors.okColor(context)
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      batch.name,
                      style: const TextStyle(
                        fontSize: 16,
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
                      color: isClosed
                          ? AppColors.okColor(context).withValues(alpha: 0.14)
                          : AppColors.primarySoft(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isClosed ? 'مغلقة' : 'مفتوحة',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isClosed
                            ? AppColors.okColor(context)
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // شريط التقدم
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الوزن المجمع',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                  Text(
                    '${totalWeight.toStringAsFixed(2)} / ${batch.targetGrams} غ',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: AppColors.recessedBg(context),
                  color: progress >= 1.0
                      ? AppColors.okColor(context)
                      : AppColors.primary,
                ),
              ),

              const SizedBox(height: 14),

              // الإحصائيات داخل صناديق غائرة نظيفة
              Row(
                children: [
                  Expanded(
                    child: AppRecessedBox(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'العيار الموزون',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            weightedKarat == Decimal.zero
                                ? '—'
                                : weightedKarat.toStringAsFixed(3),
                            style: const TextStyle(
                              fontSize: 15,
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
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'التكلفة ($unitCode)',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _numFmt.format(costDisp.toDouble()),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              if (profitDisp != null) ...[
                const SizedBox(height: 10),
                AppRecessedBox(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'صافي الربح النهائي',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      Text(
                        '${_numFmt.format(profitDisp.toDouble())} $unitCode',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: profitDisp >= Decimal.zero
                              ? AppColors.okColor(context)
                              : AppColors.dangerColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),

              Row(
                children: [
                  if (!isClosed) ...[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onClose(totalCostMru),
                        icon: const Icon(Icons.lock_outline_rounded, size: 18),
                        label: const Text('إغلاق وبيع'),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        const pdf = PdfService();
                        final file = await pdf.generateBatchReport(
                          batch: batch,
                          items: items,
                          totalWeight: totalWeight,
                          weightedKarat: weightedKarat,
                          totalCostMru: totalCostMru,
                          unit: unit,
                        );
                        await pdf.sharePdf(
                          file,
                          subject: 'تقرير دفعة — ${batch.name}',
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('تقرير PDF'),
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
