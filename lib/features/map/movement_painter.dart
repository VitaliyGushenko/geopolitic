import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import 'map_data.dart';
import 'map_painter.dart';

/// Колонны, которые игрок имеет право видеть.
///
/// Свои — всегда. Чужие — только если по стране есть активная разведка.
List<sim.ArmyMovement> visibleMovementsFor({
  required List<sim.ArmyMovement> movements,
  required String playerCountryId,
  required bool Function(String countryId) isIntelRevealed,
}) {
  return [
    for (final movement in movements)
      if (movement.countryId == playerCountryId ||
          isIntelRevealed(movement.countryId))
        movement,
  ];
}

/// Одна или несколько колонн, которые визуально стоят рядом.
class MovementMarker {
  const MovementMarker({required this.position, required this.movements});

  /// Нормализованная точка на карте 0..1.
  final ui.Offset position;
  final List<sim.ArmyMovement> movements;

  double get troops =>
      movements.fold<double>(0, (sum, movement) => sum + movement.troops);

  String get countryId => movements.first.countryId;

  int get remainingDays => movements
      .map((movement) => movement.remainingDays)
      .reduce((a, b) => a < b ? a : b);
}

/// Собирает маркеры и склеивает близкие колонны в один кластер.
List<MovementMarker> buildMovementMarkers({
  required WorldMapData data,
  required List<sim.ArmyMovement> movements,
  required double cameraScale,
  required double mapSize,
  double clusterRadiusPx = 30,
}) {
  if (movements.isEmpty) return const [];
  final radius = clusterRadiusPx / math.max(cameraScale, 0.01) / mapSize;
  final buckets = <_MarkerBucket>[];
  final sorted = [...movements]..sort((a, b) => a.id.compareTo(b.id));

  for (final movement in sorted) {
    final origin = data.regionsById[movement.originRegionId];
    final destination = data.regionsById[movement.destinationRegionId];
    if (origin == null || destination == null) continue;
    final point = ui.Offset.lerp(
      origin.centroid,
      destination.centroid,
      movement.progressFraction,
    )!;

    _MarkerBucket? best;
    var bestDistance = radius;
    for (final bucket in buckets) {
      final distance = (bucket.position - point).distance;
      if (distance <= bestDistance) {
        best = bucket;
        bestDistance = distance;
      }
    }
    if (best == null) {
      buckets.add(_MarkerBucket(point, movement));
    } else {
      best.add(point, movement);
    }
  }

  return [
    for (final bucket in buckets)
      MovementMarker(
        position: bucket.position,
        movements: List.unmodifiable(bucket.movements),
      ),
  ];
}

class _MarkerBucket {
  _MarkerBucket(ui.Offset start, sim.ArmyMovement movement)
    : _sum = start,
      _count = 1,
      movements = [movement];

  ui.Offset _sum;
  int _count;
  final List<sim.ArmyMovement> movements;

  ui.Offset get position => _sum / _count.toDouble();

  void add(ui.Offset point, sim.ArmyMovement movement) {
    _sum += point;
    _count += 1;
    movements.add(movement);
  }
}

/// Слой маршей: пунктир от источника к цели, шлем на прямой и бейдж войск.
class MovementPainter extends CustomPainter {
  const MovementPainter({
    required this.data,
    required this.movements,
    required this.colors,
    required this.playerCountryId,
    required this.cameraScale,
    this.animated = true,
  });

  final WorldMapData data;
  final List<sim.ArmyMovement> movements;
  final MapColors colors;
  final String? playerCountryId;
  final double cameraScale;
  final bool animated;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    if (movements.isEmpty) return;
    final side = size.shortestSide;
    if (side <= 0) return;

    final markers = buildMovementMarkers(
      data: data,
      movements: movements,
      cameraScale: cameraScale,
      mapSize: side,
    );

