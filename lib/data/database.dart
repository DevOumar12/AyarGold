import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// تخزين المبالغ كنص عشري لتجنب أخطاء الفاصلة العائمة.
class DecimalConverter extends TypeConverter<Decimal, String> {
  const DecimalConverter();
  @override
  Decimal fromSql(String fromDb) => Decimal.parse(fromDb);
  @override
  String toSql(Decimal value) => value.toString();
}

class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get balanceMru =>
      text().map(const DecimalConverter()).withDefault(const Constant('0'))();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

class GoldBatches extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get targetGrams => text().map(const DecimalConverter())();
  TextColumn get salePriceMru =>
      text().map(const DecimalConverter()).nullable()();
  TextColumn get status => text().withDefault(const Constant('OPEN'))();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GoldTransaction')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get batchId => text().references(GoldBatches, #id)();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  TextColumn get type => text()(); // BUY | SELL
  TextColumn get weightGrams => text().map(const DecimalConverter())();
  TextColumn get measuredKarat => text().map(const DecimalConverter())();
  TextColumn get base22Mru => text().map(const DecimalConverter())();
  TextColumn get totalMru => text().map(const DecimalConverter())();
  TextColumn get syncStatus => text().withDefault(const Constant('PENDING'))();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

class PaymentSplits extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId => text().references(Transactions, #id)();
  TextColumn get method => text()(); // CASH|BANKILY|MASRVI|SEDAD|CLICK|DEBT
  TextColumn get amountMru => text().map(const DecimalConverter())();
  TextColumn get receiptPath => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Customers, GoldBatches, Transactions, PaymentSplits])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {this.userScope = 'default'});

  /// معرّف الحساب المالك لقاعدة البيانات الحالية لمنع أي تداخل بين الحسابات.
  final String userScope;

  @override
  int get schemaVersion => 1;

  /// حفظ عملية شراء + تقسيم الدفع + تحديث رصيد العميل في معاملة ACID واحدة.
  Future<void> savePurchase({
    required TransactionsCompanion tx,
    required List<PaymentSplitsCompanion> splits,
    String? customerId,
    Decimal? debtMru,
  }) {
    final effectiveDebt = debtMru ?? Decimal.zero;
    return transaction(() async {
      await into(transactions).insert(tx);
      for (final s in splits) {
        await into(paymentSplits).insert(s);
      }
      if (customerId != null && effectiveDebt > Decimal.zero) {
        final c = await (select(customers)..where((t) => t.id.equals(customerId)))
            .getSingle();
        // البائع للمحل يصبح له مبلغ لدى المحل (رصيد سالب = له لدى المحل)
        await (update(customers)..where((t) => t.id.equals(customerId))).write(
          CustomersCompanion(
            balanceMru: Value(c.balanceMru - effectiveDebt),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    });
  }

  /// متابعة جميع الدفعات (السبائك) مرتبة من الأحدث للأقدم.
  Stream<List<GoldBatche>> watchBatches() => (select(goldBatches)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  /// متابعة معاملات دفعة محددة لحساب الوزن الإجمالي والعيار المتوسط الموزون.
  Stream<List<GoldTransaction>> watchBatchTransactions(String batchId) =>
      (select(transactions)
            ..where((t) => t.batchId.equals(batchId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  /// إنشاء دفعة (سبيكة) جديدة.
  Future<void> createBatch({
    required String id,
    required String name,
    required Decimal targetGrams,
  }) {
    return into(goldBatches).insert(
      GoldBatchesCompanion.insert(
        id: id,
        name: name,
        targetGrams: targetGrams,
        createdAt: DateTime.now(),
      ),
    );
  }

  /// إغلاق دفعة وتثبيت سعر البيع لحساب صافي الربح (FR-UI-04 / UC-02).
  Future<void> closeBatch({
    required String batchId,
    required Decimal salePriceMru,
  }) {
    return (update(goldBatches)..where((t) => t.id.equals(batchId))).write(
      GoldBatchesCompanion(
        salePriceMru: Value(salePriceMru),
        status: const Value('CLOSED'),
      ),
    );
  }

  /// متابعة قائمة العملاء والموردين مرتبة بالأحدث تحديثاً.
  Stream<List<Customer>> watchCustomers() => (select(customers)
        ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
      .watch();

  /// إضافة عميل أو مورد جديد.
  Future<void> addCustomer({
    required String id,
    required String fullName,
    String? phone,
    Decimal? initialBalanceMru,
  }) {
    return into(customers).insert(
      CustomersCompanion.insert(
        id: id,
        fullName: fullName,
        phone: Value(phone),
        balanceMru: Value(initialBalanceMru ?? Decimal.zero),
        updatedAt: DateTime.now(),
      ),
    );
  }

  /// تعديل رصيد عميل (سداد دين أو إضافة مبلغ — موجب = عليه، سالب = له).
  Future<void> adjustCustomerBalance({
    required String customerId,
    required Decimal deltaMru,
  }) {
    return transaction(() async {
      final c = await (select(customers)..where((t) => t.id.equals(customerId)))
          .getSingle();
      await (update(customers)..where((t) => t.id.equals(customerId))).write(
        CustomersCompanion(
          balanceMru: Value(c.balanceMru + deltaMru),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// سجل حركات عميل محدد لإصدار كشف الحساب PDF.
  Future<List<GoldTransaction>> getCustomerTransactions(String customerId) =>
      (select(transactions)
            ..where((t) => t.customerId.equals(customerId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

  /// متابعة سجل حركات عميل محدد لحظياً.
  Stream<List<GoldTransaction>> watchCustomerTransactions(String customerId) =>
      (select(transactions)
            ..where((t) => t.customerId.equals(customerId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  /// متابعة أحدث المعاملات في المحل لعرضها في الرئيسية وملخص اليوم.
  Stream<List<GoldTransaction>> watchRecentTransactions({int limit = 50}) =>
      (select(transactions)
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(limit))
          .watch();

  /// متابعة جميع المعاملات مرتبة من الأقدم للأحدث لإعطاء كل عملية رقماً تسلسلياً ثابتاً.
  Stream<List<GoldTransaction>> watchAllTransactions() => (select(transactions)
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .watch();

  /// متابعة جميع تقسيمات الدفع (لربط التكلفة والوسيلة بالمبيعات).
  Stream<List<PaymentSplit>> watchAllPaymentSplits() =>
      select(paymentSplits).watch();

  /// متابعة وسائل الدفع ودفعات السداد المرتبطة بمعاملة محددة.
  Stream<List<PaymentSplit>> watchTransactionSplits(String transactionId) =>
      (select(paymentSplits)
            ..where((t) => t.transactionId.equals(transactionId)))
          .watch();

  /// تسجيل دفعة سداد لدين مرتبط بمعاملة محددة وتحديث رصيد العميل في معاملة ACID واحدة.
  Future<void> recordDebtRepayment({
    required String splitId,
    required String transactionId,
    required String customerId,
    required String paymentMethod,
    required Decimal amountMru,
  }) {
    final nowIso = DateTime.now().toIso8601String();
    return transaction(() async {
      await into(paymentSplits).insert(
        PaymentSplitsCompanion.insert(
          id: splitId,
          transactionId: transactionId,
          method: 'REPAY_$paymentMethod',
          amountMru: amountMru,
          receiptPath: Value(nowIso),
        ),
      );
      final txRow = await (select(transactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingle();
      final c = await (select(customers)..where((t) => t.id.equals(customerId)))
          .getSingle();
      // في عملية البيع (عليه للمحل): السداد ينقص رصيده الموجب (-).
      // في عملية الشراء (له لدى المحل): سداد المحل له يرفع رصيده السالب نحو الصفر (+).
      final nextBalance = txRow.type == 'SELL'
          ? c.balanceMru - amountMru
          : c.balanceMru + amountMru;
      await (update(customers)..where((t) => t.id.equals(customerId))).write(
        CustomersCompanion(
          balanceMru: Value(nextBalance),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// بيع عملية واحدة أو عدة عمليات محددة معاً وتسجيل عملية البيع وطريقة الدفع وبيانات المشتري.
  Future<void> sellOperations({
    required List<String> buyTransactionIds,
    required String sellTransactionId,
    required String batchId,
    required Decimal totalWeightGrams,
    required Decimal weightedKarat,
    required Decimal base22Mru,
    required Decimal salePriceMru,
    Decimal? totalCostMru,
    required String paymentMethod,
    required String splitId,
    String? buyerCustomerId,
  }) {
    return transaction(() async {
      // تمييز عمليات الشراء المحددة كمباعة
      for (final id in buyTransactionIds) {
        await (update(transactions)..where((t) => t.id.equals(id))).write(
          const TransactionsCompanion(type: Value('SOLD')),
        );
      }

      // تسجيل عملية البيع المجمعة
      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: sellTransactionId,
          batchId: batchId,
          customerId: Value(buyerCustomerId),
          type: 'SELL',
          weightGrams: totalWeightGrams,
          measuredKarat: weightedKarat,
          base22Mru: base22Mru,
          totalMru: salePriceMru,
          syncStatus: const Value('PENDING'),
          createdAt: DateTime.now(),
        ),
      );

      // تسجيل وسيلة الدفع الخاصة بالبيع (مع حفظ التكلفة الفعلية لحساب نسبة الربح بدقة)
      await into(paymentSplits).insert(
        PaymentSplitsCompanion.insert(
          id: splitId,
          transactionId: sellTransactionId,
          method: paymentMethod,
          amountMru: salePriceMru,
          receiptPath: Value(
            totalCostMru != null ? 'COST:${totalCostMru.toString()}' : null,
          ),
        ),
      );

      // إذا كان البيع آجلاً (دين)، يضاف المبلغ إلى رصيد المشتري
      if (buyerCustomerId != null && paymentMethod == 'DEBT') {
        final c = await (select(customers)
              ..where((t) => t.id.equals(buyerCustomerId)))
            .getSingle();
        await (update(customers)..where((t) => t.id.equals(buyerCustomerId)))
            .write(
          CustomersCompanion(
            balanceMru: Value(c.balanceMru + salePriceMru),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    });
  }

  /// تحديث بيانات عميل (الاسم والهاتف).
  Future<void> updateCustomer({
    required String id,
    required String fullName,
    String? phone,
  }) {
    return (update(customers)..where((t) => t.id.equals(id))).write(
      CustomersCompanion(
        fullName: Value(fullName),
        phone: Value(phone),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// حذف عميل (فقط إذا لم يكن مرتبطاً بمعاملات أو بعد فك الارتباط).
  Future<void> deleteCustomer(String id) {
    return transaction(() async {
      await (update(transactions)..where((t) => t.customerId.equals(id))).write(
        const TransactionsCompanion(customerId: Value(null)),
      );
      await (delete(customers)..where((t) => t.id.equals(id))).go();
    });
  }
}

String sanitizeDbScope(String scope) {
  final clean = scope.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
  return clean.isEmpty ? 'default' : clean;
}

QueryExecutor openConnection({String userScope = 'default'}) {
  final safeScope = sanitizeDbScope(userScope);
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'gold_ayar_$safeScope.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
