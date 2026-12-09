import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showHistoryDialog(
  BuildContext context,
  GameController controller,
) async {
  if (controller.state.history.isEmpty) return;
  await showDialog<void>(
    context: context,
    builder: (context) => _HistoryDialog(controller: controller),
  );
}

class _HistoryDialog extends StatefulWidget {
  const _HistoryDialog({required this.controller});

  final GameController controller;

  @override
  State<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<_HistoryDialog> {
  int _range = 90;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final points = controller.state.history;
    final shown = points.length > _range
        ? points.sublist(points.length - _range)
        : points;
    final comparison = _comparison(controller);
    final first = shown.first;
    final last = shown.last;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.show_chart, color: Color(0xFF3D5AFE)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Динамика страны')),
          for (final range in const [30, 90, 365])
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: ChoiceChip(
                label: Text('$range дн.'),
                selected: _range == range,
                onSelected: (_) => setState(() => _range = range),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 580),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Последние ${shown.length} дней · '
                'ВВП ${_signedPct(first.gdp, last.gdp)} · '
                'армия ${_signedPct(first.army, last.army)}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 8),
              _ComparisonCard(comparison: comparison),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'ВВП',
                value: (point) => point.gdp,
                suffix: ' млрд',
                color: const Color(0xFF3D5AFE),
                points: shown,
              ),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'Стабильность',
                value: (point) => point.stability,
                suffix: '',
                color: const Color(0xFF1E8E5A),
                points: shown,
                maxOverride: 100,
              ),
              const SizedBox(height: 10),
              _ChartCard(
                title: 'Армия',
                value: (point) => point.army,
                suffix: ' тыс.',
                color: const Color(0xFFB26A00),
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

  _Comparison _comparison(GameController controller) {
    final state = controller.state;
    final player = controller.country;
    final sovereign = state.countries.values
        .where((country) => country.sovereign && !country.collapsed)
        .toList(growable: false);
    final worldAverage = sovereign.isEmpty
        ? 0.0
        : sovereign.fold<double>(0, (sum, c) => sum + c.gdp) / sovereign.length;
    final neighborIds = <String>{};
    for (final region in controller.regionsControlledBy(player.id)) {
      for (final neighborId in region.neighbors) {
        final neighbor = state.regions[neighborId];
        if (neighbor == null || neighbor.controllerId == player.id) continue;
        neighborIds.add(neighbor.controllerId);
      }
    }
    final neighbors = neighborIds
        .map((id) => state.countries[id])
        .whereType<sim.CountryState>()
        .toList(growable: false);
    final neighborAverage = neighbors.isEmpty
        ? 0.0
        : neighbors.fold<double>(0, (sum, c) => sum + c.gdp) / neighbors.length;
    return _Comparison(
      playerGdp: player.gdp,
      worldAverage: worldAverage,
      neighborAverage: neighborAverage,
      neighborCount: neighbors.length,
      rank: controller.playerScore?.rank,
      total: controller.worldRanking.total,
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.comparison});

  final _Comparison comparison;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        children: [
          _ComparisonMetric(
            label: 'Вы',
            value: formatMoney(comparison.playerGdp),
            accent: true,
          ),
          _ComparisonMetric(
            label: 'Среднее по миру',
            value: formatMoney(comparison.worldAverage),
          ),
          _ComparisonMetric(
            label: 'Соседи (${comparison.neighborCount})',
            value: formatMoney(comparison.neighborAverage),
          ),
          if (comparison.rank != null)
            _ComparisonMetric(
              label: 'Место',
              value: '#${comparison.rank} из ${comparison.total}',
            ),
        ],
      ),
    );
  }
}

class _ComparisonMetric extends StatelessWidget {
  const _ComparisonMetric({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.45),
            fontSize: 11,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: accent ? const Color(0xFF3D5AFE) : AppColors.text,
          ),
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
    final delta = values.last - values.first;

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
              const SizedBox(width: 10),
              Text(
                '${delta >= 0 ? '+' : ''}${_format(delta)}',
                style: TextStyle(
                  color: delta >= 0
                      ? const Color(0xFF1E8E5A)
                      : const Color(0xFFC0392B),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _format(safeMax),
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.35),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Text(
                      _format(safeMin),
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.35),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: SizedBox(
                  height: 58,
                  child: CustomPaint(
                    painter: _LinePainter(
                      values: values,
                      minValue: safeMin,
                      maxValue: safeMax,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Comparison {
  const _Comparison({
    required this.playerGdp,
    required this.worldAverage,
    required this.neighborAverage,
    required this.neighborCount,
    required this.rank,
    required this.total,
  });

  final double playerGdp;
  final double worldAverage;
  final double neighborAverage;
  final int neighborCount;
  final int? rank;
  final int total;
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
      ..color = AppColors.text.withValues(alpha: 0.08)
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

String _signedPct(double from, double to) {
  if (from.abs() < 1e-9) return '0%';
  final value = (to - from) / from * 100;
  return '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}%';
}
