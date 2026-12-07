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
import '../../domain/gold_calculator.dart';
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

  /// توليد تقرير سبيكة احترافي بصيغة PDF مع بيانات المحل وصاحب المحل والترتيب من الأقدم للأحدث والمجموع في الأسفل.
  Future<File> generateBatchReport({
    required GoldBatche batch,
    required List<GoldTransaction> items,
    required Decimal totalWeight,
    required Decimal weightedKarat,
    required Decimal totalCostMru,
    required CurrencyUnit unit,
    String shopName = 'محل عيار الذهب',
    String? ownerName,
    String? shopPhone,
    String? shopAddress,
    String? shopEmail,
    String? logoPath,
    Directory? outputDir,
  }) async {
    final theme = await _buildArabicTheme();
    final pdf = pw.Document(theme: theme);
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';
    final costDisp = CurrencyConverter.toDisplay(totalCostMru, unit);
    final saleDisp = batch.salePriceMru != null
        ? CurrencyConverter.toDisplay(batch.salePriceMru!, unit)
        : null;
    final profitDisp = batch.salePriceMru != null
        ? CurrencyConverter.toDisplay(batch.salePriceMru! - totalCostMru, unit)
        : null;

    // ترتيب العمليات من الأقدم إلى الأحدث
    final sortedItems = List<GoldTransaction>.of(items)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final cleanShop =
        shopName.trim().isNotEmpty ? shopName.trim() : 'محل عيار الذهب';
    final cleanOwner = ownerName?.trim() ?? '';
    final cleanPhone = shopPhone?.trim() ?? '';
    final cleanAddress = shopAddress?.trim() ?? '';
    final cleanEmail = shopEmail?.trim() ?? '';

    pw.ImageProvider? logoImage;
    if (logoPath != null && logoPath.trim().isNotEmpty) {
      try {
        final f = File(logoPath);
        if (await f.exists()) {
          logoImage = pw.MemoryImage(await f.readAsBytes());
        }
      } catch (_) {
        logoImage = null;
      }
    }

    // ألوان الهوية الذهبية الفاخرة
    final gold = PdfColor.fromHex('#C89B1E');
    final goldBright = PdfColor.fromHex('#E5B93B');
    final goldSoftBg = PdfColor.fromHex('#FBF6E8');
    final goldBorder = PdfColor.fromHex('#E3CD8B');
    final charcoal = PdfColor.fromHex('#181A20');
    final charcoalSoft = PdfColor.fromHex('#252932');
    final inkDark = PdfColor.fromHex('#1E232C');
    final inkMuted = PdfColor.fromHex('#64748B');
    final rowStripe = PdfColor.fromHex('#F8FAFC');
    final borderLight = PdfColor.fromHex('#E2E8F0');
    final okGreen = PdfColor.fromHex('#15803D');
    final dangerRed = PdfColor.fromHex('#B91C1C');

    final isClosed = batch.status == 'CLOSED';
    final statusLabel = isClosed ? 'مغلقة / مباعة' : 'مفتوحة';
    final rowDateFmt = DateFormat('dd/MM/yyyy HH:mm', 'en_US');
    final nowStr = rowDateFmt.format(DateTime.now());

    pw.Widget headerCell(String text, {pw.Alignment align = pw.Alignment.center}) {
      return pw.Container(
        alignment: align,
        padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      );
    }

    pw.Widget dataCell(
      String text, {
      bool bold = false,
      PdfColor? color,
      pw.TextDirection? dir,
    }) {
      return pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          textDirection: dir,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? inkDark,
          ),
        ),
      );
    }

    pw.Widget totalCell(
      String text, {
      PdfColor? color,
      pw.TextDirection? dir,
    }) {
      return pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          textDirection: dir,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: color ?? inkDark,
          ),
        ),
      );
    }

    pw.Widget infoPill(String label, String value) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: pw.BoxDecoration(
            color: rowStripe,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: borderLight, width: 0.7),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(fontSize: 8, color: inkMuted),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: inkDark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    pw.Widget summaryMetric(
      String label,
      String value, {
      PdfColor? valueColor,
      bool highlight = false,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: pw.BoxDecoration(
            color: highlight ? goldSoftBg : PdfColors.white,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(
              color: highlight ? goldBorder : borderLight,
              width: highlight ? 1.1 : 0.8,
            ),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(fontSize: 8.5, color: inkMuted),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                value,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: highlight ? 12.5 : 11,
                  fontWeight: pw.FontWeight.bold,
                  color: valueColor ?? inkDark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 30),
        textDirection: pw.TextDirection.rtl,
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: goldBorder, width: 0.8)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '$cleanShop — تقرير معتمد عبر تطبيق عيار الذهب',
                style: pw.TextStyle(fontSize: 8, color: inkMuted),
              ),
              pw.Text(
                'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}  •  $nowStr',
                style: pw.TextStyle(fontSize: 8, color: inkMuted),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          // 1. الرأس الاحترافي ببيانات المحل وصاحب المحل
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: charcoal,
              borderRadius: pw.BorderRadius.circular(12),
              border: pw.Border.all(color: gold, width: 1.5),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                // يمين (بداية RTL): شعار واسم المحل وعنوان السبيكة
                pw.Expanded(
                  flex: 6,
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      if (logoImage != null) ...[
                        pw.Container(
                          width: 46,
                          height: 46,
                          decoration: pw.BoxDecoration(
                            shape: pw.BoxShape.circle,
                            border: pw.Border.all(color: goldBright, width: 1.5),
                          ),
                          child: pw.ClipOval(
                            child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                          ),
                        ),
                        pw.SizedBox(width: 12),
                      ] else ...[
                        pw.Container(
                          width: 42,
                          height: 42,
                          alignment: pw.Alignment.center,
                          decoration: pw.BoxDecoration(
                            color: charcoalSoft,
                            borderRadius: pw.BorderRadius.circular(10),
                            border: pw.Border.all(color: gold, width: 1.2),
                          ),
                          child: pw.Text(
                            'عيار',
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: goldBright,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 12),
                      ],
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              cleanShop,
                              style: pw.TextStyle(
                                fontSize: 18,
                                fontWeight: pw.FontWeight.bold,
                                color: goldBright,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'تقرير السبيكة: ${batch.name}',
                              style: const pw.TextStyle(
                                fontSize: 12,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: pw.BoxDecoration(
                                color: charcoalSoft,
                                borderRadius: pw.BorderRadius.circular(20),
                                border: pw.Border.all(color: gold, width: 0.7),
                              ),
                              child: pw.Text(
                                'الحالة: $statusLabel',
                                style: pw.TextStyle(
                                  fontSize: 8.5,
                                  color: goldBright,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(width: 14),

                // يسار (نهاية RTL): بيانات صاحب المحل والتواصل وتاريخ الإصدار
                pw.Expanded(
                  flex: 5,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: charcoalSoft,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'بيانات صاحب المحل',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: goldBright,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        if (cleanOwner.isNotEmpty)
                          pw.Text(
                            'الاسم: $cleanOwner',
                            style: const pw.TextStyle(
                              fontSize: 8.8,
                              color: PdfColors.white,
                            ),
                          ),
                        if (cleanPhone.isNotEmpty)
                          pw.Text(
                            'الهاتف: $cleanPhone',
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.grey300,
                            ),
                          ),
                        if (cleanAddress.isNotEmpty)
                          pw.Text(
                            'العنوان: $cleanAddress',
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.grey300,
                            ),
                          ),
                        if (cleanEmail.isNotEmpty)
                          pw.Text(
                            'البريد: $cleanEmail',
                            style: const pw.TextStyle(
                              fontSize: 8.2,
                              color: PdfColors.grey300,
                            ),
                          ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'تاريخ الإصدار: $nowStr',
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: PdfColors.grey400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 12),

          // 2. شريط معلومات السبيكة
          pw.Row(
            children: [
              infoPill('اسم السبيكة', batch.name),
              pw.SizedBox(width: 8),
              infoPill('عدد العمليات', '${sortedItems.length} عملية'),
              pw.SizedBox(width: 8),
              infoPill('العملة المعتمدة', '$unitLabel ($unitCode)'),
              pw.SizedBox(width: 8),
              infoPill('الترتيب', 'من الأقدم إلى الأحدث'),
            ],
          ),

          pw.SizedBox(height: 14),

          // 3. عنوان جدول العمليات
          pw.Row(
            children: [
              pw.Container(
                width: 4,
                height: 15,
                decoration: pw.BoxDecoration(
                  color: gold,
                  borderRadius: pw.BorderRadius.circular(2),
                ),
              ),
              pw.SizedBox(width: 7),
              pw.Text(
                'جدول عمليات الشراء',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: inkDark,
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 8),

          // 4. جدول العمليات (أعمدة RTL من اليمين إلى اليسار: التاريخ | الوزن | العيار | سعر العيار | المجموع)
          // ملاحظة: pw.Table يرتّب الأطفال بصرياً من اليسار إلى اليمين، لذلك نضعها عكسياً ليقرأها المستخدم العربي من اليمين إلى اليسار.
          if (sortedItems.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                color: rowStripe,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: borderLight),
              ),
              child: pw.Text(
                'لا توجد عمليات شراء مسجلة في هذه السبيكة حتى الآن.',
                style: pw.TextStyle(fontSize: 10, color: inkMuted),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: borderLight, width: 0.6),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.3), // المجموع (يسار)
                1: pw.FlexColumnWidth(1.9), // سعر العيار
                2: pw.FlexColumnWidth(1.3), // العيار
                3: pw.FlexColumnWidth(1.4), // الوزن (غ)
                4: pw.FlexColumnWidth(2.4), // التاريخ (يمين - الخلية الأولى)
              },
              children: [
                // رأس الجدول
                pw.TableRow(
                  repeat: true,
                  decoration: pw.BoxDecoration(color: charcoal),
                  children: [
                    headerCell('المجموع ($unitCode)'),
                    headerCell('سعر العيار'),
                    headerCell('العيار'),
                    headerCell('الوزن (غ)'),
                    headerCell('التاريخ'),
                  ],
                ),
                // صفوف العمليات من الأقدم إلى الأحدث
                for (var i = 0; i < sortedItems.length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i.isOdd ? rowStripe : PdfColors.white,
                    ),
                    children: [
                      dataCell(
                        _numFmt.format(
                          CurrencyConverter.toDisplay(
                            sortedItems[i].totalMru,
                            unit,
                          ).toDouble(),
                        ),
                        bold: true,
                        dir: pw.TextDirection.ltr,
                      ),
                      dataCell(
                        _numFmt.format(
                          CurrencyConverter.toDisplay(
                            GoldCalculator.total(
                              weightGrams: Decimal.one,
                              karat: sortedItems[i].measuredKarat,
                              base22Price: sortedItems[i].base22Mru,
                            ),
                            unit,
                          ).toDouble(),
                        ),
                        dir: pw.TextDirection.ltr,
                      ),
                      dataCell(
                        sortedItems[i].measuredKarat.toString(),
                        bold: true,
                        color: gold,
                        dir: pw.TextDirection.ltr,
                      ),
                      dataCell(
                        sortedItems[i].weightGrams.toString(),
                        bold: true,
                        dir: pw.TextDirection.ltr,
                      ),
                      dataCell(
                        rowDateFmt.format(sortedItems[i].createdAt),
                        color: inkMuted,
                        dir: pw.TextDirection.ltr,
                      ),
                    ],
                  ),
                // صف المجموع في أسفل الجدول
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: goldSoftBg,
                    border: pw.Border(
                      top: pw.BorderSide(color: gold, width: 1.4),
                    ),
                  ),
                  children: [
                    totalCell(
                      _numFmt.format(costDisp.toDouble()),
                      color: inkDark,
                      dir: pw.TextDirection.ltr,
                    ),
                    totalCell('—', color: inkMuted),
                    totalCell(
                      weightedKarat.toStringAsFixed(2),
                      color: gold,
                      dir: pw.TextDirection.ltr,
                    ),
                    totalCell(
                      '${totalWeight.toStringAsFixed(2)} غ',
                      color: inkDark,
                    ),
                    totalCell('المجموع (${sortedItems.length})', color: inkDark),
                  ],
                ),
              ],
            ),

          pw.SizedBox(height: 16),

          // 5. بطاقة الملخص والمجموع النهائي في الأسفل
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: rowStripe,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: goldBorder, width: 1.1),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  children: [
                    pw.Container(
                      width: 3.5,
                      height: 14,
                      decoration: pw.BoxDecoration(
                        color: gold,
                        borderRadius: pw.BorderRadius.circular(2),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    pw.Text(
                      'ملخص السبيكة والمجموع الإجمالي',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: inkDark,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),
                pw.Row(
                  children: [
                    summaryMetric(
                      'إجمالي الوزن',
                      '${totalWeight.toStringAsFixed(2)} غ',
                    ),
                    pw.SizedBox(width: 8),
                    summaryMetric(
                      'العيار المتوسط الموزون',
                      weightedKarat.toStringAsFixed(4),
                      valueColor: gold,
                    ),
                    pw.SizedBox(width: 8),
                    summaryMetric(
                      'المجموع الإجمالي ($unitCode)',
                      '${_numFmt.format(costDisp.toDouble())} $unitCode',
                      valueColor: inkDark,
                      highlight: true,
                    ),
                  ],
                ),
                if (saleDisp != null && profitDisp != null) ...[
                  pw.SizedBox(height: 8),
                  pw.Row(
                    children: [
                      summaryMetric(
                        'سعر بيع السبيكة ($unitCode)',
                        '${_numFmt.format(saleDisp.toDouble())} $unitCode',
                      ),
                      pw.SizedBox(width: 8),
                      summaryMetric(
                        profitDisp >= Decimal.zero
                            ? 'صافي الربح ($unitCode)'
                            : 'صافي الخسارة ($unitCode)',
                        '${profitDisp >= Decimal.zero ? '+' : ''}${_numFmt.format(profitDisp.toDouble())} $unitCode',
                        valueColor:
                            profitDisp >= Decimal.zero ? okGreen : dangerRed,
                        highlight: true,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          pw.SizedBox(height: 22),

          // 6. خانة التوقيع والختم في أسفل التقرير
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    cleanOwner.isNotEmpty
                        ? 'توقيع صاحب المحل ($cleanOwner)'
                        : 'توقيع صاحب المحل',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: inkMuted,
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 140, height: 0.8, color: inkMuted),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'ختم المحل',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: inkMuted,
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 120, height: 0.8, color: inkMuted),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final dir = outputDir ?? await getTemporaryDirectory();
    final file = File(
      p.join(
        dir.path,
        'bullion_report_${DateTime.now().millisecondsSinceEpoch}.pdf',
      ),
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
    final karatPriceMru = GoldCalculator.total(
      weightGrams: Decimal.one,
      karat: measuredKarat,
      base22Price: base22Mru,
    );
    final karatPriceDisp = CurrencyConverter.toDisplay(karatPriceMru, unit);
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
                'سعر العيار ($unitCode)',
                'الإجمالي ($unitCode)',
              ],
              data: [
                [
                  weightGrams.toString(),
                  measuredKarat.toString(),
                  _numFmt.format(karatPriceDisp.toDouble()),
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
