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
  final _karat = TextEditingController();
  final _gramPrice = TextEditingController();
  String? _selectedBatchId;
  CurrencyUnit? _lastUnit;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(currencyUnitProvider);
    final base22Mru = ref.read(base22MruProvider);
    _lastUnit = unit;
    _gramPrice.text = CurrencyConverter.toDisplay(base22Mru, unit).toString();
  }

  @override
  void dispose() {
    _weight.dispose();
    _karat.dispose();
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
    required Decimal measuredKarat,
    required Decimal base22Mru,
    required Decimal totalMru,
  }) async {
    // حفظ آخر سعر غرام يدوي أدخله المستخدم
    ref.read(base22MruProvider.notifier).state = base22Mru;
    final userKey = ref.read(activeUserKeyProvider);
    await ref
        .read(secureStorageProvider)
        .saveManualBase22Mru(userKey, base22Mru.toString());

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
    _syncGramPriceWithUnit(unit);
    final db = ref.watch(appDatabaseProvider);

    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';
    final w = _parse(_weight.text);
    final k = _parse(_karat.text);
    final gramPriceDisp = _parse(_gramPrice.text);
    final hasValidPrice =
        gramPriceDisp != null && gramPriceDisp > Decimal.zero;
    final manualBase22Mru = hasValidPrice
        ? CurrencyConverter.fromDisplay(gramPriceDisp, unit)
        : null;
    final valid =
        GoldCalculator.isValidInput(weight: w, karat: k) && hasValidPrice;
    final total = valid
        ? GoldCalculator.total(
            weightGrams: w!,
            karat: k!,
            base22Price: manualBase22Mru!,
          )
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

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // بطاقة إدخال الوزن والعيار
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
                              'بيانات القطعة الذهبية',
                              style: TextStyle(
                                fontSize: 15,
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
                      const SizedBox(height: 14),
                      _NumberField(
                        controller: _gramPrice,
                        label: 'سعر الغرام يدوياً (عيار 22 - $unitCode)',
                        hint: unit == CurrencyUnit.mro ? '50000' : '5000',
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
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
                            base22Mru: manualBase22Mru!,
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
