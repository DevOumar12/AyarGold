import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../domain/gold_calculator.dart';
import 'split_payment_screen.dart';
import 'widgets/app_surface.dart';

final _money = NumberFormat('#,##0.00', 'en_US');

String formatMoney(Decimal mru, CurrencyUnit unit) {
  final shown = CurrencyConverter.toDisplay(mru, unit);
  return _money.format(shown.toDouble());
}

/// شاشة الشراء السريع للذهب (تُفتح من زر + المركزي أو من الوصول السريع).
class QuickBuyScreen extends ConsumerStatefulWidget {
  const QuickBuyScreen({super.key, this.asModalPage = false});

  final bool asModalPage;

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
      if (widget.asModalPage) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final pricingSource = ref.watch(pricingSourceProvider);
    final base22 = ref.watch(base22MruProvider);
    final db = ref.watch(appDatabaseProvider);

    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';
    final w = _parse(_weight.text);
    final k = _parse(_karat.text);
    final valid = GoldCalculator.isValidInput(weight: w, karat: k);
    final total = valid
        ? GoldCalculator.total(weightGrams: w!, karat: k!, base22Price: base22)
        : null;

    final body = StreamBuilder<List<GoldBatche>>(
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // 1. بطاقة السعر المرجعي والدفعة النشطة
                AppCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: Icons.scale_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'السعر المرجعي (عيار 22)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted(context),
                                  ),
                                ),
                                Text(
                                  '${formatMoney(base22, unit)} $unitCode / غ',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.recessedBg(context),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${pricingSource == PricingSource.api ? 'API' : 'يدوي'} • $unitCode',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (activeBatch != null) ...[
                        const SizedBox(height: 14),
                        AppRecessedBox(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'الدفعة: ${activeBatch.name}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${currentBatchWeight.toStringAsFixed(1)} / ${activeBatch.targetGrams} غ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: batchProgress,
                                  minHeight: 6,
                                  backgroundColor:
                                      AppColors.cardBorder(context),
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

                const SizedBox(height: 16),

                // 2. بطاقة إدخال الوزن والعيار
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
                            'بيانات القطعة الذهبية',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _NumberField(
                        controller: _weight,
                        label: 'الوزن (غرام)',
                        hint: '659.4',
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      _NumberField(
                        controller: _karat,
                        label: 'العيار المقاس (0 - 24)',
                        hint: '22.08',
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 16),

                      // صندوق الإجمالي الغائر (مطابق لملخص الحساب)
                      AppRecessedBox(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 16,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'الإجمالي المستحق',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              total == null ? '—' : formatMoney(total, unit),
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: total == null
                                    ? AppColors.textMuted(context)
                                    : AppColors.okColor(context),
                              ),
                            ),
                            const SizedBox(height: 2),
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
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                FilledButton.icon(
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
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('المتابعة إلى تقسيم الدفع'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!widget.asModalPage) return body;

    return Scaffold(
      appBar: AppBar(
        title: const Text('شراء ذهب'),
      ),
      body: SafeArea(child: body),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
      ),
    );
  }
}
