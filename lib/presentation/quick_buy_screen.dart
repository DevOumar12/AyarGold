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
import 'split_payment_screen.dart';
import 'widgets/app_surface.dart';

final _money = NumberFormat('#,##0.00', 'en_US');

String formatMoney(Decimal mru, CurrencyUnit unit) {
  final shown = CurrencyConverter.toDisplay(mru, unit);
  return _money.format(shown.toDouble());
}

/// شاشة الشراء السريع للذهب: إدخال عدد الغرامات وسعر الغرام وحساب النتيجة تلقائياً في الأسفل.
class QuickBuyScreen extends ConsumerStatefulWidget {
  const QuickBuyScreen({
    super.key,
    this.asModalPage = false,
    this.fixedBatch,
  });

  final bool asModalPage;
  final GoldBatche? fixedBatch;

  @override
  ConsumerState<QuickBuyScreen> createState() => _QuickBuyScreenState();
}

class _QuickBuyScreenState extends ConsumerState<QuickBuyScreen> {
  static const _uuid = Uuid();

  final _weight = TextEditingController();
  final _gramPrice = TextEditingController();
  String? _selectedBatchId;
  CurrencyUnit? _lastUnit;

  @override
  void initState() {
    super.initState();
    _lastUnit = ref.read(currencyUnitProvider);
  }

  @override
  void dispose() {
    _weight.dispose();
    _gramPrice.dispose();
    super.dispose();
  }

  void _syncGramPriceWithUnit(CurrencyUnit nextUnit) {
    final prevUnit = _lastUnit;
    if (prevUnit == null || prevUnit == nextUnit) {
      _lastUnit = nextUnit;
      return;
    }
    final parsed = _parse(_gramPrice.text);
    if (parsed != null && parsed > Decimal.zero) {
      final mru = CurrencyConverter.fromDisplay(parsed, prevUnit);
      _gramPrice.text = CurrencyConverter.toDisplay(mru, nextUnit).toString();
    }
    _lastUnit = nextUnit;
  }

  Decimal? _parse(String s) => Decimal.tryParse(s.trim().replaceAll(',', '.'));

  Future<GoldBatche> _ensureOpenBatch(List<GoldBatche> openBatches) async {
    if (widget.fixedBatch != null) {
      return widget.fixedBatch!;
    }
    if (openBatches.isNotEmpty) {
      return openBatches.firstWhere(
        (b) => b.id == _selectedBatchId,
        orElse: () => openBatches.first,
      );
    }
    final id = _uuid.v4();
    const name = 'السبيكة 0001';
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
    required Decimal gramPriceMru,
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
          measuredKarat: Decimal.fromInt(22),
          base22Mru: gramPriceMru,
          totalMru: totalMru,
        ),
      ),
    );
    if (saved == true && mounted) {
      _weight.clear();
      _gramPrice.clear();
      setState(() {});
      if (widget.asModalPage) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    _syncGramPriceWithUnit(unit);
    final db = ref.watch(appDatabaseProvider);

    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';
    final w = _parse(_weight.text);
    final gramPriceDisp = _parse(_gramPrice.text);
    final validWeight = w != null && w > Decimal.zero;
    final validGramPrice = gramPriceDisp != null && gramPriceDisp > Decimal.zero;
    final valid = validWeight && validGramPrice;
    final gramPriceMru = validGramPrice
        ? CurrencyConverter.fromDisplay(gramPriceDisp, unit)
        : null;
    final totalMru = valid ? w * gramPriceMru! : null;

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

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // بطاقة إدخال عدد الغرامات وسعر الغرام وعرض النتيجة في الأسفل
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
                              'بيانات الشراء',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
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
                        ],
                      ),
                      const SizedBox(height: 16),
                      _NumberField(
                        controller: _weight,
                        label: 'عدد الغرامات (غ)',
                        hint: '12.5',
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      _NumberField(
                        controller: _gramPrice,
                        label: 'سعر الغرام ($unitCode)',
                        hint: unit == CurrencyUnit.mro ? '45000' : '4500',
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 16),
                      AppRecessedBox(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                          vertical: 18,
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
                              totalMru != null
                                  ? formatMoney(totalMru, unit)
                                  : '—',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: totalMru != null
                                    ? AppColors.primary
                                    : AppColors.textMuted(context),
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
                            weightGrams: w,
                            gramPriceMru: gramPriceMru!,
                            totalMru: totalMru!,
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
