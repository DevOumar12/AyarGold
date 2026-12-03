# عيار الذهب (Gold Ayar)

تطبيق Flutter لإدارة تجارة الذهب في موريتانيا (iOS و Android) — يعمل بدون إنترنت.

## التشغيل
```bash
flutter create . --platforms=android,ios   # مرة واحدة لتوليد مجلدي android و ios
flutter pub get
dart run build_runner build                # لتوليد lib/data/database.g.dart
flutter test
flutter run
```

## البنية
- `lib/core` — الثيم، تحويل العملة، الـ providers
- `lib/domain` — المحرك الحسابي (`Decimal` فقط، بدون `double`)
- `lib/data` — قاعدة Drift (SQLite) مع معاملات ACID
- `lib/presentation` — الشاشات

## الاتفاقات
- كل المبالغ تُخزَّن بالأوقية الجديدة (MRU) وتُحوَّل عند العرض (MRO = MRU × 10).
- سعر غرام عيار 22 الحالي قيمة مؤقتة (5000 MRU) حتى ربط GoldAPI عبر Edge Function.

## خطة Sprint (من SRS)
1. المصادقة (OTP عبر Brevo) والإعدادات
2. المحرك الحسابي وشاشة الشراء وتقسيم الدفع  ← **بدأنا هنا**
3. الدفعات ودفتر الديون وتصدير PDF
4. المزامنة السحابية والاختبارات والنشر
