import 'package:decimal/decimal.dart';

/// المحرك الحسابي — دقة مطلقة عبر Decimal (بدون double إطلاقًا).
class GoldCalculator {
  const GoldCalculator._();

  static final _twentyTwo = Decimal.fromInt(22);
  static final _twentyFour = Decimal.fromInt(24);

  /// FR-DM-01: المجموع = الوزن × العيار × سعر غرام عيار 22 ÷ 22
  static Decimal total({
    required Decimal weightGrams,
    required Decimal karat,
    required Decimal base22Price,
  }) {
    final raw = (weightGrams * karat * base22Price) / _twentyTwo;
    return raw.toDecimal(scaleOnInfinitePrecision: 10);
  }

  /// FR-DM-02: العيار المتوسط الموزون = Σ(الوزن × العيار) ÷ Σ الوزن
  static Decimal weightedAverageKarat(
    Iterable<({Decimal weight, Decimal karat})> items,
  ) {
    var sumWeight = Decimal.zero;
    var sumProduct = Decimal.zero;
    for (final i in items) {
      sumWeight += i.weight;
      sumProduct += i.weight * i.karat;
    }
    if (sumWeight == Decimal.zero) return Decimal.zero;
    return (sumProduct / sumWeight).toDecimal(scaleOnInfinitePrecision: 10);
  }

  /// قواعد التحقق (SRS 7.3): الوزن > 0، و 0 < العيار ≤ 24.
  static bool isValidInput({Decimal? weight, Decimal? karat}) {
    if (weight == null || karat == null) return false;
    return weight > Decimal.zero &&
        karat > Decimal.zero &&
        karat <= _twentyFour;
  }

  /// المتبقي من تقسيم الدفع؛ يجب أن يساوي صفرًا قبل الحفظ.
  static Decimal remaining(Decimal total, Iterable<Decimal> splits) {
    final paid = splits.fold(Decimal.zero, (a, b) => a + b);
    return total - paid;
  }
}
