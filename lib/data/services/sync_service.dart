import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../database.dart';

class SyncResult {
  const SyncResult({
    required this.uploadedTransactions,
    required this.uploadedReceipts,
    required this.pulledRecords,
    this.error,
  });

  final int uploadedTransactions;
  final int uploadedReceipts;
  final int pulledRecords;
  final String? error;

  bool get isOk => error == null;
}

/// خدمة المزامنة الثنائية Offline-First بين Drift (SQLite) و Supabase PostgreSQL/Storage.
/// (FR-DM-04 و SRS 4.3 Reliability).
class SyncService {
  SyncService(this._db, [Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final AppDatabase _db;
  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _isSyncing = false;

  /// تفعيل المزامنة التلقائية فور عودة الاتصال بالإنترنت.
  void startAutoSync() {
    _sub?.cancel();
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        syncPending();
      }
    });
  }

  void dispose() {
    _sub?.cancel();
  }

  /// رفع كافة المعاملات المعلقة (PENDING) والدفعات والعملاء وصور الإيصالات إلى Supabase.
  Future<SyncResult> syncPending() async {
    if (_isSyncing) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
      );
    }

    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
        error: 'غير متصل بسحابة Supabase أو لم يتم تسجيل الدخول.',
      );
    }

    // حماية صارمة: منع المزامنة إذا لم يطابق معرّف قاعدة البيانات المحلية معرّف المستخدم الحالي
    if (_db.userScope != sanitizeDbScope(user.id)) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
      );
    }

    _isSyncing = true;
    var uploadedTx = 0;
    var uploadedReceipts = 0;

    try {
      final merchantId = user.id;

      // 1. مزامنة العملاء أولاً (لضمان وجود مفاتيح الربط الخارجية)
      final localCustomers = await _db.select(_db.customers).get();
      if (localCustomers.isNotEmpty) {
        await client.from('customers').upsert(
          [
            for (final c in localCustomers)
              {
                'id': c.id,
                'merchant_id': merchantId,
                'full_name': c.fullName,
                'phone': c.phone,
                'balance_mru': c.balanceMru.toString(),
                'updated_at': c.updatedAt.toUtc().toIso8601String(),
              },
          ],
          onConflict: 'id',
        );
      }

      // 2. مزامنة الدفعات (السبائك)
      final localBatches = await _db.select(_db.goldBatches).get();
      if (localBatches.isNotEmpty) {
        await client.from('batches').upsert(
          [
            for (final b in localBatches)
              {
                'id': b.id,
                'merchant_id': merchantId,
                'batch_name': b.name,
                'target_weight': b.targetGrams.toString(),
                'sale_price_mru': b.salePriceMru?.toString(),
                'status': b.status,
                'created_at': b.createdAt.toUtc().toIso8601String(),
              },
          ],
          onConflict: 'id',
        );
      }

      // 3. مزامنة المعاملات المعلقة (PENDING) وتفاصيل الدفع وصور الإيصالات
      final pendingTxs = await (_db.select(_db.transactions)
            ..where((t) => t.syncStatus.equals('PENDING')))
          .get();

      for (final tx in pendingTxs) {
        await client.from('transactions').upsert(
          {
            'id': tx.id,
            'merchant_id': merchantId,
            'batch_id': tx.batchId,
            'customer_id': tx.customerId,
            'type': tx.type,
            'weight_grams': tx.weightGrams.toString(),
            'measured_karat': tx.measuredKarat.toString(),
            'base_22k_price': tx.base22Mru.toString(),
            'total_amount_mru': tx.totalMru.toString(),
            'sync_status': 'SYNCED',
            'created_at': tx.createdAt.toUtc().toIso8601String(),
          },
          onConflict: 'id',
        );

        final splits = await (_db.select(_db.paymentSplits)
              ..where((s) => s.transactionId.equals(tx.id)))
            .get();

        for (final s in splits) {
          var receiptUrl = s.receiptPath;
          if (receiptUrl != null &&
              receiptUrl.isNotEmpty &&
              !receiptUrl.startsWith('http') &&
              !receiptUrl.startsWith('$merchantId/')) {
            final file = File(receiptUrl);
            if (await file.exists()) {
              final ext = p.extension(file.path).isEmpty
                  ? '.jpg'
                  : p.extension(file.path);
              final storagePath = '$merchantId/${s.id}$ext';
              await client.storage.from('receipts').upload(
                    storagePath,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );
              receiptUrl = storagePath;
              uploadedReceipts++;
            }
          }

          await client.from('payment_splits').upsert(
            {
              'id': s.id,
              'merchant_id': merchantId,
              'transaction_id': s.transactionId,
              'method': s.method,
              'amount_mru': s.amountMru.toString(),
              'receipt_url': receiptUrl,
            },
            onConflict: 'id',
          );
        }

        // تحديث حالة المعاملة محلياً إلى SYNCED
        await (_db.update(_db.transactions)..where((t) => t.id.equals(tx.id)))
            .write(const TransactionsCompanion(syncStatus: Value('SYNCED')));
        uploadedTx++;
      }

      return SyncResult(
        uploadedTransactions: uploadedTx,
        uploadedReceipts: uploadedReceipts,
        pulledRecords: 0,
      );
    } catch (e) {
      return SyncResult(
        uploadedTransactions: uploadedTx,
        uploadedReceipts: uploadedReceipts,
        pulledRecords: 0,
        error: e.toString(),
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// استرجاع النسخة الاحتياطية من Supabase عند تسجيل الدخول من هاتف جديد (SRS 4.3).
  Future<SyncResult> pullFromCloud() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
        error: 'غير متصل بسحابة Supabase.',
      );
    }

    // حماية صارمة: منع سحب البيانات السحابية إلا إلى قاعدة بيانات نفس الحساب
    if (_db.userScope != sanitizeDbScope(user.id)) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
      );
    }

    try {
      var pulled = 0;

      final remoteCustomers = await client.from('customers').select();
      final remoteBatches = await client.from('batches').select();
      final remoteTxs = await client.from('transactions').select();
      final remoteSplits = await client.from('payment_splits').select();

      await _db.transaction(() async {
        for (final row in remoteCustomers) {
          await _db.into(_db.customers).insertOnConflictUpdate(
                CustomersCompanion.insert(
                  id: row['id'] as String,
                  fullName: row['full_name'] as String,
                  phone: Value(row['phone'] as String?),
                  balanceMru: Value(Decimal.parse(row['balance_mru'].toString())),
                  updatedAt: DateTime.parse(row['updated_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteBatches) {
          await _db.into(_db.goldBatches).insertOnConflictUpdate(
                GoldBatchesCompanion.insert(
                  id: row['id'] as String,
                  name: row['batch_name'] as String,
                  targetGrams: Decimal.parse(row['target_weight'].toString()),
                  salePriceMru: Value(
                    row['sale_price_mru'] != null
                        ? Decimal.parse(row['sale_price_mru'].toString())
                        : null,
                  ),
                  status: Value((row['status'] as String?) ?? 'OPEN'),
                  createdAt: DateTime.parse(row['created_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteTxs) {
          await _db.into(_db.transactions).insertOnConflictUpdate(
                TransactionsCompanion.insert(
                  id: row['id'] as String,
                  batchId: row['batch_id'] as String,
                  customerId: Value(row['customer_id'] as String?),
                  type: row['type'] as String,
                  weightGrams: Decimal.parse(row['weight_grams'].toString()),
                  measuredKarat: Decimal.parse(row['measured_karat'].toString()),
                  base22Mru: Decimal.parse(row['base_22k_price'].toString()),
                  totalMru: Decimal.parse(row['total_amount_mru'].toString()),
                  syncStatus: const Value('SYNCED'),
                  createdAt: DateTime.parse(row['created_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteSplits) {
          await _db.into(_db.paymentSplits).insertOnConflictUpdate(
                PaymentSplitsCompanion.insert(
                  id: row['id'] as String,
                  transactionId: row['transaction_id'] as String,
                  method: row['method'] as String,
                  amountMru: Decimal.parse(row['amount_mru'].toString()),
                  receiptPath: Value(row['receipt_url'] as String?),
                ),
              );
          pulled++;
        }
      });

      return SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: pulled,
      );
    } catch (e) {
      return SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
        error: e.toString(),
      );
    }
  }
}