    for (final movement in movements) {
      _paintRoute(canvas, side, movement);
    }
    for (final marker in markers) {
      _paintMarker(canvas, side, marker);
    }
  }

  void _paintRoute(ui.Canvas canvas, double side, sim.ArmyMovement movement) {
    final origin = data.regionsById[movement.originRegionId];
    final destination = data.regionsById[movement.destinationRegionId];
    if (origin == null || destination == null) return;

    final start = origin.centroid * side;
    final end = destination.centroid * side;
    final delta = end - start;
    final length = delta.distance;
    if (length <= 1) return;

    final own = movement.countryId == playerCountryId;
    final base = movement.mode == sim.ArmyMoveMode.naval
        ? const ui.Color(0xFF4A90D9)
        : colors.forCountry(movement.countryId);
    final color = own
        ? ui.Color.lerp(base, const ui.Color(0xFFFFE082), 0.35)!
        : base;
    final alpha = own ? 210 : 120;
    final paint = ui.Paint()
      ..color = color.withAlpha(alpha)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (2.0 / cameraScale).clamp(0.5, 40).toDouble()
      ..strokeCap = ui.StrokeCap.round;

    final dash = (9.0 / cameraScale).clamp(1.0, 160).toDouble();
    final gap = (6.0 / cameraScale).clamp(1.0, 120).toDouble();
    final unit = delta / length;
    var distance = 0.0;
    while (distance < length) {
      final from = start + unit * distance;
      final to = start + unit * math.min(distance + dash, length);
      canvas.drawLine(from, to, paint);
      distance += dash + gap;
    }

    // Небольшая стрелка у цели, чтобы направление читалось сразу.
    final head = (7.0 / cameraScale).clamp(1.0, 80).toDouble();
    final perp = ui.Offset(-unit.dy, unit.dx);
    final tip = end - unit * head * 0.6;
    final arrow = ui.Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        (tip - unit * head + perp * head * 0.5).dx,
        (tip - unit * head + perp * head * 0.5).dy,
      )
      ..lineTo(
        (tip - unit * head - perp * head * 0.5).dx,
        (tip - unit * head - perp * head * 0.5).dy,
      )
      ..close();
    canvas.drawPath(arrow, ui.Paint()..color = color.withAlpha(alpha));
  }

  void _paintMarker(ui.Canvas canvas, double side, MovementMarker marker) {
    final center = marker.position * side;
    final radius = (12.0 / cameraScale).clamp(2.0, 220).toDouble();
    final own = marker.countryId == playerCountryId;
    final color = colors.forCountry(marker.countryId);

    // Тень, чтобы шлем читался на любой заливке.
    canvas.drawCircle(
      center + ui.Offset(0, radius * 0.16),
      radius * 1.12,
      ui.Paint()..color = const ui.Color(0x55000000),
    );
    canvas.drawCircle(
      center,
      radius * 1.12,
      ui.Paint()..color = color.withAlpha(235),
    );
    canvas.drawCircle(
      center,
      radius * 1.12,
      ui.Paint()
        ..color = own ? const ui.Color(0xFFFFD166) : const ui.Color(0xFFFFFFFF)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = (own ? 2.2 : 1.4) / cameraScale,
    );

    if (marker.movements.first.mode == sim.ArmyMoveMode.naval) {
      _paintBoat(canvas, center, radius);
    } else {
      _paintHelmet(canvas, center, radius);
    }

    final troops = marker.troops;
    final count = marker.movements.length;
    final label = count > 1
        ? '${_shortTroops(troops)} ×$count'
        : _shortTroops(troops);
    _paintBadge(canvas, center + ui.Offset(0, radius * 1.85), label);
  }

  void _paintHelmet(ui.Canvas canvas, ui.Offset center, double radius) {
    final width = radius * 1.45;
    final height = radius * 1.35;
    final path = ui.Path()
      ..moveTo(center.dx - width / 2, center.dy + height * 0.18)
      ..quadraticBezierTo(
        center.dx - width / 2,
        center.dy - height * 0.58,
        center.dx,
        center.dy - height * 0.58,
      )
      ..quadraticBezierTo(
        center.dx + width / 2,
        center.dy - height * 0.58,
        center.dx + width / 2,
        center.dy + height * 0.18,
      )
      ..lineTo(center.dx + width * 0.38, center.dy + height * 0.42)
      ..lineTo(center.dx - width * 0.38, center.dy + height * 0.42)
      ..close();
    canvas.drawPath(path, ui.Paint()..color = const ui.Color(0xFFFFFFFF));

    final visor = ui.Rect.fromLTRB(
      center.dx - width * 0.40,
      center.dy + height * 0.02,
      center.dx + width * 0.40,
      center.dy + height * 0.22,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(visor, ui.Radius.circular(radius * 0.12)),
      ui.Paint()..color = const ui.Color(0x66000000),
    );
    canvas.drawLine(
      ui.Offset(center.dx, center.dy - height * 0.58),
      ui.Offset(center.dx, center.dy - height * 0.78),
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..strokeWidth = radius * 0.12
        ..strokeCap = ui.StrokeCap.round,
    );
  }

  void _paintBoat(ui.Canvas canvas, ui.Offset center, double radius) {
    final hull = ui.Path()
      ..moveTo(center.dx - radius * 0.8, center.dy + radius * 0.15)
      ..lineTo(center.dx + radius * 0.8, center.dy + radius * 0.15)
      ..lineTo(center.dx + radius * 0.45, center.dy + radius * 0.55)
      ..lineTo(center.dx - radius * 0.45, center.dy + radius * 0.55)
      ..close();
    canvas.drawPath(hull, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    canvas.drawLine(
      ui.Offset(center.dx, center.dy + radius * 0.15),
      ui.Offset(center.dx, center.dy - radius * 0.55),
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..strokeWidth = radius * 0.12
        ..strokeCap = ui.StrokeCap.round,
    );
    final sail = ui.Path()
      ..moveTo(center.dx + radius * 0.08, center.dy - radius * 0.5)
      ..lineTo(center.dx + radius * 0.62, center.dy + radius * 0.05)
      ..lineTo(center.dx + radius * 0.08, center.dy + radius * 0.05)
      ..close();
    canvas.drawPath(sail, ui.Paint()..color = const ui.Color(0xCCFFFFFF));
  }

  void _paintBadge(ui.Canvas canvas, ui.Offset center, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const ui.Color(0xFFFFFFFF),
          fontSize: (9.0 / cameraScale).clamp(2.0, 120).toDouble(),
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final padding = (3.0 / cameraScale).clamp(0.5, 40).toDouble();
    final rect = ui.Rect.fromCenter(
      center: center,
      width: painter.width + padding * 2,
      height: painter.height + padding * 1.2,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        rect,
        ui.Radius.circular((4.0 / cameraScale).clamp(0.5, 30).toDouble()),
      ),
      ui.Paint()..color = const ui.Color(0xCC0B1220),
    );
    painter.paint(
      canvas,
      ui.Offset(
        rect.center.dx - painter.width / 2,
        rect.center.dy - painter.height / 2,
      ),
    );
  }

  String _shortTroops(double value) {
    if (value >= 100) return value.round().toString();
    if (value >= 10) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  @override
  bool shouldRepaint(covariant MovementPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.movements != movements ||
        oldDelegate.colors != colors ||
        oldDelegate.playerCountryId != playerCountryId ||
        oldDelegate.cameraScale != cameraScale ||
        oldDelegate.animated != animated;
  }
}

/// Проверяет, попал ли тап в маркер марша.
MovementMarker? movementMarkerAt({
  required WorldMapData data,
  required List<sim.ArmyMovement> movements,
  required ui.Offset point,
  required double cameraScale,
  required double mapSize,
  double hitRadiusPx = 28,
}) {
  if (movements.isEmpty) return null;
  final markers = buildMovementMarkers(
    data: data,
    movements: movements,
    cameraScale: cameraScale,
    mapSize: mapSize,
  );
  final threshold = hitRadiusPx / math.max(cameraScale, 0.01) / mapSize;
  MovementMarker? best;
  var bestDistance = threshold;
  for (final marker in markers) {
    final distance = (marker.position - point).distance;
    if (distance <= bestDistance) {
      best = marker;
      bestDistance = distance;
    }
  }
  return best;
}
