import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

Future<void> showHistoryDialog(
  BuildContext context,
  GameController controller,
) async {
  final points = controller.state.history;
  if (points.isEmpty) return;
  await showDialog<void>(
    context: context,
    builder: (context) => _HistoryDialog(points: points),
  );
}

class _HistoryDialog extends StatelessWidget {
  const _HistoryDialog({required this.points});

  final List<sim.HistoryPoint> points;

  @override
  Widget build(BuildContext context) {
    final shown = points.length > 365
        ? points.sublist(points.length - 365)
        : points;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.show_chart, color: Color(0xFF9DB8FF)),
          SizedBox(width: 10),
          Text('Динамика страны'),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Последние ${shown.length} дней',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              _ChartCard(
                title: 'ВВП',
                value: (point) => point.gdp,
                suffix: ' млрд',
                color: const Color(0xFF9DB8FF),
                points: shown,
              ),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'Стабильность',
                value: (point) => point.stability,
                suffix: '',
                color: const Color(0xFF9FE3B0),
                points: shown,
                maxOverride: 100,
              ),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'Армия',
                value: (point) => point.army,
                suffix: ' тыс.',
                color: const Color(0xFFFFD166),
                points: shown,
              ),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'Казна',
                value: (point) => point.treasury,
                suffix: ' млрд',
                color: const Color(0xFFC7A8FF),
                points: shown,
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.value,
    required this.suffix,
    required this.color,
    required this.points,
    this.maxOverride,
  });

  final String title;
  final double Function(sim.HistoryPoint point) value;
  final String suffix;
  final Color color;
  final List<sim.HistoryPoint> points;
  final double? maxOverride;

  @override
  Widget build(BuildContext context) {
    final values = points.map(value).toList(growable: false);
    final minValue = values.reduce(math.min);
    final maxValue = maxOverride ?? values.reduce(math.max);
    final safeMax = maxValue <= minValue ? minValue + 1 : maxValue;
    final safeMin = maxOverride == null ? minValue : 0.0;
    final current = values.last;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                '${_format(current)}$suffix',
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 54,
            width: double.infinity,
            child: CustomPaint(
              painter: _LinePainter(
                values: values,
                minValue: safeMin,
                maxValue: safeMax,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.minValue,
    required this.maxValue,
    required this.color,
  });

  final List<double> values;
  final double minValue;
  final double maxValue;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i += 1) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final range = math.max(0.0001, maxValue - minValue);
    final line = ui.Path();
    for (var i = 0; i < values.length; i += 1) {
      final x = size.width * i / (values.length - 1);
      final y = size.height * (1 - (values[i] - minValue) / range);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final fill = ui.Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.minValue != minValue ||
      oldDelegate.maxValue != maxValue ||
      oldDelegate.color != color;
}

String _format(double value) {
  if (value.abs() >= 1000) return value.toStringAsFixed(0);
  if (value.abs() >= 10) return value.toStringAsFixed(1);
  return value.toStringAsFixed(2);
}
