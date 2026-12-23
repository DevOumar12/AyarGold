import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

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

class Investors extends Table {
  TextColumn get id => text()();
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  /// موجب = له لدى المحل (أرسل لك مبلغاً) | سالب = عليه للمحل (أخذ أكثر مما أرسل)
  TextColumn get balanceMru =>
      text().map(const DecimalConverter()).withDefault(const Constant('0'))();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

class InvestorEntries extends Table {
  TextColumn get id => text()();
  TextColumn get investorId => text().references(Investors, #id)();
  /// RECEIVED (أرسل لك) | PAID_CASH (أرسلت له دفعة) | PAID_GOLD (أخذ ذهباً من المخزون)
  TextColumn get type => text()();
  TextColumn get amountMru => text().map(const DecimalConverter())();
  TextColumn get paymentMethod => text()(); // CASH|BANKILY|MASRVI|SEDAD|CLICK|GOLD
  TextColumn get goldWeightGrams =>
      text().map(const DecimalConverter()).nullable()();
  TextColumn get goldKarat => text().map(const DecimalConverter()).nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

class CustomerSettlements extends Table {
  TextColumn get id => text()();
  TextColumn get customerId => text().references(Customers, #id)();
  /// PAY_TO_CUSTOMER (+balance) | ADD_SHOP_DEBT (-balance) | RECEIVE_FROM_CUSTOMER (-balance) | ADD_CLIENT_DEBT (+balance)
  TextColumn get kind => text()();
  TextColumn get amountMru => text().map(const DecimalConverter())();
  TextColumn get paymentMethod => text()(); // CASH|BANKILY|MASRVI|SEDAD|CLICK
  TextColumn get receiptPath => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

class CashboxEntries extends Table {
  TextColumn get id => text()();
  /// CAPITAL_IN (+رأس مال) | CAPITAL_OUT (-سحب) | GOLD_BUY (-شراء ذهب) | GOLD_SELL (+بيع سبيكة) | EXPENSE (-مصروف) | DEBT_REPAY_OUT (-سداد دين) | DEBT_REPAY_IN (+تحصيل دين)
  TextColumn get type => text()();
  TextColumn get amountMru => text().map(const DecimalConverter())();
  TextColumn get paymentMethod => text().withDefault(const Constant('CASH'))();
  TextColumn get category => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get referenceTxId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [
  Customers,
  GoldBatches,
  Transactions,
  PaymentSplits,
  Investors,
  InvestorEntries,
  CustomerSettlements,
  CashboxEntries,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {this.userScope = 'default'});

  static const _uuid = Uuid();

  /// معرّف الحساب المالك لقاعدة البيانات الحالية لمنع أي تداخل بين الحسابات.
  final String userScope;

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(investors);
            await m.createTable(investorEntries);
          }
          if (from < 3) {
            await m.createTable(customerSettlements);
          }
          if (from < 4) {
            await m.createTable(cashboxEntries);
          }
        },
      );

  /// حفظ عملية شراء + تقسيم الدفع + تحديث رصيد العميل + الخصم التلقائي من الصندوق في معاملة ACID واحدة.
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
      // خصم المبلغ المدفوع فعلياً من الصندوق تلقائياً
      final totalMru = tx.totalMru.value;
      final paidNowMru = totalMru - effectiveDebt;
      if (paidNowMru > Decimal.zero) {
        final primaryMethod = splits
                .where((s) => s.method.value != 'DEBT')
                .map((s) => s.method.value)
                .firstOrNull ??
            'CASH';
        await into(cashboxEntries).insert(
          CashboxEntriesCompanion.insert(
            id: _uuid.v4(),
            type: 'GOLD_BUY',
            amountMru: paidNowMru,
            paymentMethod: Value(primaryMethod),
            category: const Value('شراء ذهب'),
            note: Value('شراء ${tx.weightGrams.value} غ'),
            referenceTxId: Value(tx.id.value),
            createdAt: tx.createdAt.value,
          ),
        );
      }
    });
  }

  /// حذف عملية شراء بالكامل مع عكس أثرها على الصندوق ورصيد العميل وتقسيمات الدفع في معاملة ACID واحدة.
  Future<void> deletePurchaseTransaction(String transactionId) {
    return transaction(() async {
      final tx = await (select(transactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (tx == null) return;

      final txSplits = await (select(paymentSplits)
            ..where((s) => s.transactionId.equals(transactionId)))
          .get();

      final debtMru = txSplits
          .where((s) => s.method == 'DEBT')
          .fold<Decimal>(Decimal.zero, (sum, s) => sum + s.amountMru);
      final repaidMru = txSplits
          .where((s) => s.method.startsWith('REPAY_'))
          .fold<Decimal>(Decimal.zero, (sum, s) => sum + s.amountMru);
      final remainingDebtImpact = debtMru - repaidMru;

      // عكس أثر الدين المتبقي على رصيد العميل (في الشراء كان الرصيد ينقص بمقدار الدين ويزداد بالسداد)
      if (tx.customerId != null && remainingDebtImpact != Decimal.zero) {
        final c = await (select(customers)
              ..where((t) => t.id.equals(tx.customerId!)))
            .getSingleOrNull();
        if (c != null) {
          await (update(customers)..where((t) => t.id.equals(c.id))).write(
            CustomersCompanion(
              balanceMru: Value(c.balanceMru + remainingDebtImpact),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }
      }

      // حذف حركات الصندوق المرتبطة بالعملية (شراء الذهب أو دفعات سداد دينها) لاسترجاع الرصيد تلقائياً
      await (delete(cashboxEntries)
            ..where((e) => e.referenceTxId.equals(transactionId)))
          .go();

      // حذف تقسيمات الدفع ثم حذف العملية نفسها
      await (delete(paymentSplits)
            ..where((s) => s.transactionId.equals(transactionId)))
          .go();
      await (delete(transactions)..where((t) => t.id.equals(transactionId)))
          .go();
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
      // تعليم المعاملة كمعلقة للمزامنة حتى تُرفع دفعة السداد الجديدة للسحابة
      await (update(transactions)..where((t) => t.id.equals(transactionId)))
          .write(const TransactionsCompanion(syncStatus: Value('PENDING')));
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
      // تسجيل أثر سداد الدين على الصندوق
      if (amountMru > Decimal.zero) {
        final isSellRepay = txRow.type == 'SELL';
        await into(cashboxEntries).insert(
          CashboxEntriesCompanion.insert(
            id: _uuid.v4(),
            type: isSellRepay ? 'DEBT_REPAY_IN' : 'DEBT_REPAY_OUT',
            amountMru: amountMru,
            paymentMethod: Value(paymentMethod),
            category: Value(isSellRepay ? 'تحصيل دين بيع' : 'سداد دين شراء'),
            referenceTxId: Value(transactionId),
            createdAt: DateTime.now(),
          ),
        );
      }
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
      // تمييز عمليات الشراء المحددة كمباعة وتعليمها للمزامنة
      for (final id in buyTransactionIds) {
        await (update(transactions)..where((t) => t.id.equals(id))).write(
          const TransactionsCompanion(
            type: Value('SOLD'),
            syncStatus: Value('PENDING'),
          ),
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
      // وإلا يُضاف مبلغ البيع تلقائياً إلى الصندوق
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
      } else if (paymentMethod != 'DEBT' && salePriceMru > Decimal.zero) {
        await into(cashboxEntries).insert(
          CashboxEntriesCompanion.insert(
            id: _uuid.v4(),
            type: 'GOLD_SELL',
            amountMru: salePriceMru,
            paymentMethod: Value(paymentMethod),
            category: const Value('بيع سبيكة'),
            note: Value('بيع سبيكة (${totalWeightGrams.toStringAsFixed(2)} غ)'),
            referenceTxId: Value(sellTransactionId),
            createdAt: DateTime.now(),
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
        const TransactionsCompanion(
          customerId: Value(null),
          syncStatus: Value('PENDING'),
        ),
      );
      await (delete(customerSettlements)
            ..where((t) => t.customerId.equals(id)))
          .go();
      await (delete(customers)..where((t) => t.id.equals(id))).go();
    });
  }

  /// متابعة سجل التسويات والدفعات لعميل محدد من الأحدث للأقدم.
  Stream<List<CustomerSettlement>> watchCustomerSettlements(
    String customerId,
  ) =>
      (select(customerSettlements)
            ..where((t) => t.customerId.equals(customerId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  /// تسجيل تسوية دقيقة لعميل مع وسيلة الدفع وصورة الإيصال والملاحظة وتحديث الرصيد في معاملة ACID واحدة.
  /// - PAY_TO_CUSTOMER / ADD_CLIENT_DEBT: +amountMru (ينقص الدين على المحل أو يزيد الدين على العميل)
  /// - ADD_SHOP_DEBT / RECEIVE_FROM_CUSTOMER: -amountMru (يزيد الدين على المحل أو ينقص الدين على العميل)
  Future<void> recordCustomerSettlement({
    required String settlementId,
    required String customerId,
    required String kind,
    required Decimal amountMru,
    required String paymentMethod,
    String? receiptPath,
    String? note,
  }) {
    final now = DateTime.now();
    final isPositiveDelta =
        kind == 'PAY_TO_CUSTOMER' || kind == 'ADD_CLIENT_DEBT';
    final delta = isPositiveDelta ? amountMru : -amountMru;

    return transaction(() async {
      await into(customerSettlements).insert(
        CustomerSettlementsCompanion.insert(
          id: settlementId,
          customerId: customerId,
          kind: kind,
          amountMru: amountMru,
          paymentMethod: paymentMethod,
          receiptPath: Value(receiptPath),
          note: Value(note),
          createdAt: now,
        ),
      );
      final c = await (select(customers)..where((t) => t.id.equals(customerId)))
          .getSingle();
      await (update(customers)..where((t) => t.id.equals(customerId))).write(
        CustomersCompanion(
          balanceMru: Value(c.balanceMru + delta),
          updatedAt: Value(now),
        ),
      );
    });
  }

  // ==================== إدارة المستثمرين ====================

  /// متابعة قائمة المستثمرين مرتبة بالأحدث تحديثاً.
  Stream<List<Investor>> watchInvestors() => (select(investors)
        ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
      .watch();

  /// متابعة مستثمر محدد لحظياً.
  Stream<Investor?> watchInvestor(String id) =>
      (select(investors)..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// متابعة حركات مستثمر محدد من الأحدث للأقدم.
  Stream<List<InvestorEntry>> watchInvestorEntries(String investorId) =>
      (select(investorEntries)
            ..where((t) => t.investorId.equals(investorId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  /// إضافة مستثمر جديد (مع إمكانية تسجيل مبلغ مبدئي أرسله المستثمر).
  Future<void> addInvestor({
    required String id,
    required String fullName,
    String? phone,
    Decimal? initialAmountMru,
    String? initialEntryId,
    String initialMethod = 'CASH',
  }) {
    final initAmt = initialAmountMru ?? Decimal.zero;
    final now = DateTime.now();
    return transaction(() async {
      await into(investors).insert(
        InvestorsCompanion.insert(
          id: id,
          fullName: fullName,
          phone: Value(phone),
          balanceMru: Value(initAmt),
          updatedAt: now,
        ),
      );
      if (initAmt > Decimal.zero && initialEntryId != null) {
        await into(investorEntries).insert(
          InvestorEntriesCompanion.insert(
            id: initialEntryId,
            investorId: id,
            type: 'RECEIVED',
            amountMru: initAmt,
            paymentMethod: initialMethod,
            note: const Value('مبلغ استثمار مبدئي'),
            createdAt: now,
          ),
        );
      }
    });
  }

  /// تحديث بيانات مستثمر (الاسم والهاتف).
  Future<void> updateInvestor({
    required String id,
    required String fullName,
    String? phone,
  }) {
    return (update(investors)..where((t) => t.id.equals(id))).write(
      InvestorsCompanion(
        fullName: Value(fullName),
        phone: Value(phone),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// حذف مستثمر مع سجل حركاته.
  Future<void> deleteInvestor(String id) {
    return transaction(() async {
      await (delete(investorEntries)..where((t) => t.investorId.equals(id)))
          .go();
      await (delete(investors)..where((t) => t.id.equals(id))).go();
    });
  }

  /// تسجيل حركة مالية لمستثمر:
  /// - RECEIVED: استلام مبلغ من المستثمر (يزيد رصيده "له" +)
  /// - PAID_CASH: إرسال دفعة للمستثمر (ينقص رصيده "له" -، وإذا تجاوز يصبح "عليه")
  Future<void> recordInvestorCashMovement({
    required String entryId,
    required String investorId,
    required String type,
    required Decimal amountMru,
    required String paymentMethod,
    String? note,
  }) {
    final now = DateTime.now();
    return transaction(() async {
      final inv = await (select(investors)
            ..where((t) => t.id.equals(investorId)))
          .getSingle();
      final nextBalance = type == 'RECEIVED'
          ? inv.balanceMru + amountMru
          : inv.balanceMru - amountMru;

      await into(investorEntries).insert(
        InvestorEntriesCompanion.insert(
          id: entryId,
          investorId: investorId,
          type: type,
          amountMru: amountMru,
          paymentMethod: paymentMethod,
          note: Value(note),
          createdAt: now,
        ),
      );
      await (update(investors)..where((t) => t.id.equals(investorId))).write(
        InvestorsCompanion(
          balanceMru: Value(nextBalance),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// تسليم سبيكة كاملة أو جزء منها (بالغرام) من المخزون المتاح للمستثمر وخصم قيمتها من رصيده في معاملة ACID واحدة.
  Future<void> recordInvestorGoldSettlement({
    required String entryId,
    required String investorId,
    required List<String> buyTransactionIds,
    required String sellTransactionId,
    required String batchId,
    required Decimal totalWeightGrams,
    required Decimal weightedKarat,
    required Decimal base22Mru,
    required Decimal valueMru,
    required Decimal totalCostMru,
    required String splitId,
    bool isFullBatch = true,
    String? note,
  }) {
    final now = DateTime.now();
    return transaction(() async {
      // 1. خصم الذهب المختار من المخزون المتاح (سبيكة كاملة أو جزء بالغرام FIFO)
      if (isFullBatch) {
        for (final id in buyTransactionIds) {
          await (update(transactions)..where((t) => t.id.equals(id))).write(
            const TransactionsCompanion(
              type: Value('SOLD'),
              syncStatus: Value('PENDING'),
            ),
          );
        }
      } else {
        var remainingToDeduct = totalWeightGrams;
        final batchBuys = await (select(transactions)
              ..where(
                (t) => t.batchId.equals(batchId) & t.type.equals('BUY'),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();

        for (final tx in batchBuys) {
          if (remainingToDeduct <= Decimal.zero) break;
          if (tx.weightGrams <= remainingToDeduct) {
            await (update(transactions)..where((t) => t.id.equals(tx.id)))
                .write(
              const TransactionsCompanion(
                type: Value('SOLD'),
                syncStatus: Value('PENDING'),
              ),
            );
            remainingToDeduct -= tx.weightGrams;
          } else {
            // خصم جزئي من هذه القطعة مع الحفاظ على التناسب الدقيق للتكلفة
            final newWeight = tx.weightGrams - remainingToDeduct;
            final ratio = (newWeight / tx.weightGrams)
                .toDecimal(scaleOnInfinitePrecision: 10);
            final newTotalMru = tx.totalMru * ratio;
            await (update(transactions)..where((t) => t.id.equals(tx.id)))
                .write(
              TransactionsCompanion(
                weightGrams: Value(newWeight),
                totalMru: Value(newTotalMru),
                syncStatus: const Value('PENDING'),
              ),
            );
            remainingToDeduct = Decimal.zero;
          }
        }
      }

      // 2. تسجيل عملية إخراج/بيع الذهب من المخزون
      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: sellTransactionId,
          batchId: batchId,
          type: 'SELL',
          weightGrams: totalWeightGrams,
          measuredKarat: weightedKarat,
          base22Mru: base22Mru,
          totalMru: valueMru,
          syncStatus: const Value('PENDING'),
          createdAt: now,
        ),
      );

      await into(paymentSplits).insert(
        PaymentSplitsCompanion.insert(
          id: splitId,
          transactionId: sellTransactionId,
          method: 'INVESTOR_GOLD',
          amountMru: valueMru,
          receiptPath: Value('COST:${totalCostMru.toString()}'),
        ),
      );

      // 3. تسجيل حركة تسليم الذهب في حساب المستثمر وتحديث رصيده
      final inv = await (select(investors)
            ..where((t) => t.id.equals(investorId)))
          .getSingle();

      await into(investorEntries).insert(
        InvestorEntriesCompanion.insert(
          id: entryId,
          investorId: investorId,
          type: 'PAID_GOLD',
          amountMru: valueMru,
          paymentMethod: 'GOLD',
          goldWeightGrams: Value(totalWeightGrams),
          goldKarat: Value(weightedKarat),
          note: Value(note),
          createdAt: now,
        ),
      );

      await (update(investors)..where((t) => t.id.equals(investorId))).write(
        InvestorsCompanion(
          balanceMru: Value(inv.balanceMru - valueMru),
          updatedAt: Value(now),
        ),
      );
    });
  }

  // ==================== إدارة الصندوق ورأس المال والمصاريف ====================

  /// متابعة جميع حركات الصندوق مرتبة من الأحدث للأقدم.
  Stream<List<CashboxEntry>> watchCashboxEntries() => (select(cashboxEntries)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  /// إضافة حركة يدوية للصندوق (إيداع رأس مال، سحب، أو مصروف).
  Future<void> addCashboxEntry({
    required String id,
    required String type,
    required Decimal amountMru,
    String paymentMethod = 'CASH',
    String? category,
    String? note,
    String? referenceTxId,
    DateTime? createdAt,
  }) {
    return into(cashboxEntries).insert(
      CashboxEntriesCompanion.insert(
        id: id,
        type: type,
        amountMru: amountMru,
        paymentMethod: Value(paymentMethod),
        category: Value(category),
        note: Value(note),
        referenceTxId: Value(referenceTxId),
        createdAt: createdAt ?? DateTime.now(),
      ),
    );
  }

  /// حذف حركة من الصندوق.
  Future<void> deleteCashboxEntry(String id) =>
      (delete(cashboxEntries)..where((t) => t.id.equals(id))).go();

  /// تصفير الحساب بالكامل: حذف جميع السجلات المالية والمخزون والعملاء والمستثمرين والصندوق محلياً في معاملة واحدة.
  Future<void> resetAllAccountData() {
    return transaction(() async {
      await delete(cashboxEntries).go();
      await delete(customerSettlements).go();
      await delete(investorEntries).go();
      await delete(paymentSplits).go();
      await delete(transactions).go();
      await delete(goldBatches).go();
      await delete(investors).go();
      await delete(customers).go();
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
