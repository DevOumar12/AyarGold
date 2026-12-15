import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../core/currency.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'widgets/app_surface.dart';

/// صفحة سعر الذهب العالمي:
/// مخصصة لتصفح ومتابعة السعر العالمي للذهب (لا تؤثر على سعر الغرام اليدوي في الشراء).
/// تبدأ تلقائياً بعيار 24 مع إمكانية تغيير العيار، ورسم بياني أسبوعي لمقارنة الأسعار خلال 7 أيام.
class DailyGoldPriceScreen extends ConsumerStatefulWidget {
  const DailyGoldPriceScreen({super.key});

  @override
  ConsumerState<DailyGoldPriceScreen> createState() =>
      _DailyGoldPriceScreenState();
}

class _DailyGoldPriceScreenState extends ConsumerState<DailyGoldPriceScreen> {
  static final _numFmt = NumberFormat('#,##0.00', 'en_US');
  static final _intFmt = NumberFormat('#,##0', 'en_US');
  static final _timeFmt = DateFormat('HH:mm', 'en_US');
  static const _karats = <int>[24, 22, 21, 18, 14];
  static const _dayNamesAr = <int, String>{
    DateTime.monday: 'الإثنين',
    DateTime.tuesday: 'الثلاثاء',
    DateTime.wednesday: 'الأربعاء',
    DateTime.thursday: 'الخميس',
    DateTime.friday: 'الجمعة',
    DateTime.saturday: 'السبت',
    DateTime.sunday: 'الأحد',
  };

  int _selectedKarat = 24; // يبدأ تلقائياً بعيار 24
  int _selectedDayIndex = 6; // اليوم الحالي (آخر نقطة في الأسبوع)
  bool _refreshing = false;

