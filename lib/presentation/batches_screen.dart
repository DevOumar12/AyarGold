import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/services/pdf_service.dart';
import '../domain/gold_calculator.dart';

/// شاشة إدارة الدفعات (السبائك) وحساب العيار المتوسط الموزون وصافي الربح (FR-UI-04 / UC-02).
class BatchesScreen extends ConsumerWidget {
  const BatchesScreen({super.key});

  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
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
                  Text(
                    'صافي الربح المتوقع: ${_numFmt.format(profitDisp.toDouble())} $unitCode',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: profitDisp >= Decimal.zero
                          ? AppColors.ok
                          : AppColors.danger,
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
                onPressed: (saleMru != null && saleMru > Decimal.zero)
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('تأكيد الإغلاق'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      final parsedSale = Decimal.tryParse(saleCtrl.text.trim());
      if (parsedSale != null && parsedSale > Decimal.zero) {
        final saleMru = CurrencyConverter.fromDisplay(parsedSale, unit);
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

    return Scaffold(
      appBar: AppBar(title: const Text('الدفعات والسبائك')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateBatchDialog(context, ref),
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.ink,
        icon: const Icon(Icons.add),
        label: const Text('دفعة جديدة'),
      ),
      body: StreamBuilder<List<GoldBatche>>(
        stream: db.watchBatches(),
        builder: (context, snapshot) {
          final batches = snapshot.data ?? const [];
          if (snapshot.connectionState == ConnectionState.waiting &&
              batches.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (batches.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.layers_outlined,
                        size: 56, color: AppColors.gold),
                    const SizedBox(height: 12),
                    const Text(
                      'لا توجد دفعات (سبائك) بعد',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'أنشئ دفعة جديدة لتجميع المشتريات وحساب العيار المتوسط الموزون.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _showCreateBatchDialog(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('إنشاء أول دفعة'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
            itemCount: batches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, idx) {
              final batch = batches[idx];
              return _BatchCard(
                batch: batch,
                unit: unit,
                onClosePressed: (totalCostMru) => _showCloseBatchDialog(
                  context: context,
                  ref: ref,
                  batch: batch,
                  totalCostMru: totalCostMru,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _BatchCard extends ConsumerWidget {
  const _BatchCard({
    required this.batch,
    required this.unit,
    required this.onClosePressed,
  });

  final GoldBatche batch;
  final CurrencyUnit unit;
  final void Function(Decimal totalCostMru) onClosePressed;

  static final _numFmt = NumberFormat('#,##0.00', 'en_US');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';

    return StreamBuilder<List<GoldTransaction>>(
      stream: db.watchBatchTransactions(batch.id),
      builder: (context, snap) {
        final txs = snap.data ?? const [];
        final buyTxs = txs.where((t) => t.type == 'BUY').toList();

        final totalWeight = buyTxs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.weightGrams,
        );
        final weightedKarat = GoldCalculator.weightedAverageKarat(
          buyTxs.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
        );
        final totalCostMru = buyTxs.fold<Decimal>(
          Decimal.zero,
          (sum, t) => sum + t.totalMru,
        );

        final progress = batch.targetGrams > Decimal.zero
            ? (totalWeight.toDouble() / batch.targetGrams.toDouble())
                .clamp(0.0, 1.0)
            : 0.0;
        final isReady =
            batch.status == 'OPEN' && totalWeight >= batch.targetGrams;
        final isClosed = batch.status == 'CLOSED';

        final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);
        final profitMru = batch.salePriceMru != null
            ? batch.salePriceMru! - totalCostMru
            : null;
        final profitDisp = profitMru != null
            ? CurrencyConverter.toDisplay(profitMru, unit)
            : null;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        batch.name,
                        style: const TextStyle(
                          fontSize: 18,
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
                        color: (isClosed
                                ? AppColors.muted
                                : isReady
                                    ? AppColors.ok
                                    : AppColors.gold)
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isClosed
                            ? 'مغلقة'
                            : isReady
                                ? 'جاهزة للبيع'
                                : 'مفتوحة',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isClosed
                              ? AppColors.muted
                              : isReady
                                  ? AppColors.ok
                                  : AppColors.gold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    color: isReady ? AppColors.ok : AppColors.gold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الوزن: ${totalWeight.toStringAsFixed(2)} / ${batch.targetGrams} غ',
                    ),
                    Text(
                      'العيار المتوسط: ${weightedKarat.toStringAsFixed(3)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'التكلفة الإجمالية: ${_numFmt.format(costDisp.toDouble())} $unitCode (${buyTxs.length} عملية)',
                ),
                if (profitDisp != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'صافي الربح: ${_numFmt.format(profitDisp.toDouble())} $unitCode',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: profitDisp >= Decimal.zero
                          ? AppColors.ok
                          : AppColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (!isClosed)
                      Expanded(
                        child: FilledButton(
                          onPressed: () => onClosePressed(totalCostMru),
                          child: const Text('إغلاق وحساب الربح'),
                        ),
                      ),
                    if (!isClosed) const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        const pdf = PdfService();
                        final file = await pdf.generateBatchReport(
                          batch: batch,
                          items: buyTxs,
                          totalWeight: totalWeight,
                          weightedKarat: weightedKarat,
                          totalCostMru: totalCostMru,
                          unit: unit,
                        );
                        await pdf.sharePdf(
                          file,
                          subject: 'تقرير دفعة ${batch.name}',
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('PDF'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
