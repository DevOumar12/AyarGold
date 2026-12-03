import 'package:decimal/decimal.dart';

/// الأوقية القديمة (MRO) أو الجديدة (MRU).
enum CurrencyUnit { mro, mru }

/// قاعدة SRS (FR-DM-03): الضرب في 10 للأوقية القديمة، والقسمة على 10 للجديدة.
/// كل المبالغ تُخزَّن داخليًا بالأوقية الجديدة (MRU) وتُحوَّل عند العرض فقط.
class CurrencyConverter {
  const CurrencyConverter._();

  static final _ten = Decimal.fromInt(10);

  /// من التخزين الداخلي (MRU) إلى وحدة العرض.
  static Decimal toDisplay(Decimal mru, CurrencyUnit unit) =>
      unit == CurrencyUnit.mro ? mru * _ten : mru;

  /// من وحدة الإدخال إلى التخزين الداخلي (MRU).
  static Decimal fromDisplay(Decimal value, CurrencyUnit unit) =>
      unit == CurrencyUnit.mro
          ? (value / _ten).toDecimal(scaleOnInfinitePrecision: 10)
          : value;
}
