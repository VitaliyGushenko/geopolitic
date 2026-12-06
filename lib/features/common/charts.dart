import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';

/// Один ряд данных для линейного графика.
class ChartSeries {
  const ChartSeries({
    required this.label,
    required this.color,
    required this.values,
  });

  final String label;
  final Color color;
  final List<double> values;
}

/// Компактная карточка с линейным графиком и легендой.
class LineChartCard extends StatelessWidget {
  const LineChartCard({
    super.key,
    required this.title,
    required this.series,
    required this.format,
    this.minOverride,
    this.maxOverride,
    this.height = 64,
  });

  final String title;
  final List<ChartSeries> series;
  final String Function(double value) format;
  final double? minOverride;
  final double? maxOverride;
  final double height;

  @override
  Widget build(BuildContext context) {
    final nonEmpty = series.where((item) => item.values.isNotEmpty).toList();
    if (nonEmpty.isEmpty) {
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              'Нет данных',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.4),
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    }

    final allValues = [for (final item in nonEmpty) ...item.values];
    final dataMin = allValues.reduce(math.min);
    final dataMax = allValues.reduce(math.max);
    final minValue = minOverride ?? dataMin;
    final maxValue = maxOverride ?? dataMax;
    final safeMax = maxValue <= minValue ? minValue + 1 : maxValue;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final item in nonEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: item.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${item.label}: ${format(item.values.last)}',
                      style: TextStyle(
                        color: item.color,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _MultiLinePainter(
                series: nonEmpty,
                minValue: minValue,
                maxValue: safeMax,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MultiLinePainter extends CustomPainter {
  const _MultiLinePainter({
    required this.series,
    required this.minValue,
    required this.maxValue,
  });

  final List<ChartSeries> series;
  final double minValue;
  final double maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.text.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i += 1) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final range = math.max(0.0001, maxValue - minValue);
    for (var index = 0; index < series.length; index += 1) {
      final item = series[index];
      if (item.values.length < 2) continue;
      final line = ui.Path();
      for (var i = 0; i < item.values.length; i += 1) {
        final x = size.width * i / (item.values.length - 1);
        final y =
            size.height *
            (1 - (item.values[i] - minValue) / range)
                .clamp(0.0, 1.0)
                .toDouble();
        if (i == 0) {
          line.moveTo(x, y);
        } else {
          line.lineTo(x, y);
        }
      }
      if (index == 0) {
        final fill = ui.Path.from(line)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(
          fill,
          Paint()..color = item.color.withValues(alpha: 0.10),
        );
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = item.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MultiLinePainter oldDelegate) {
    if (oldDelegate.minValue != minValue ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.series.length != series.length) {
      return true;
    }
    for (var index = 0; index < series.length; index += 1) {
      final a = series[index];
      final b = oldDelegate.series[index];
      if (a.color != b.color || a.values.length != b.values.length) {
        return true;
      }
      for (var i = 0; i < a.values.length; i += 1) {
        if (a.values[i] != b.values[i]) return true;
      }
    }
    return false;
  }
}
