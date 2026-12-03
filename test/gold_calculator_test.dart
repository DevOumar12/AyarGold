import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gold_ayar/core/currency.dart';
import 'package:gold_ayar/domain/gold_calculator.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  group('معادلة عيار 22', () {
    test('مثال SRS: 659.4 غ × 22.08 بسعر 50,000 أوقية قديمة', () {
      final base22Mru =
          CurrencyConverter.fromDisplay(d('50000'), CurrencyUnit.mro);
      final total = GoldCalculator.total(
        weightGrams: d('659.4'),
        karat: d('22.08'),
        base22Price: base22Mru,
      );
      final shown = CurrencyConverter.toDisplay(total, CurrencyUnit.mro);
      expect(shown.round(scale: 2).toString(), '33089890.91');
    });
  });

  group('العيار المتوسط الموزون', () {
    test('100غ عيار 22 و100غ عيار 20 = 21', () {
      final avg = GoldCalculator.weightedAverageKarat([
        (weight: d('100'), karat: d('22')),
        (weight: d('100'), karat: d('20')),
      ]);
      expect(avg, d('21'));
    });
    test('قائمة فارغة = صفر', () {
      expect(GoldCalculator.weightedAverageKarat([]), Decimal.zero);
    });
  });

  group('التحويل بين العملتين', () {
    test('MRU × 10 = MRO ثم العكس', () {
      expect(CurrencyConverter.toDisplay(d('5000'), CurrencyUnit.mro), d('50000'));
      expect(CurrencyConverter.fromDisplay(d('50000'), CurrencyUnit.mro), d('5000'));
      expect(CurrencyConverter.toDisplay(d('5000'), CurrencyUnit.mru), d('5000'));
    });
  });

  group('التحقق', () {
    test('العيار بين 0 و24 والوزن موجب', () {
      expect(GoldCalculator.isValidInput(weight: d('1'), karat: d('24')), isTrue);
      expect(GoldCalculator.isValidInput(weight: d('1'), karat: d('24.1')), isFalse);
      expect(GoldCalculator.isValidInput(weight: d('0'), karat: d('22')), isFalse);
      expect(GoldCalculator.isValidInput(weight: null, karat: d('22')), isFalse);
    });
    test('المتبقي من تقسيم الدفع', () {
      expect(
        GoldCalculator.remaining(d('100'), [d('60'), d('40')]),
        Decimal.zero,
      );
    });
  });
}
