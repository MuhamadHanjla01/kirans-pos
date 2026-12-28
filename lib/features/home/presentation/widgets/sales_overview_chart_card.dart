import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/models/pos_models.dart';
import '../../../../core/theme/pos_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class SalesOverviewChartCard extends StatefulWidget {
  const SalesOverviewChartCard({
    super.key,
    required this.series,
    required this.selectedPeriod,
    required this.onPeriodChanged,
  });

  final ChartSeries series;
  final SalesPeriod selectedPeriod;
  final ValueChanged<SalesPeriod> onPeriodChanged;

  @override
  State<SalesOverviewChartCard> createState() => _SalesOverviewChartCardState();
}

class _SalesOverviewChartCardState extends State<SalesOverviewChartCard> {
  int? _activePointIndex;

  @override
  void didUpdateWidget(covariant SalesOverviewChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPeriod != widget.selectedPeriod) {
      _activePointIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final highlightedIndex = _activePointIndex ?? (widget.series.points.length - 1);

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sales Overview',
                  style: PosTypography.title(context, size: 16.5),
                ),
              ),
              _PeriodToggle(
                selected: widget.selectedPeriod,
                onChanged: widget.onPeriodChanged,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 172,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) => _selectNearestPoint(
                    details.localPosition.dx,
                    constraints.maxWidth,
                  ),
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(widget.selectedPeriod),
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, _) {
                      return CustomPaint(
                        painter: _SalesBezierChartPainter(
                          series: widget.series,
                          progress: progress,
                          highlightedIndex: highlightedIndex,
                          palette: p,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _selectNearestPoint(double tapX, double width) {
    const leftPad = 42.0;
    const rightPad = 24.0;
    final chartWidth = width - leftPad - rightPad;
    final count = widget.series.points.length;
    if (count < 2 || chartWidth <= 0) return;

    var nearest = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < count; i++) {
      final px = leftPad + (chartWidth * i / (count - 1));
      final dist = (tapX - px).abs();
      if (dist < bestDistance) {
        bestDistance = dist;
        nearest = i;
      }
    }
    setState(() => _activePointIndex = nearest);
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({
    required this.selected,
    required this.onChanged,
  });

  final SalesPeriod selected;
  final ValueChanged<SalesPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.pillTrack,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: SalesPeriod.values.map((period) {
          final isActive = period == selected;
          return GestureDetector(
            onTap: () => onChanged(period),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
              decoration: BoxDecoration(
                color: isActive ? p.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: p.primary.withValues(alpha: 0.28),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                period.label,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  color: isActive ? p.activePillTextColor : p.textSecondary,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SalesBezierChartPainter extends CustomPainter {
  _SalesBezierChartPainter({
    required this.series,
    required this.progress,
    required this.highlightedIndex,
    required this.palette,
  });

  final ChartSeries series;
  final double progress;
  final int highlightedIndex;
  final PosThemePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 24.0;
    const topPad = 28.0;
    const bottomPad = 30.0;

    final chartRect = Rect.fromLTRB(
      leftPad,
      topPad,
      size.width - rightPad,
      size.height - bottomPad,
    );

    if (chartRect.width <= 0 || chartRect.height <= 0 || series.points.isEmpty) {
      return;
    }

    final gridPaint = Paint()
      ..color = palette.divider
      ..strokeWidth = 1.0;

    for (final tick in series.yTicks) {
      final ratio = series.maxValue == 0 ? 0.0 : tick / series.maxValue;
      final y = chartRect.bottom - (chartRect.height * ratio);

      _drawDashedLine(
        canvas,
        Offset(chartRect.left - 2, y),
        Offset(chartRect.right + 8, y),
        gridPaint,
      );

      final label = CurrencyFormatter.compactInr(tick);
      final tp = _layoutText(
        label,
        TextStyle(
          fontSize: 11.2,
          fontWeight: FontWeight.w500,
          color: palette.textTertiary,
          fontFeatures: PosTypography.tabular,
        ),
      );
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final points = <Offset>[];
    final count = series.points.length;
    for (var i = 0; i < count; i++) {
      final pt = series.points[i];
      final x = count == 1
          ? chartRect.center.dx
          : chartRect.left + (chartRect.width * i / (count - 1));
      final normalized = (pt.value / series.maxValue).clamp(0.0, 1.0);
      final y = chartRect.bottom - (chartRect.height * normalized * progress);
      points.add(Offset(x, y));
    }

    final curvePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      curvePath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(curvePath)
      ..lineTo(points.last.dx, chartRect.bottom)
      ..lineTo(points.first.dx, chartRect.bottom)
      ..close();

    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, chartRect.top),
        Offset(0, chartRect.bottom),
        [
          palette.chartLine.withValues(alpha: (palette.isDark ? 0.30 : 0.24) * progress),
          palette.chartLine.withValues(alpha: 0.015),
        ],
      );
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(chartRect.left, 0),
        Offset(chartRect.right, 0),
        [
          palette.chartLineStart,
          palette.chartLine,
          palette.chartLineEnd,
        ],
        const [0.0, 0.55, 1.0],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(curvePath, strokePaint);

    for (var i = 0; i < count; i++) {
      final center = points[i];
      final isHighlighted = i == highlightedIndex;

      if (isHighlighted) {
        final haloPaint = Paint()
          ..color = palette.chartLine.withValues(alpha: 0.20 * progress);
        canvas.drawCircle(center, 11, haloPaint);
      }

      canvas.drawCircle(
        center,
        isHighlighted ? 6.2 : 5.4,
        Paint()..color = palette.surface,
      );
      canvas.drawCircle(
        center,
        isHighlighted ? 6.2 : 5.4,
        Paint()
          ..color = isHighlighted ? palette.chartLine : palette.chartLineStart
          ..style = PaintingStyle.stroke
          ..strokeWidth = isHighlighted ? 2.8 : 2.4,
      );

      final valueText = CurrencyFormatter.compactInr(series.points[i].value);
      final valueStyle = TextStyle(
        fontSize: 11.4,
        fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w700,
        color: isHighlighted
            ? (palette.isDark ? palette.primaryBright : palette.primary)
            : palette.textPrimary.withValues(alpha: 0.90),
        fontFeatures: PosTypography.tabular,
      );
      final valuePainter = _layoutText(valueText, valueStyle);
      final labelY =
          (center.dy - valuePainter.height - 13).clamp(0.0, chartRect.bottom);
      final labelX = (center.dx - valuePainter.width / 2)
          .clamp(chartRect.left - 8, size.width - valuePainter.width);

      if (isHighlighted) {
        final pillRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            labelX - 6,
            labelY - 2,
            valuePainter.width + 12,
            valuePainter.height + 4,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(
          pillRect,
          Paint()
            ..color = palette.accentSoft.withValues(alpha: 0.9 * progress),
        );
      }

      canvas.saveLayer(
        Rect.fromLTWH(
          labelX - 8,
          labelY - 4,
          valuePainter.width + 16,
          valuePainter.height + 8,
        ),
        Paint()..color = Colors.white.withValues(alpha: progress),
      );
      valuePainter.paint(canvas, Offset(labelX, labelY));
      canvas.restore();

      final xLabelPainter = _layoutText(
        series.points[i].label,
        TextStyle(
          fontSize: 11.8,
          fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w500,
          color: isHighlighted ? palette.textPrimary : palette.textSecondary,
        ),
      );
      xLabelPainter.paint(
        canvas,
        Offset(center.dx - xLabelPainter.width / 2, chartRect.bottom + 12),
      );
    }
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    var x = start.dx;
    while (x < end.dx) {
      final segmentEnd = (x + dashWidth).clamp(start.dx, end.dx);
      canvas.drawLine(Offset(x, start.dy), Offset(segmentEnd, start.dy), paint);
      x += dashWidth + dashSpace;
    }
  }

  TextPainter _layoutText(String text, TextStyle style) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  @override
  bool shouldRepaint(covariant _SalesBezierChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.series != series ||
        oldDelegate.highlightedIndex != highlightedIndex ||
        oldDelegate.palette != palette;
  }
}