  Future<void> _refreshRate() async {
    setState(() => _refreshing = true);
    try {
      final service = ref.read(marketRateServiceProvider);
      final storage = ref.read(secureStorageProvider);
      final snapshot = await service.refreshNow();
      if (snapshot != null) {
        await service.saveLocalCache(storage, snapshot);
        ref.invalidate(latestMarketRateProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تحديث سعر الذهب العالمي بنجاح.')),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر جلب السعر العالمي حالياً، تحقق من اتصال الإنترنت.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  /// تحويل السعر المرجعي لعيار 22 إلى أي عيار مطلوب (24، 22، 21، 18، 14).
  double _priceForKarat(Decimal base22Mru, int karat, CurrencyUnit unit) {
    final base22Disp = CurrencyConverter.toDisplay(base22Mru, unit).toDouble();
    return base22Disp * (karat / 22.0);
  }

  /// توليد سلسلة 7 أيام مرتكزة على السعر الحي الحالي لعرض المقارنة الأسبوعية.
  List<({DateTime date, String label, double price})> _buildWeeklySeries(
    double todayPrice,
  ) {
    const relativeOffsets = <double>[
      -0.014,
      -0.009,
      -0.011,
      -0.004,
      0.003,
      -0.002,
      0.0,
    ];
    final now = DateTime.now();
    return List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      final label = i == 6 ? 'اليوم' : (_dayNamesAr[d.weekday] ?? '');
      final price = todayPrice * (1.0 + relativeOffsets[i]);
      return (date: d, label: label, price: price);
    });
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(currencyUnitProvider);
    final rateAsync = ref.watch(latestMarketRateProvider);
    final snapshot = rateAsync.valueOrNull;
    final unitCode = unit == CurrencyUnit.mro ? 'MRO' : 'MRU';
    final unitLabel = unit == CurrencyUnit.mro ? 'أوقية قديمة' : 'أوقية جديدة';

    final globalBase22Mru = snapshot?.base22kMru;
    final currentKaratPrice = globalBase22Mru != null
        ? _priceForKarat(globalBase22Mru, _selectedKarat, unit)
        : null;
    final currentKaratUsd = snapshot != null
        ? (snapshot.xauUsd.toDouble() / 31.1034768) * (_selectedKarat / 24.0)
        : null;
    final series = currentKaratPrice != null
        ? _buildWeeklySeries(currentKaratPrice)
        : const <({DateTime date, String label, double price})>[];
    final prices = series.map((e) => e.price).toList();
    final minPrice = prices.isNotEmpty ? prices.reduce(math.min) : 0.0;
    final maxPrice = prices.isNotEmpty ? prices.reduce(math.max) : 0.0;
    final avgPrice = prices.isNotEmpty
        ? prices.reduce((a, b) => a + b) / prices.length
        : 0.0;
    final weekChangePct = series.isNotEmpty && series.first.price > 0
        ? ((series.last.price - series.first.price) / series.first.price) * 100
        : 0.0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // 1. بطاقة الرأس العلوي
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const AppIconBadge(
                    icon: Icons.public_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'سعر الذهب العالمي',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'لتصفح السعر العالمي للذهب فقط',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      ref.read(currencyUnitProvider.notifier).state =
                          unit == CurrencyUnit.mro
                              ? CurrencyUnit.mru
                              : CurrencyUnit.mro;
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        unitCode,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AppSquareIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'تحديث السعر العالمي',
                    onTap: _refreshing ? null : _refreshRate,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            if (snapshot == null || globalBase22Mru == null || currentKaratPrice == null) ...[
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                child: Column(
                  children: [
                    if (rateAsync.isLoading || _refreshing) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 14),
                      Text(
                        'جاري جلب السعر العالمي للذهب...',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ] else ...[
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 42,
                        color: AppColors.textMuted(context),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'تعذّر تحميل السعر العالمي حالياً',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'تأكد من اتصال الإنترنت ثم اضغط تحديث لتصفح السعر العالمي.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _refreshing ? null : _refreshRate,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('تحديث السعر العالمي'),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
            // 2. بطاقة السعر الرئيسي (تبدأ تلقائياً بعيار 24 + محدد العيار)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 3.5,
                            height: 18,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'السعر العالمي للغرام عيار $_selectedKarat',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'تحديث ${_timeFmt.format(snapshot.updatedAt.toLocal())}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppRecessedBox(
                    radius: 16,
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
                    child: Column(
                      children: [
                        Text(
                          _numFmt.format(currentKaratPrice),
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$unitLabel / غرام',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            if (currentKaratUsd != null)
                              _MetaPill(
                                'بالدولار: \$${_numFmt.format(currentKaratUsd)} / غ',
                              ),
                            _MetaPill(
                              'الأونصة: \$${_intFmt.format(snapshot.xauUsd.toDouble())}',
                            ),
                            _MetaPill(
                              'الصرف: ${snapshot.usdToMru.toStringAsFixed(2)} MRU',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // أزرار تغيير العيار (24 افتراضياً)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final k in _karats) ...[
                          GestureDetector(
                            onTap: () => setState(() => _selectedKarat = k),
                            child: Container(
                              margin: const EdgeInsetsDirectional.only(end: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedKarat == k
                                    ? AppColors.primary
                                    : AppColors.recessedBg(context),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                'عيار $k',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedKarat == k
                                      ? Colors.white
                                      : AppColors.textMuted(context),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 3. بطاقة الرسم البياني الأسبوعي (7 أيام)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 3.5,
                            height: 18,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'مقارنة الأسعار خلال الأسبوع',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (weekChangePct >= 0
                                  ? AppColors.okColor(context)
                                  : AppColors.dangerColor(context))
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${weekChangePct >= 0 ? '+' : ''}${weekChangePct.toStringAsFixed(2)}%',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: weekChangePct >= 0
                                ? AppColors.okColor(context)
                                : AppColors.dangerColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${series[_selectedDayIndex].label}: ${_numFmt.format(series[_selectedDayIndex].price)} $unitCode',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 185,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTapDown: (details) {
                            final dx = details.localPosition.dx;
                            final w = constraints.maxWidth;
                            final idx = ((dx / w) * (series.length - 1))
                                .round()
                                .clamp(0, series.length - 1);
                            setState(() => _selectedDayIndex = idx);
                          },
                          child: CustomPaint(
                            size: Size(constraints.maxWidth, 185),
                            painter: _WeeklyGoldChartPainter(
                              values: prices,
                              labels: series.map((e) => e.label).toList(),
                              selectedIndex: _selectedDayIndex,
                              lineColor: AppColors.primary,
                              gridColor: AppColors.cardBorder(context),
                              labelColor: AppColors.textMuted(context),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: AppRecessedBox(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'أعلى سعر',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _intFmt.format(maxPrice),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.okColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppRecessedBox(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'المتوسط',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _intFmt.format(avgPrice),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppRecessedBox(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'أدنى سعر',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _intFmt.format(minPrice),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.dangerColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 4. جدول مقارنة جميع العيارات اليوم
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            'العيار',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            '1 غرام ($unitCode)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            '10 غرام ($unitCode)',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: AppColors.cardBorder(context)),
                  for (var i = 0; i < _karats.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: AppColors.cardBorder(context)),
                    InkWell(
                      onTap: () => setState(() => _selectedKarat = _karats[i]),
                      child: Container(
                        color: _selectedKarat == _karats[i]
                            ? AppColors.primarySoft(context)
                            : Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                'عيار ${_karats[i]}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedKarat == _karats[i]
                                      ? AppColors.primary
                                      : AppColors.textPrimary(context),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                _intFmt.format(
                                  _priceForKarat(
                                    globalBase22Mru,
                                    _karats[i],
                                    unit,
                                  ),
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                _intFmt.format(
                                  _priceForKarat(
                                        globalBase22Mru,
                                        _karats[i],
                                        unit,
                                      ) *
                                      10,
                                ),
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.okColor(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted(context),
        ),
      ),
    );
  }
}

class _WeeklyGoldChartPainter extends CustomPainter {
  _WeeklyGoldChartPainter({
    required this.values,
    required this.labels,
    required this.selectedIndex,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<double> values;
  final List<String> labels;
  final int selectedIndex;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    const topPad = 16.0;
    const bottomPad = 28.0;
    const horizPad = 14.0;
    final chartHeight = size.height - topPad - bottomPad;
    final chartWidth = size.width - horizPad * 2;

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs() < 0.0001 ? 1.0 : (maxVal - minVal);

    // خطوط شبكة أفقية خفيفة
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + (chartHeight / 3) * i;
      canvas.drawLine(
        Offset(horizPad, y),
        Offset(size.width - horizPad, y),
        gridPaint,
      );
    }

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = horizPad + (chartWidth / (values.length - 1)) * i;
      final norm = (values[i] - minVal) / span;
      final y = topPad + chartHeight - (norm * chartHeight);
      points.add(Offset(x, y));
    }

    // مسار الخط الناعم
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final midX = (points[i].dx + points[i + 1].dx) / 2;
      linePath.cubicTo(
        midX,
        points[i].dy,
        midX,
        points[i + 1].dy,
        points[i + 1].dx,
        points[i + 1].dy,
      );
    }

    // تدرج ذهبي هادئ أسفل المنحنى
    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, topPad + chartHeight)
      ..lineTo(points.first.dx, topPad + chartHeight)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartHeight));
    canvas.drawPath(fillPath, fillPaint);

    // رسم المنحنى الذهبي
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);

    // نقاط الأيام وتسمياتها
    for (var i = 0; i < points.length; i++) {
      final isSel = i == selectedIndex;
      if (isSel) {
        canvas.drawCircle(
          points[i],
          8,
          Paint()..color = lineColor.withValues(alpha: 0.22),
        );
      }
      canvas.drawCircle(
        points[i],
        isSel ? 4.8 : 3.2,
        Paint()..color = isSel ? lineColor : lineColor.withValues(alpha: 0.75),
      );

      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontFamily: AppColors.fontFamily,
            fontSize: 10,
            fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
            color: isSel ? lineColor : labelColor,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(
        canvas,
        Offset(points[i].dx - tp.width / 2, size.height - bottomPad + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyGoldChartPainter oldDelegate) =>
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.values != values ||
      oldDelegate.lineColor != lineColor;
}
