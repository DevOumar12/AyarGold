import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/currency.dart';
import '../database.dart';

/// خدمة توليد ومشاركة الفواتير وكشوفات الحساب بصيغة PDF باللغة العربية RTL (FR-CM-02).
class PdfService {
  const PdfService();

  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
  static final _dateFmt = DateFormat('yyyy-MM-dd HH:mm');

  Future<pw.ThemeData> _buildArabicTheme() async {
    try {
      final regData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(regData),
        bold: pw.Font.ttf(boldData),
      );
    } catch (_) {
      return pw.ThemeData.base();
    }
  }

  /// توليد كشف حساب عميل بصيغة PDF وحفظه كملف مؤقت.
  Future<File> generateCustomerStatement({
    required Customer customer,
    required List<GoldTransaction> history,
    required CurrencyUnit unit,
    String shopName = 'محل عيار الذهب',
  }) async {
    final theme = await _buildArabicTheme();
    final pdf = pw.Document(theme: theme);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final balanceDisplay =
        CurrencyConverter.toDisplay(customer.balanceMru, unit);
    final balanceStatus = customer.balanceMru > Decimal.zero
        ? 'عليه (مدين للمحل)'
        : customer.balanceMru < Decimal.zero
            ? 'له (دائن لدى المحل)'
            : 'الحساب مصفّر';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#121212'),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      shopName,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#D4AF37'),
                      ),
                    ),
                    pw.Text(
                      'كشف حساب عميل — عيار الذهب (Ayar Gold)',
                      style: const pw.TextStyle(
                        fontSize: 11,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  _dateFmt.format(DateTime.now()),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey300,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'اسم العميل: ${customer.fullName}',
                  style: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14),
                ),
                if (customer.phone != null && customer.phone!.isNotEmpty)
                  pw.Text('الهاتف: ${customer.phone}'),
                pw.SizedBox(height: 6),
                pw.Text(
                  'الرصيد الحالي: ${_numFmt.format(balanceDisplay.abs().toDouble())} $unitCode ($balanceStatus)',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 14,
                    color: customer.balanceMru > Decimal.zero
                        ? PdfColors.red800
                        : PdfColors.green800,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'سجل المعاملات (${history.length})',
            style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          if (history.isEmpty)
            pw.Text('لا توجد معاملات مسجلة لهذا العميل حتى الآن.')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#1F1B12')),
              cellAlignment: pw.Alignment.center,
              headers: [
                'التاريخ',
                'النوع',
                'الوزن (غ)',
                'العيار',
                'الإجمالي ($unitCode)',
              ],
              data: [
                for (final tx in history)
                  [
                    _dateFmt.format(tx.createdAt),
                    tx.type == 'BUY' ? 'شراء' : 'بيع',
                    tx.weightGrams.toString(),
                    tx.measuredKarat.toString(),
                    _numFmt.format(
                      CurrencyConverter.toDisplay(tx.totalMru, unit).toDouble(),
                    ),
                  ],
              ],
            ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final safeName = customer.fullName.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_');
    final file = File(p.join(dir.path, 'statement_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf'));
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  /// توليد تقرير دفعة (سبيكة) مغلقة أو مفتوحة بصيغة PDF.
  Future<File> generateBatchReport({
    required GoldBatche batch,
    required List<GoldTransaction> items,
    required Decimal totalWeight,
    required Decimal weightedKarat,
    required Decimal totalCostMru,
    required CurrencyUnit unit,
    String shopName = 'محل عيار الذهب',
  }) async {
    final theme = await _buildArabicTheme();
    final pdf = pw.Document(theme: theme);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);
    final saleDisp = batch.salePriceMru != null
        ? CurrencyConverter.toDisplay(batch.salePriceMru!, unit)
        : null;
    final profitDisp = batch.salePriceMru != null
        ? CurrencyConverter.toDisplay(batch.salePriceMru! - totalCostMru, unit)
        : null;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => [
          pw.Text(
            '$shopName — تقرير الدفعة: ${batch.name}',
            style: const pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('الحالة: ${batch.status == 'CLOSED' ? 'مغلقة' : 'مفتوحة'}'),
          pw.Text('الوزن المجمع: $totalWeight غ / الهدف: ${batch.targetGrams} غ'),
          pw.Text('العيار المتوسط الموزون: ${weightedKarat.toStringAsFixed(4)}'),
          pw.Text('إجمالي التكلفة: ${_numFmt.format(costDisp.toDouble())} $unitCode'),
          if (saleDisp != null)
            pw.Text('سعر البيع: ${_numFmt.format(saleDisp.toDouble())} $unitCode'),
          if (profitDisp != null)
            pw.Text(
              'صافي الربح: ${_numFmt.format(profitDisp.toDouble())} $unitCode',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: profitDisp >= Decimal.zero
                    ? PdfColors.green800
                    : PdfColors.red800,
              ),
            ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['التاريخ', 'الوزن (غ)', 'العيار', 'سعر 22K', 'المجموع ($unitCode)'],
            data: [
              for (final tx in items)
                [
                  _dateFmt.format(tx.createdAt),
                  tx.weightGrams.toString(),
                  tx.measuredKarat.toString(),
                  _numFmt.format(
                    CurrencyConverter.toDisplay(tx.base22Mru, unit).toDouble(),
                  ),
                  _numFmt.format(
                    CurrencyConverter.toDisplay(tx.totalMru, unit).toDouble(),
                  ),
                ],
            ],
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(
      p.join(dir.path, 'batch_${batch.id}_${DateTime.now().millisecondsSinceEpoch}.pdf'),
    );
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  /// توليد فاتورة شراء ذهب مع تفاصيل تقسيم الدفع بصيغة PDF (FR-CM-02).
  Future<File> generatePurchaseInvoice({
    required String transactionId,
    required String batchName,
    required Decimal weightGrams,
    required Decimal measuredKarat,
    required Decimal base22Mru,
    required Decimal totalMru,
    required Map<String, Decimal> splitsMru,
    required CurrencyUnit unit,
    String? customerName,
    String shopName = 'محل عيار الذهب',
  }) async {
    final theme = await _buildArabicTheme();
    final pdf = pw.Document(theme: theme);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final base22Disp = CurrencyConverter.toDisplay(base22Mru, unit);
    final totalDisp = CurrencyConverter.toDisplay(totalMru, unit);

    const methodLabels = {
      'CASH': 'نقداً (كاش)',
      'BANKILY': 'بنكيلي (Bankily)',
      'MASRVI': 'مصرفي (Masrvi)',
      'SEDAD': 'سداد (Sedad)',
      'CLICK': 'كليك (Click)',
      'DEBT': 'آجل (دين)',
    };

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#121212'),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        shopName,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#D4AF37'),
                        ),
                      ),
                      pw.Text(
                        'فاتورة شراء ذهب — عيار الذهب',
                        style: const pw.TextStyle(
                          fontSize: 11,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        _dateFmt.format(DateTime.now()),
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey300,
                        ),
                      ),
                      pw.Text(
                        '#${transactionId.substring(0, 8).toUpperCase()}',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey300,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text('الدفعة (السبيكة): $batchName'),
            if (customerName != null) pw.Text('العميل / المورد: $customerName'),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#1F1B12')),
              cellAlignment: pw.Alignment.center,
              headers: [
                'الوزن (غرام)',
                'العيار المقاس',
                'سعر عيار 22 ($unitCode)',
                'الإجمالي ($unitCode)',
              ],
              data: [
                [
                  weightGrams.toString(),
                  measuredKarat.toString(),
                  _numFmt.format(base22Disp.toDouble()),
                  _numFmt.format(totalDisp.toDouble()),
                ],
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'تفاصيل الدفع:',
              style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: ['وسيلة الدفع', 'المبلغ ($unitCode)'],
              data: [
                for (final entry in splitsMru.entries)
                  if (entry.value > Decimal.zero)
                    [
                      methodLabels[entry.key] ?? entry.key,
                      _numFmt.format(
                        CurrencyConverter.toDisplay(entry.value, unit)
                            .toDouble(),
                      ),
                    ],
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColor.fromHex('#D4AF37')),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'المبلغ الإجمالي:',
                    style: const pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${_numFmt.format(totalDisp.toDouble())} $unitCode',
                    style: const pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(
      p.join(dir.path, 'invoice_${transactionId.substring(0, 8)}.pdf'),
    );
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  /// مشاركة ملف PDF عبر واتساب أو البريد الإلكتروني أو أي تطبيق آخر (FR-CM-02).
  Future<void> sharePdf(File file, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }
}
