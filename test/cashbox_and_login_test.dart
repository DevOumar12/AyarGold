import 'package:decimal/decimal.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gold_ayar/core/providers.dart';
import 'package:gold_ayar/core/theme.dart';
import 'package:gold_ayar/data/database.dart';
import 'package:gold_ayar/presentation/auth/login_screen.dart';
import 'package:gold_ayar/presentation/cashbox_screen.dart';
import 'package:gold_ayar/presentation/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('شاشة الصندوق تعمل بدون شاشة حمراء وتدعم الإيداع والمصروف والحذف بـ MRO',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const CashboxScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الصندوق والمصاريف'), findsOneWidget);
    expect(find.text('MRO'), findsOneWidget);
    expect(find.text('أوقية قديمة (MRO)'), findsOneWidget);

    // 1. فتح نافذة إيداع رأس مال وإضافة 50,000 MRO
    await tester.tap(find.text('إيداع رأس مال'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '50000');
    await tester.tap(find.text('حفظ في الصندوق'));
    await tester.pumpAndSettle();

    expect(find.text('50,000'), findsWidgets);

    // 2. فتح نافذة إضافة مصروف وإضافة 5,000 MRO
    await tester.tap(find.text('إضافة مصروف'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.tap(find.text('حفظ في الصندوق'));
    await tester.pumpAndSettle();

    // الرصيد يجب أن يصبح 45,000 MRO
    expect(find.text('45,000'), findsOneWidget);

    // 3. تجربة الفلاتر
    await tester.tap(find.text('المصاريف'));
    await tester.pumpAndSettle();
    expect(find.text('إيجار المحل'), findsOneWidget);

    // 4. حذف الحركة والتأكد من عدم ظهور خطأ أبعاد في AlertDialog
    final deleteBtn = find.byIcon(Icons.delete_outline_rounded).first;
    await tester.ensureVisible(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();

    // بعد حذف المصروف يعود الرصيد إلى 50,000
    expect(find.text('50,000'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('شاشة الدخول تعرض أزرار Gmail و iCloud أسفل الصفحة أسفل زر الدخول',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildLightTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final loginBtn = find.text('تسجيل الدخول');
    final gmailBtn = find.text('Gmail');
    final icloudBtn = find.text('iCloud');

    expect(loginBtn, findsOneWidget);
    expect(gmailBtn, findsOneWidget);
    expect(icloudBtn, findsOneWidget);

    final loginY = tester.getTopLeft(loginBtn).dy;
    final gmailY = tester.getTopLeft(gmailBtn).dy;
    final icloudY = tester.getTopLeft(icloudBtn).dy;

    expect(gmailY, greaterThan(loginY));
    expect(icloudY, greaterThan(loginY));
  });

  testWidgets('زر تصفير الحساب داخل الإعدادات يحذف جميع السجلات بعد التأكيد',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.addCustomer(id: 'c1', fullName: 'عميل تجريبي');
    await db.addCashboxEntry(
      id: 'cb1',
      type: 'CAPITAL_IN',
      amountMru: Decimal.fromInt(10000),
    );
    expect((await db.select(db.customers).get()).length, 1);
    expect((await db.select(db.cashboxEntries).get()).length, 1);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final resetRow = find.text('تصفير الحساب');
    await tester.scrollUntilVisible(
      resetRow,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(resetRow);
    await tester.pumpAndSettle();

    // تأكيد التصفير في نافذة التحذير
    await tester.tap(find.widgetWithText(FilledButton, 'تصفير الحساب'));
    await tester.pumpAndSettle();

    expect((await db.select(db.customers).get()), isEmpty);
    expect((await db.select(db.cashboxEntries).get()), isEmpty);
    expect(
      find.text('تم تصفير الحساب بنجاح وبدء سجل جديد نظيف.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
