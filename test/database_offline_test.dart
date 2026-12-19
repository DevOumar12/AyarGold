import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gold_ayar/data/database.dart';
import 'package:gold_ayar/domain/gold_calculator.dart';
import 'package:gold_ayar/presentation/cashbox_screen.dart';

/// اختبارات تكامل قاعدة Drift والعمل دون إنترنت (SRS القسم 10.1):
/// - تسجيل 50 عملية متتالية بدون إنترنت دون فقدان أو تكرار
/// - تحديث رصيد العميل (الدين) في معاملة ACID واحدة
/// - حساب العيار المتوسط الموزون وإغلاق الدفعة لحساب صافي الربح
void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('تسجيل 50 عملية شراء متتالية Offline مع تقسيم الدفع وتحديث الديون', () async {
    await db.createBatch(
      id: 'batch-1',
      name: 'سبيكة اختبار 500g',
      targetGrams: Decimal.fromInt(500),
    );
    await db.addCustomer(
      id: 'cust-1',
      fullName: 'محمد ولد أحمد',
      phone: '+22212345678',
    );

    final base22 = Decimal.fromInt(5000); // 5,000 MRU = 50,000 MRO
    final weightPerTx = Decimal.fromInt(10); // 50 × 10g = 500g
    final karat = Decimal.parse('22.00');
    final totalPerTx = GoldCalculator.total(
      weightGrams: weightPerTx,
      karat: karat,
      base22Price: base22,
    ); // 50,000 MRU
    final cashPart = Decimal.fromInt(40000);
    final debtPart = Decimal.fromInt(10000);

    for (var i = 0; i < 50; i++) {
      final txId = 'tx-$i';
      await db.savePurchase(
        tx: TransactionsCompanion.insert(
          id: txId,
          batchId: 'batch-1',
          customerId: const Value('cust-1'),
          type: 'BUY',
          weightGrams: weightPerTx,
          measuredKarat: karat,
          base22Mru: base22,
          totalMru: totalPerTx,
          createdAt: DateTime(2026, 12, 3, 10, i),
        ),
        splits: [
          PaymentSplitsCompanion.insert(
            id: 'split-cash-$i',
            transactionId: txId,
            method: 'CASH',
            amountMru: cashPart,
          ),
          PaymentSplitsCompanion.insert(
            id: 'split-debt-$i',
            transactionId: txId,
            method: 'DEBT',
            amountMru: debtPart,
          ),
        ],
        customerId: 'cust-1',
        debtMru: debtPart,
      );
    }

    final txs = await db.watchBatchTransactions('batch-1').first;
    expect(txs.length, 50);
    expect(txs.every((t) => t.syncStatus == 'PENDING'), isTrue);

    final totalWeight = txs.fold<Decimal>(
      Decimal.zero,
      (s, t) => s + t.weightGrams,
    );
    expect(totalWeight, Decimal.fromInt(500));

    final customers = await db.watchCustomers().first;
    // البائع للمحل له مبلغ لدى المحل (سالب): -50 × 10,000 MRU = -500,000 MRU
    expect(customers.single.balanceMru, -Decimal.fromInt(500000));
  });

  test('إغلاق الدفعة وحساب العيار المتوسط الموزون وصافي الربح', () async {
    await db.createBatch(
      id: 'batch-2',
      name: 'سبيكة مختلطة',
      targetGrams: Decimal.fromInt(500),
    );

    final base22 = Decimal.fromInt(5000);
    final t1Total = GoldCalculator.total(
      weightGrams: Decimal.fromInt(100),
      karat: Decimal.fromInt(22),
      base22Price: base22,
    );
    final t2Total = GoldCalculator.total(
      weightGrams: Decimal.fromInt(100),
      karat: Decimal.fromInt(20),
      base22Price: base22,
    );

    await db.savePurchase(
      tx: TransactionsCompanion.insert(
        id: 't1',
        batchId: 'batch-2',
        type: 'BUY',
        weightGrams: Decimal.fromInt(100),
        measuredKarat: Decimal.fromInt(22),
        base22Mru: base22,
        totalMru: t1Total,
        createdAt: DateTime.now(),
      ),
      splits: [
        PaymentSplitsCompanion.insert(
          id: 's1',
          transactionId: 't1',
          method: 'CASH',
          amountMru: t1Total,
        ),
      ],
    );

    await db.savePurchase(
      tx: TransactionsCompanion.insert(
        id: 't2',
        batchId: 'batch-2',
        type: 'BUY',
        weightGrams: Decimal.fromInt(100),
        measuredKarat: Decimal.fromInt(20),
        base22Mru: base22,
        totalMru: t2Total,
        createdAt: DateTime.now(),
      ),
      splits: [
        PaymentSplitsCompanion.insert(
          id: 's2',
          transactionId: 't2',
          method: 'BANKILY',
          amountMru: t2Total,
        ),
      ],
    );

    final txs = await db.watchBatchTransactions('batch-2').first;
    final avgKarat = GoldCalculator.weightedAverageKarat(
      txs.map((t) => (weight: t.weightGrams, karat: t.measuredKarat)),
    );
    expect(avgKarat, Decimal.fromInt(21));

    final totalCost = t1Total + t2Total;
    final salePrice = totalCost + Decimal.fromInt(75000);
    await db.closeBatch(batchId: 'batch-2', salePriceMru: salePrice);

    final batches = await db.watchBatches().first;
    final closed = batches.single;
    expect(closed.status, 'CLOSED');
    expect(closed.salePriceMru! - totalCost, Decimal.fromInt(75000));
  });

  test('الصندوق: إيداع رأس المال وخصم الشراء وإضافة بيع السبيكة وخصم المصاريف', () async {
    // 1. إيداع رأس مال 1,000,000 MRU
    await db.addCashboxEntry(
      id: 'cb-cap-1',
      type: 'CAPITAL_IN',
      amountMru: Decimal.fromInt(1000000),
      category: 'إيداع رأس مال',
    );

    // 2. إنشاء سبيكة وشراء ذهب بمبلغ 300,000 MRU نقداً
    await db.createBatch(
      id: 'batch-cb',
      name: 'السبيكة 0001',
      targetGrams: Decimal.fromInt(500),
    );
    await db.savePurchase(
      tx: TransactionsCompanion.insert(
        id: 'tx-cb-buy',
        batchId: 'batch-cb',
        type: 'BUY',
        weightGrams: Decimal.fromInt(60),
        measuredKarat: Decimal.fromInt(22),
        base22Mru: Decimal.fromInt(5000),
        totalMru: Decimal.fromInt(300000),
        createdAt: DateTime.now(),
      ),
      splits: [
        PaymentSplitsCompanion.insert(
          id: 'sp-cb-buy',
          transactionId: 'tx-cb-buy',
          method: 'CASH',
          amountMru: Decimal.fromInt(300000),
        ),
      ],
    );

    var entries = await db.watchCashboxEntries().first;
    expect(computeCashboxBalance(entries), Decimal.fromInt(700000));

    // 3. بيع السبيكة بمبلغ 350,000 MRU نقداً -> يضاف للصندوق
    await db.sellOperations(
      buyTransactionIds: const ['tx-cb-buy'],
      sellTransactionId: 'tx-cb-sell',
      batchId: 'batch-cb',
      totalWeightGrams: Decimal.fromInt(60),
      weightedKarat: Decimal.fromInt(22),
      base22Mru: Decimal.fromInt(5000),
      salePriceMru: Decimal.fromInt(350000),
      totalCostMru: Decimal.fromInt(300000),
      paymentMethod: 'CASH',
      splitId: 'sp-cb-sell',
    );

    entries = await db.watchCashboxEntries().first;
    expect(computeCashboxBalance(entries), Decimal.fromInt(1050000));

    // 4. إضافة مصروف 25,000 MRU -> يخصم من الصندوق
    await db.addCashboxEntry(
      id: 'cb-exp-1',
      type: 'EXPENSE',
      amountMru: Decimal.fromInt(25000),
      category: 'إيجار المحل',
    );

    entries = await db.watchCashboxEntries().first;
    expect(computeCashboxBalance(entries), Decimal.fromInt(1025000));
  });
}
