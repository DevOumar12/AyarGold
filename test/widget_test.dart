import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gold_ayar/app.dart';
import 'package:gold_ayar/core/providers.dart';
import 'package:gold_ayar/data/database.dart';

void main() {
  testWidgets('تشغيل شاشة عيار الذهب الرئيسية بدون أخطاء', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          localAuthenticatedProvider.overrideWith((ref) => true),
        ],
        child: const GoldAyarApp(showSplash: false),
      ),
    );
    await tester.pump();
    expect(find.text('ملخص اليوم'), findsOneWidget);
    expect(find.text('وصول سريع'), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);

    // تفريغ مؤقت إغلاق StreamQueryStore في Drift قبل انتهاء الاختبار
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
