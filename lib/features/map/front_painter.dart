import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'map_data.dart';

/// Подсветка выбранных регионов фронта и флажки уже объявленного фронта.
class FrontPainter extends CustomPainter {
  const FrontPainter({
    required this.data,
    required this.selectionIds,
    required this.declaredIds,
    required this.cameraScale,
  });

  final WorldMapData data;
  final Set<String> selectionIds;
  final Set<String> declaredIds;
  final double cameraScale;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    if (selectionIds.isEmpty && declaredIds.isEmpty) return;
    final side = size.shortestSide;
    if (side <= 0) return;

    final fill = ui.Paint()..color = const ui.Color(0x5566D9A8);
    final outline = ui.Paint()
      ..color = const ui.Color(0xFF66D9A8)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (2.0 / (cameraScale * side)).clamp(0.00001, 0.05);

    canvas.save();
    canvas.scale(side);
    for (final id in selectionIds) {
      final region = data.regionsById[id];
      if (region == null) continue;
      canvas.drawPath(region.path, fill);
      canvas.drawPath(region.path, outline);
    }
    canvas.restore();

    final flagColor = ui.Color.lerp(
      const ui.Color(0xFF66D9A8),
      const ui.Color(0xFFFFD166),
      0.45,
    )!;
    for (final id in {...declaredIds, ...selectionIds}) {
      final region = data.regionsById[id];
      if (region == null) continue;
      _paintFlag(
        canvas,
        ui.Offset(region.centroid.dx * side, region.centroid.dy * side),
        flagColor,
        selectionIds.contains(id),
      );
    }
  }

  void _paintFlag(
    ui.Canvas canvas,
    ui.Offset center,
    ui.Color color,
    bool selected,
  ) {
    final height = (18.0 / cameraScale).clamp(3.0, 240);
    final width = (12.0 / cameraScale).clamp(2.0, 180);
    final pole = ui.Paint()
      ..color = const ui.Color(0xFF1C2638)
      ..strokeWidth = (2.0 / cameraScale).clamp(0.5, 30)
      ..strokeCap = ui.StrokeCap.round;
    canvas.drawLine(
      center + ui.Offset(0, height * 0.55),
      center - ui.Offset(0, height * 0.55),
      pole,
    );
    final flag = ui.Path()
      ..moveTo(center.dx, center.dy - height * 0.55)
      ..lineTo(center.dx + width, center.dy - height * 0.30)
      ..lineTo(center.dx, center.dy - height * 0.05)
      ..close();
    canvas.drawPath(
      flag,
      ui.Paint()..color = selected ? const ui.Color(0xFFFFD166) : color,
    );
  }

  @override
  bool shouldRepaint(covariant FrontPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.cameraScale != cameraScale ||
        !setEquals(oldDelegate.selectionIds, selectionIds) ||
        !setEquals(oldDelegate.declaredIds, declaredIds);
  }
}
