import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gold_ayar/core/currency.dart';
import 'package:gold_ayar/data/database.dart';
import 'package:gold_ayar/data/services/pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generateBatchReport builds valid PDF without runtime errors', () async {
    final batch = GoldBatche(
      id: 'batch-1',
      name: 'السبيكة 0002',
      targetGrams: Decimal.fromInt(500),
      status: 'OPEN',
      createdAt: DateTime(2026, 12, 7, 13, 0),
    );
    final items = [
      GoldTransaction(
        id: 'tx-2',
        batchId: 'batch-1',
        type: 'BUY',
        weightGrams: Decimal.parse('36'),
        measuredKarat: Decimal.parse('22'),
        base22Mru: Decimal.parse('4557.145'),
        totalMru: Decimal.parse('164057.213'),
        createdAt: DateTime(2026, 12, 7, 13, 25),
        syncStatus: 'SYNCED',
      ),
      GoldTransaction(
        id: 'tx-1',
        batchId: 'batch-1',
        type: 'BUY',
        weightGrams: Decimal.parse('10.6'),
        measuredKarat: Decimal.parse('22.2'),
        base22Mru: Decimal.parse('4557.145'),
        totalMru: Decimal.parse('48744.878'),
        createdAt: DateTime(2026, 12, 7, 13, 12),
        syncStatus: 'SYNCED',
      ),
    ];

    final tempDir = await Directory.systemTemp.createTemp('ayar_pdf_test_');
    try {
      const pdfService = PdfService();
      final file = await pdfService.generateBatchReport(
        batch: batch,
        items: items,
        totalWeight: Decimal.parse('46.6'),
        weightedKarat: Decimal.parse('22.0455'),
        totalCostMru: Decimal.parse('212802.091'),
        unit: CurrencyUnit.mro,
        shopName: 'محل عيار الذهب',
        ownerName: 'أحمد محمد',
        shopPhone: '22000000',
        shopAddress: 'نواكشوط - السوق المركزي',
        shopEmail: 'shop@ayargold.mr',
        outputDir: tempDir,
      );

      expect(await file.exists(), isTrue);
      final bytes = await file.readAsBytes();
      expect(bytes.length, greaterThan(1000));
      // PDF magic header "%PDF-"
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    } finally {
      await tempDir.delete(recursive: true);
    }
  });
}
