import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../domain/gold_calculator.dart';
import 'split_payment_screen.dart';

final _money = NumberFormat('#,##0.00', 'en_US');

String formatMoney(Decimal mru, CurrencyUnit unit) {
  final shown = CurrencyConverter.toDisplay(mru, unit);
  return _money.format(shown.toDouble());
}

/// شاشة الشراء السريع (FR-UI-02):
/// عرض السعر المرجعي لعيار 22 (API/يدوي + MRO/MRU)، حالة الدفعة المفتوحة،
/// حقول الوزن والعيار الكسري، والانتقال إلى تقسيم الدفع.
class QuickBuyScreen extends ConsumerStatefulWidget {
  const QuickBuyScreen({super.key});
  @override
  ConsumerState<QuickBuyScreen> createState() => _QuickBuyScreenState();
}

class _QuickBuyScreenState extends ConsumerState<QuickBuyScreen> {
  static const _uuid = Uuid();

  final _weight = TextEditingController();
  final _karat = TextEditingController();
  String? _selectedBatchId;

  @override
  void dispose() {
    _weight.dispose();
    _karat.dispose();
    super.dispose();
  }

  Decimal? _parse(String s) => Decimal.tryParse(s.trim().replaceAll(',', '.'));

  Future<GoldBatche> _ensureOpenBatch(List<GoldBatche> openBatches) async {
    if (openBatches.isNotEmpty) {
      return openBatches.firstWhere(
        (b) => b.id == _selectedBatchId,
        orElse: () => openBatches.first,
      );
    }
    final id = _uuid.v4();
    final name = 'سبيكة ${DateTime.now().day}/${DateTime.now().month}';
    await ref.read(appDatabaseProvider).createBatch(
          id: id,
          name: name,
          targetGrams: Decimal.fromInt(500),
        );
    setState(() => _selectedBatchId = id);
    return GoldBatche(
      id: id,
      name: name,
      targetGrams: Decimal.fromInt(500),
      status: 'OPEN',
      createdAt: DateTime.now(),
    );
  }

  Future<void> _goToPayment({
    required List<GoldBatche> openBatches,
    required Decimal currentBatchWeight,
    required Decimal weightGrams,
    required Decimal measuredKarat,
    required Decimal base22Mru,
    required Decimal totalMru,
  }) async {
    final batch = await _ensureOpenBatch(openBatches);
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SplitPaymentScreen(
          batch: batch,
          currentBatchWeight: currentBatchWeight,
          weightGrams: weightGrams,
          measuredKarat: measuredKarat,
          base22Mru: base22Mru,
          totalMru: totalMru,
        ),
      ),
    );
    if (saved == true && mounted) {
      _weight.clear();
      _karat.clear();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final pricingSource = ref.watch(pricingSourceProvider);
    final base22 = ref.watch(base22MruProvider);
    final db = ref.watch(appDatabaseProvider);

    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final w = _parse(_weight.text);
    final k = _parse(_karat.text);
    final valid = GoldCalculator.isValidInput(weight: w, karat: k);
    final total = valid
        ? GoldCalculator.total(weightGrams: w!, karat: k!, base22Price: base22)
        : null;

    return StreamBuilder<List<GoldBatche>>(
      stream: db.watchBatches(),
      builder: (context, batchSnap) {
        final openBatches = (batchSnap.data ?? const [])
            .where((b) => b.status == 'OPEN')
            .toList();
        final activeBatch = openBatches.isEmpty
            ? null
            : openBatches.firstWhere(
                (b) => b.id == _selectedBatchId,
                orElse: () => openBatches.first,
              );

        return StreamBuilder<List<GoldTransaction>>(
          stream: activeBatch == null
              ? const Stream.empty()
              : db.watchBatchTransactions(activeBatch.id),
          builder: (context, txSnap) {
            final batchTxs = (txSnap.data ?? const [])
                .where((t) => t.type == 'BUY')
                .toList();
            final currentBatchWeight = batchTxs.fold<Decimal>(
              Decimal.zero,
              (sum, t) => sum + t.weightGrams,
            );
            final batchProgress = (activeBatch != null &&
                    activeBatch.targetGrams > Decimal.zero)
                ? (currentBatchWeight.toDouble() /
                        activeBatch.targetGrams.toDouble())
                    .clamp(0.0, 1.0)
                : 0.0;

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'شراء ذهب',
                      style: Theme.of(context).appBarTheme.titleTextStyle,
                    ),
                    Chip(
                      avatar: Icon(
                        pricingSource == PricingSource.api
                            ? Icons.cloud_done_outlined
                            : Icons.edit_outlined,
                        size: 16,
                        color: AppColors.gold,
                      ),
                      label: Text(
                        '${pricingSource == PricingSource.api ? 'API' : 'يدوي'} • $unitCode',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _Card(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'سعر غرام عيار 22',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      Text(
                        '${formatMoney(base22, unit)} $unitCode',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // حالة الدفعة المفتوحة (FR-UI-02)
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            activeBatch == null
                                ? 'الدفعة المفتوحة: ستُنشأ تلقائياً (500g)'
                                : 'الدفعة: ${activeBatch.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (openBatches.length > 1)
                            DropdownButton<String>(
                              value: activeBatch!.id,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (final b in openBatches)
                                  DropdownMenuItem(
                                    value: b.id,
                                    child: Text(b.name),
                                  ),
                              ],
                              onChanged: (id) =>
                                  setState(() => _selectedBatchId = id),
                            ),
                        ],
                      ),
                      if (activeBatch != null) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: batchProgress,
                            minHeight: 7,
                            color: batchProgress >= 1.0
                                ? AppColors.ok
                                : AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${currentBatchWeight.toStringAsFixed(2)} / ${activeBatch.targetGrams} غرام',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _field('الوزن (غرام)', _weight),
                const SizedBox(height: 14),
                _field('العيار الكسري (مثال: 22.08)', _karat),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    border: Border.all(color: AppColors.gold),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'المجموع ($unitCode)',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Text(
                        total == null ? '—' : formatMoney(total, unit),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: AppColors.gold,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: valid
                      ? () => _goToPayment(
                            openBatches: openBatches,
                            currentBatchWeight: currentBatchWeight,
                            weightGrams: w!,
                            measuredKarat: k!,
                            base22Mru: base22,
                            totalMru: total!,
                          )
                      : null,
                  child: const Text('التالي: تقسيم الدفع'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _field(String label, TextEditingController c) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          TextField(
            controller: c,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: '0',
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Card(child: Padding(padding: const EdgeInsets.all(16), child: child));
}
