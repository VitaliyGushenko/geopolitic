import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'map_data.dart';
import 'map_painter.dart';

/// Анимированная стрелка атаки или передислокации.
class WarArrowPainter extends CustomPainter {
  const WarArrowPainter({
    required this.data,
    required this.sourceRegionId,
    required this.targetRegionId,
    required this.color,
    required this.cameraScale,
    required this.phase,
    required this.animated,
  });

  final WorldMapData data;
  final String? sourceRegionId;
  final String? targetRegionId;
  final ui.Color color;
  final double cameraScale;
  final double phase;
  final bool animated;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    final source = sourceRegionId == null
        ? null
        : data.regionsById[sourceRegionId];
    final target = targetRegionId == null
        ? null
        : data.regionsById[targetRegionId];
    if (source == null || target == null) return;

    // Слой живёт в координатах карты 0..2048, а центроиды регионов
    // нормализованы в 0..1. Без масштабирования стрелка рисовалась бы
    // в левом верхнем углу и была почти невидима.
    final side = size.shortestSide;
    final start = source.centroid * side;
    final end = target.centroid * side;
    final delta = end - start;
    final length = delta.distance;
    if (length <= 0) return;

    final unit = delta / length;
    final perp = ui.Offset(-unit.dy, unit.dx);
    final strokeWidth = (3.0 / cameraScale).clamp(0.00002, 0.03);
    final head = (14.0 / cameraScale).clamp(0.006, 0.07);

    final linePaint = ui.Paint()
      ..color = color
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = ui.StrokeCap.round;

    if (animated) {
      final dash = (11.0 / cameraScale).clamp(0.002, 0.08);
      final gap = (8.0 / cameraScale).clamp(0.0015, 0.06);
      var distance = phase * (dash + gap);
      while (distance < length) {
        final from = start + unit * distance;
        final to = start + unit * math.min(distance + dash, length);
        canvas.drawLine(from, to, linePaint);
        distance += dash + gap;
      }
    } else {
      canvas.drawLine(start, end - unit * head * 0.9, linePaint);
    }

    final headPath = ui.Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(
        (end - unit * head + perp * head * 0.55).dx,
        (end - unit * head + perp * head * 0.55).dy,
      )
      ..lineTo(
        (end - unit * head - perp * head * 0.55).dx,
        (end - unit * head - perp * head * 0.55).dy,
      )
      ..close();
    canvas.drawPath(
      headPath,
      ui.Paint()
        ..color = color
        ..style = ui.PaintingStyle.fill,
    );

    if (animated) {
      final dot = start + unit * (phase * length);
      canvas.drawCircle(
        dot,
        (4.0 / cameraScale).clamp(0.001, 0.03),
        ui.Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WarArrowPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.sourceRegionId != sourceRegionId ||
        oldDelegate.targetRegionId != targetRegionId ||
        oldDelegate.color != color ||
        oldDelegate.cameraScale != cameraScale ||
        oldDelegate.phase != phase ||
        oldDelegate.animated != animated;
  }
}

/// Краткая подсветка регионов, у которых сменился владелец.
class TerritoryChangePainter extends CustomPainter {
  const TerritoryChangePainter({
    required this.data,
    required this.changedOwners,
    required this.colors,
    required this.progress,
    required this.cameraScale,
  });

  final WorldMapData data;

  /// regionId -> старый владелец.
  final Map<String, String> changedOwners;
  final MapColors colors;
  final double progress;
  final double cameraScale;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    if (changedOwners.isEmpty || progress >= 1) return;
    final fade = (1 - progress).clamp(0.0, 1.0);
    final outline = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (2.5 / cameraScale).clamp(0.00001, 0.05)
      ..color = const ui.Color(0xFFFFD166).withAlpha((210 * fade).round());

    for (final entry in changedOwners.entries) {
      final region = data.regionsById[entry.key];
      if (region == null) continue;
      final oldColor = colors.forCountry(entry.value);
      canvas.drawPath(
        region.path,
        ui.Paint()..color = oldColor.withAlpha((190 * fade).round()),
      );
      canvas.drawPath(region.path, outline);
    }
  }

  @override
  bool shouldRepaint(covariant TerritoryChangePainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.colors != colors ||
        oldDelegate.progress != progress ||
        oldDelegate.cameraScale != cameraScale ||
        !mapEquals(oldDelegate.changedOwners, changedOwners);
  }
}
