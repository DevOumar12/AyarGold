import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../database.dart';

class SyncResult {
  const SyncResult({
    required this.uploadedTransactions,
    required this.uploadedReceipts,
    required this.pulledRecords,
    this.uploadedRecords = 0,
    this.error,
  });

  final int uploadedTransactions;
  final int uploadedReceipts;
  final int pulledRecords;
  final int uploadedRecords;
  final String? error;

  bool get isOk => error == null;
}

/// خدمة النسخ الاحتياطي والمزامنة الثنائية Offline-First بين Drift (SQLite) و Supabase.
/// تضمن حفظ جميع بيانات المستخدم (السبائك، المعاملات، تقسيمات الدفع، العملاء، التسويات، المستثمرين)
/// واستعادتها تلقائياً أو يدوياً عند تغيير الهاتف أو إعادة تثبيت التطبيق.
class SyncService {
  SyncService(this._db, [Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final AppDatabase _db;
  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _isSyncing = false;

  /// تفعيل المزامنة التلقائية فور فتح التطبيق/تسجيل الدخول وعند عودة الاتصال بالإنترنت.
  void startAutoSync() {
    _sub?.cancel();
    // مزامنة واستعادة تلقائية فور تسجيل الدخول (تسترجع البيانات تلقائياً على الهاتف الجديد)
    unawaited(syncBidirectional());
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        unawaited(syncBidirectional());
      }
    });
  }

  void dispose() {
    _sub?.cancel();
  }

  /// التأكد من وجود صف التاجر في جدول merchants قبل رفع أي جداول تابعة.
  Future<void> _ensureMerchantRow(SupabaseClient client, User user) async {
    final existing = await client
        .from('merchants')
        .select('id')
        .eq('id', user.id)
        .maybeSingle();
    if (existing == null) {
      final meta = user.userMetadata ?? const <String, dynamic>{};
      final ownerName = (meta['owner_name'] ??
              meta['full_name'] ??
              meta['name'] ??
              '')
          .toString();
      await client.from('merchants').insert({
        'id': user.id,
        'shop_name': (meta['shop_name'] ?? '').toString(),
        'owner_name': ownerName,
        'phone': meta['phone']?.toString(),
      });
    }
  }

  /// رفع صورة إيصال محلية إلى Supabase Storage إن كانت ملفاً محلياً فعلياً.
  Future<({String? url, bool uploaded})> _uploadReceiptIfLocal({
    required SupabaseClient client,
    required String merchantId,
    required String objectName,
    required String? receiptPath,
  }) async {
    if (receiptPath == null || receiptPath.isEmpty) {
      return (url: receiptPath, uploaded: false);
    }
    if (receiptPath.startsWith('http') ||
        receiptPath.startsWith('$merchantId/') ||
        receiptPath.startsWith('COST:') ||
        DateTime.tryParse(receiptPath) != null) {
      return (url: receiptPath, uploaded: false);
    }

    try {
      final file = File(receiptPath);
      if (!await file.exists()) {
        return (url: receiptPath, uploaded: false);
      }
      final ext = p.extension(file.path).isEmpty ? '.jpg' : p.extension(file.path);
      final storagePath = '$merchantId/$objectName$ext';
      await client.storage.from('receipts').upload(
            storagePath,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      return (url: storagePath, uploaded: true);
    } catch (_) {
      return (url: receiptPath, uploaded: false);
    }
  }

  /// رفع البيانات المحلية إلى سحابة Supabase (جميع الجداول الـ 7 + صور الإيصالات).
  /// عند تمرير [fullBackup] = true يتم رفع نسخة احتياطية شاملة لكل السجلات المحلية.
  Future<SyncResult> syncPending({bool fullBackup = false}) async {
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
    var uploadedRecords = 0;

    try {
      final merchantId = user.id;
      await _ensureMerchantRow(client, user);
      await _flushPendingDeletes(client, merchantId);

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
        uploadedRecords += localCustomers.length;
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
        uploadedRecords += localBatches.length;
      }

      // 3. مزامنة المعاملات وتفاصيل الدفع وصور الإيصالات
      final txsToUpload = fullBackup
          ? await _db.select(_db.transactions).get()
          : await (_db.select(_db.transactions)
                ..where((t) => t.syncStatus.equals('PENDING')))
              .get();

      for (final tx in txsToUpload) {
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
          final uploadRes = await _uploadReceiptIfLocal(
            client: client,
            merchantId: merchantId,
            objectName: s.id,
            receiptPath: s.receiptPath,
          );
          if (uploadRes.uploaded) uploadedReceipts++;

          await client.from('payment_splits').upsert(
            {
              'id': s.id,
              'merchant_id': merchantId,
              'transaction_id': s.transactionId,
              'method': s.method,
              'amount_mru': s.amountMru.toString(),
              'receipt_url': uploadRes.url,
            },
            onConflict: 'id',
          );
          uploadedRecords++;
        }

        await (_db.update(_db.transactions)..where((t) => t.id.equals(tx.id)))
            .write(const TransactionsCompanion(syncStatus: Value('SYNCED')));
        uploadedTx++;
        uploadedRecords++;
      }

      // 4. مزامنة تسويات ودفعات العملاء
      final localSettlements = await _db.select(_db.customerSettlements).get();
      if (localSettlements.isNotEmpty) {
        final settlementRows = <Map<String, dynamic>>[];
        for (final st in localSettlements) {
          final uploadRes = await _uploadReceiptIfLocal(
            client: client,
            merchantId: merchantId,
            objectName: 'settlement_${st.id}',
            receiptPath: st.receiptPath,
          );
          if (uploadRes.uploaded) uploadedReceipts++;

          settlementRows.add({
            'id': st.id,
            'merchant_id': merchantId,
            'customer_id': st.customerId,
            'kind': st.kind,
            'amount_mru': st.amountMru.toString(),
            'payment_method': st.paymentMethod,
            'receipt_url': uploadRes.url,
            'note': st.note,
            'created_at': st.createdAt.toUtc().toIso8601String(),
          });
        }
        await client
            .from('customer_settlements')
            .upsert(settlementRows, onConflict: 'id');
        uploadedRecords += localSettlements.length;
      }

      // 5. مزامنة المستثمرين وحركاتهم
      final localInvestors = await _db.select(_db.investors).get();
      if (localInvestors.isNotEmpty) {
        await client.from('investors').upsert(
          [
            for (final inv in localInvestors)
              {
                'id': inv.id,
                'merchant_id': merchantId,
                'full_name': inv.fullName,
                'phone': inv.phone,
                'balance_mru': inv.balanceMru.toString(),
                'updated_at': inv.updatedAt.toUtc().toIso8601String(),
              },
          ],
          onConflict: 'id',
        );
        uploadedRecords += localInvestors.length;
      }

      final localEntries = await _db.select(_db.investorEntries).get();
      if (localEntries.isNotEmpty) {
        await client.from('investor_entries').upsert(
          [
            for (final e in localEntries)
              {
                'id': e.id,
                'merchant_id': merchantId,
                'investor_id': e.investorId,
                'type': e.type,
                'amount_mru': e.amountMru.toString(),
                'payment_method': e.paymentMethod,
                'gold_weight_grams': e.goldWeightGrams?.toString(),
                'gold_karat': e.goldKarat?.toString(),
                'note': e.note,
                'created_at': e.createdAt.toUtc().toIso8601String(),
              },
          ],
          onConflict: 'id',
        );
        uploadedRecords += localEntries.length;
      }

      // 6. مزامنة الصندوق والمصاريف
      final localCashbox = await _db.select(_db.cashboxEntries).get();
      if (localCashbox.isNotEmpty) {
        try {
          await client.from('cashbox_entries').upsert(
            [
              for (final c in localCashbox)
                {
                  'id': c.id,
                  'merchant_id': merchantId,
                  'type': c.type,
                  'amount_mru': c.amountMru.toString(),
                  'payment_method': c.paymentMethod,
                  'category': c.category,
                  'note': c.note,
                  'reference_tx_id': c.referenceTxId,
                  'created_at': c.createdAt.toUtc().toIso8601String(),
                },
            ],
            onConflict: 'id',
          );
          uploadedRecords += localCashbox.length;
        } catch (_) {
          // في حال لم يُطبّق ترحيل cashbox_entries على السحابة بعد، لا نعطّل باقي المزامنة
        }
      }

      return SyncResult(
        uploadedTransactions: uploadedTx,
        uploadedReceipts: uploadedReceipts,
        uploadedRecords: uploadedRecords,
        pulledRecords: 0,
      );
    } catch (e) {
      return SyncResult(
        uploadedTransactions: uploadedTx,
        uploadedReceipts: uploadedReceipts,
        uploadedRecords: uploadedRecords,
        pulledRecords: 0,
        error: e.toString(),
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// استرجاع النسخة الاحتياطية الكاملة من Supabase عند تغيير الهاتف أو إعادة التثبيت.
  Future<SyncResult> pullFromCloud() async {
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

    // حماية صارمة: منع سحب البيانات السحابية إلا إلى قاعدة بيانات نفس الحساب
    if (_db.userScope != sanitizeDbScope(user.id)) {
      return const SyncResult(
        uploadedTransactions: 0,
        uploadedReceipts: 0,
        pulledRecords: 0,
      );
    }

    _isSyncing = true;
    try {
      final merchantId = user.id;
      var pulled = 0;

      // تنفيذ أي عمليات حذف معلّقة على السحابة قبل الاستعادة لمنع عودة العمليات المحذوفة
      await _flushPendingDeletes(client, merchantId);
      final stillPendingDeletes = await _readPendingDeletes();

      final remoteCustomers =
          await client.from('customers').select().eq('merchant_id', merchantId);
      final remoteBatches =
          await client.from('batches').select().eq('merchant_id', merchantId);
      final remoteTxs = await client
          .from('transactions')
          .select()
          .eq('merchant_id', merchantId);
      final remoteSplits = await client
          .from('payment_splits')
          .select()
          .eq('merchant_id', merchantId);
      final remoteSettlements = await client
          .from('customer_settlements')
          .select()
          .eq('merchant_id', merchantId);
      final remoteInvestors =
          await client.from('investors').select().eq('merchant_id', merchantId);
      final remoteEntries = await client
          .from('investor_entries')
          .select()
          .eq('merchant_id', merchantId);
      List<dynamic> remoteCashbox = const [];
      try {
        remoteCashbox = await client
            .from('cashbox_entries')
            .select()
            .eq('merchant_id', merchantId);
      } catch (_) {}

      await _db.transaction(() async {
        for (final row in remoteCustomers) {
          await _db.into(_db.customers).insertOnConflictUpdate(
                CustomersCompanion.insert(
                  id: row['id'] as String,
                  fullName: row['full_name'] as String,
                  phone: Value(row['phone'] as String?),
                  balanceMru:
                      Value(Decimal.parse(row['balance_mru'].toString())),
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
          if (stillPendingDeletes.contains(row['id'] as String)) continue;
          await _db.into(_db.transactions).insertOnConflictUpdate(
                TransactionsCompanion.insert(
                  id: row['id'] as String,
                  batchId: row['batch_id'] as String,
                  customerId: Value(row['customer_id'] as String?),
                  type: row['type'] as String,
                  weightGrams: Decimal.parse(row['weight_grams'].toString()),
                  measuredKarat:
                      Decimal.parse(row['measured_karat'].toString()),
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

        for (final row in remoteSettlements) {
          await _db.into(_db.customerSettlements).insertOnConflictUpdate(
                CustomerSettlementsCompanion.insert(
                  id: row['id'] as String,
                  customerId: row['customer_id'] as String,
                  kind: row['kind'] as String,
                  amountMru: Decimal.parse(row['amount_mru'].toString()),
                  paymentMethod: row['payment_method'] as String,
                  receiptPath: Value(row['receipt_url'] as String?),
                  note: Value(row['note'] as String?),
                  createdAt: DateTime.parse(row['created_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteInvestors) {
          await _db.into(_db.investors).insertOnConflictUpdate(
                InvestorsCompanion.insert(
                  id: row['id'] as String,
                  fullName: row['full_name'] as String,
                  phone: Value(row['phone'] as String?),
                  balanceMru:
                      Value(Decimal.parse(row['balance_mru'].toString())),
                  updatedAt: DateTime.parse(row['updated_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteEntries) {
          await _db.into(_db.investorEntries).insertOnConflictUpdate(
                InvestorEntriesCompanion.insert(
                  id: row['id'] as String,
                  investorId: row['investor_id'] as String,
                  type: row['type'] as String,
                  amountMru: Decimal.parse(row['amount_mru'].toString()),
                  paymentMethod: row['payment_method'] as String,
                  goldWeightGrams: Value(
                    row['gold_weight_grams'] != null
                        ? Decimal.parse(row['gold_weight_grams'].toString())
                        : null,
                  ),
                  goldKarat: Value(
                    row['gold_karat'] != null
                        ? Decimal.parse(row['gold_karat'].toString())
                        : null,
                  ),
                  note: Value(row['note'] as String?),
                  createdAt: DateTime.parse(row['created_at'] as String),
                ),
              );
          pulled++;
        }

        for (final row in remoteCashbox) {
          await _db.into(_db.cashboxEntries).insertOnConflictUpdate(
                CashboxEntriesCompanion.insert(
                  id: row['id'] as String,
                  type: row['type'] as String,
                  amountMru: Decimal.parse(row['amount_mru'].toString()),
                  paymentMethod:
                      Value((row['payment_method'] as String?) ?? 'CASH'),
                  category: Value(row['category'] as String?),
                  note: Value(row['note'] as String?),
                  referenceTxId: Value(row['reference_tx_id'] as String?),
                  createdAt: DateTime.parse(row['created_at'] as String),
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
    } finally {
      _isSyncing = false;
    }
  }

  /// مزامنة ثنائية كاملة: رفع التعديلات المحلية ثم استعادة أي بيانات من السحابة.
  Future<SyncResult> syncBidirectional({bool fullUpload = false}) async {
    final pushRes = await syncPending(fullBackup: fullUpload);
    if (!pushRes.isOk) return pushRes;

    final pullRes = await pullFromCloud();
    if (!pullRes.isOk) {
      return SyncResult(
        uploadedTransactions: pushRes.uploadedTransactions,
        uploadedReceipts: pushRes.uploadedReceipts,
        uploadedRecords: pushRes.uploadedRecords,
        pulledRecords: 0,
        error: pullRes.error,
      );
    }

    return SyncResult(
      uploadedTransactions: pushRes.uploadedTransactions,
      uploadedReceipts: pushRes.uploadedReceipts,
      uploadedRecords: pushRes.uploadedRecords,
      pulledRecords: pullRes.pulledRecords,
    );
  }

  Future<File> _pendingDeletesFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'pending_tx_deletes_${_db.userScope}.json'));
  }

  Future<Set<String>> _readPendingDeletes() async {
    try {
      final f = await _pendingDeletesFile();
      if (!await f.exists()) return <String>{};
      final raw = jsonDecode(await f.readAsString());
      if (raw is List) {
        return raw.map((e) => e.toString()).toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  Future<void> _writePendingDeletes(Set<String> ids) async {
    try {
      final f = await _pendingDeletesFile();
      if (ids.isEmpty) {
        if (await f.exists()) await f.delete();
      } else {
        await f.writeAsString(jsonEncode(ids.toList()));
      }
    } catch (_) {}
  }

  Future<void> _deleteTxRemote(
    SupabaseClient client,
    String merchantId,
    String txId,
  ) async {
    try {
      await client
          .from('cashbox_entries')
          .delete()
          .eq('merchant_id', merchantId)
          .eq('reference_tx_id', txId);
    } catch (_) {}
    await client
        .from('payment_splits')
        .delete()
        .eq('merchant_id', merchantId)
        .eq('transaction_id', txId);
    await client
        .from('transactions')
        .delete()
        .eq('merchant_id', merchantId)
        .eq('id', txId);
  }

  Future<void> _flushPendingDeletes(
    SupabaseClient client,
    String merchantId,
  ) async {
    final pending = await _readPendingDeletes();
    if (pending.isEmpty) return;
    final remaining = Set<String>.of(pending);
    for (final txId in pending) {
      try {
        await _deleteTxRemote(client, merchantId, txId);
        remaining.remove(txId);
      } catch (_) {}
    }
    await _writePendingDeletes(remaining);
  }

  /// حذف عملية شراء من سحابة Supabase (مع حفظها في قائمة الانتظار عند انقطاع الإنترنت لمنع عودتها عند إعادة التشغيل).
  Future<void> deletePurchaseFromCloud(
    String transactionId, {
    String? affectedCustomerId,
  }) async {
    final pending = await _readPendingDeletes();
    pending.add(transactionId);
    await _writePendingDeletes(pending);

    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    if (_db.userScope != sanitizeDbScope(user.id)) return;

    final merchantId = user.id;
    try {
      await _deleteTxRemote(client, merchantId, transactionId);

      // تحديث رصيد العميل في السحابة بعد عكس أثر الدين
      if (affectedCustomerId != null) {
        final c = await (_db.select(_db.customers)
              ..where((t) => t.id.equals(affectedCustomerId)))
            .getSingleOrNull();
        if (c != null) {
          await client.from('customers').upsert(
            {
              'id': c.id,
              'merchant_id': merchantId,
              'full_name': c.fullName,
              'phone': c.phone,
              'balance_mru': c.balanceMru.toString(),
              'updated_at': c.updatedAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
          );
        }
      }

      pending.remove(transactionId);
      await _writePendingDeletes(pending);
    } catch (_) {
      // سيبقى المعرّف في قائمة الانتظار ليُحذف تلقائياً فور عودة الاتصال قبل أي pull
    }
  }

  /// حذف جميع سجلات الحساب المالية والمخزون من السحابة (عند تصفير الحساب) مع الإبقاء على حساب التاجر واشتراكه.
  Future<String?> wipeCloudAccountData() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return null;
    if (_db.userScope != sanitizeDbScope(user.id)) return null;

    final merchantId = user.id;
    try {
      // الحذف بترتيب آمن يراعي العلاقات الخارجية (الجداول الفرعية ثم الرئيسية)
      try {
        await client.from('cashbox_entries').delete().eq('merchant_id', merchantId);
      } catch (_) {}
      await client.from('customer_settlements').delete().eq('merchant_id', merchantId);
      await client.from('investor_entries').delete().eq('merchant_id', merchantId);
      await client.from('payment_splits').delete().eq('merchant_id', merchantId);
      await client.from('transactions').delete().eq('merchant_id', merchantId);
      await client.from('batches').delete().eq('merchant_id', merchantId);
      await client.from('investors').delete().eq('merchant_id', merchantId);
      await client.from('customers').delete().eq('merchant_id', merchantId);
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
