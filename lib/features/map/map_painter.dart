import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'map_data.dart';

/// Кэш цветов стран: один и тот же ISO-код всегда одного цвета.
class MapColors {
  MapColors(this.colorIndex);

  final Map<String, int> colorIndex;
  final Map<String, ui.Color> _cache = {};

  static const List<ui.Color> _palette = [
    ui.Color(0xFF4E6E8E),
    ui.Color(0xFF6E7F58),
    ui.Color(0xFF8A6A5A),
    ui.Color(0xFF6A5D8A),
    ui.Color(0xFF4F7F72),
    ui.Color(0xFF8A7A4F),
    ui.Color(0xFF7A5A6A),
    ui.Color(0xFF5A6A8A),
    ui.Color(0xFF7F6A4F),
    ui.Color(0xFF5F7A5A),
    ui.Color(0xFF8A5A4F),
    ui.Color(0xFF4F6A7A),
  ];

  ui.Color forCountry(String id, {bool selected = false, bool dimmed = false}) {
    final key = '$id|$selected|$dimmed';
    final cached = _cache[key];
    if (cached != null) return cached;

    var hash = 0;
    for (final code in id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }

    final assigned = colorIndex[id];
    var color = assigned == null
        ? _palette[hash % _palette.length]
        : _palette[assigned % _palette.length];
    if (selected) {
      color = ui.Color.lerp(color, const ui.Color(0xFFD7E3FF), 0.35)!;
    }
    if (dimmed) {
      color = ui.Color.lerp(color, const ui.Color(0xFF0B1020), 0.58)!;
    }

    _cache[key] = color;
    return color;
  }
}

class WorldMapPainter extends CustomPainter {
  WorldMapPainter({
    required this.data,
    required this.cameraScale,
    required this.colors,
    this.selectedCountry,
    this.selectedRegion,
    this.playerCountryId,
  });

  final WorldMapData data;
  final double cameraScale;
  final MapColors colors;
  final String? selectedCountry;
  final int? selectedRegion;
  final String? playerCountryId;

  final ui.Paint _ocean = ui.Paint()..color = const ui.Color(0xFF08111F);
  final ui.Paint _fill = ui.Paint()..style = ui.PaintingStyle.fill;
  final ui.Paint _border = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round;
  final ui.Paint _highlight = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    final side = size.width;
    if (side <= 0 || cameraScale <= 0) return;

    final clip = canvas.getLocalClipBounds();
    final visible = (clip.isEmpty || !clip.isFinite)
        ? const ui.Rect.fromLTRB(0, 0, 1, 1)
        : ui.Rect.fromLTRB(
            clip.left / side,
            clip.top / side,
            clip.right / side,
            clip.bottom / side,
          );

    canvas.drawRect(ui.Offset.zero & size, _ocean);

    final pixelsPerUnit = cameraScale * side;
    final borderWidth = (0.8 / pixelsPerUnit).clamp(0.00001, 0.02);
    final lowZoom = cameraScale < 0.95;

    final selectedRegionData =
        selectedRegion != null &&
            selectedRegion! >= 0 &&
            selectedRegion! < data.regions.length
        ? data.regions[selectedRegion!]
        : null;

    canvas.save();
    canvas.scale(side);

    if (lowZoom) {
      _paintCountries(canvas, visible, borderWidth);
    } else {
      _paintRegions(canvas, visible, borderWidth);
    }

    final selectedCountryData = selectedCountry == null
        ? null
        : data.countries[selectedCountry];
    if (selectedCountryData != null &&
        selectedCountryData.bounds.overlaps(visible)) {
      _highlight
        ..color = const ui.Color(0xFFB8CBFF)
        ..strokeWidth = (2.0 / pixelsPerUnit).clamp(0.00001, 0.05);
      canvas.drawPath(selectedCountryData.path, _highlight);
    }

    final playerCountryData = playerCountryId == null
        ? null
        : data.countries[playerCountryId];
    if (playerCountryData != null &&
        playerCountryData.bounds.overlaps(visible)) {
      _highlight
        ..color = const ui.Color(0xFFFFD166)
        ..strokeWidth = (2.5 / pixelsPerUnit).clamp(0.00001, 0.06);
      canvas.drawPath(playerCountryData.path, _highlight);
    }

    if (selectedRegionData != null) {
      _fill.color = const ui.Color(0x66FFD166);
      canvas.drawPath(selectedRegionData.path, _fill);
      _highlight
        ..color = const ui.Color(0xFFFFD166)
        ..strokeWidth = (1.8 / pixelsPerUnit).clamp(0.00001, 0.05);
      canvas.drawPath(selectedRegionData.path, _highlight);
    }

    canvas.restore();

    if (selectedRegionData != null && cameraScale > 0.75) {
      _paintRegionLabel(canvas, size, selectedRegionData);
    }
  }

  void _paintCountries(ui.Canvas canvas, ui.Rect visible, double borderWidth) {
    for (final country in data.countries.values) {
      if (!country.bounds.overlaps(visible)) continue;
      final selected = country.id == selectedCountry;
      final dimmed = selectedCountry != null && !selected;
      _fill.color = colors.forCountry(
        country.id,
        selected: selected,
        dimmed: dimmed,
      );
      canvas.drawPath(country.path, _fill);
    }

    _border
      ..color = const ui.Color(0xAA050B16)
      ..strokeWidth = (borderWidth * 1.4).clamp(0.00001, 0.03);
    for (final country in data.countries.values) {
      if (!country.bounds.overlaps(visible)) continue;
      canvas.drawPath(country.path, _border);
    }
  }

  void _paintRegions(ui.Canvas canvas, ui.Rect visible, double borderWidth) {
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      final selected = region.country == selectedCountry;
      final dimmed = selectedCountry != null && !selected;
      _fill.color = colors.forCountry(
        region.country,
        selected: selected,
        dimmed: dimmed,
      );
      canvas.drawPath(region.path, _fill);
    }

    _border
      ..color = const ui.Color(0x77050B16)
      ..strokeWidth = borderWidth;
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      canvas.drawPath(region.path, _border);
    }
  }

  void _paintRegionLabel(ui.Canvas canvas, ui.Size size, MapRegion region) {
    final fontSize = (12.0 / cameraScale).clamp(8.0, 28.0);
    final painter = TextPainter(
      text: TextSpan(
        text: region.name,
        style: TextStyle(
          color: const ui.Color(0xFFFFFFFF),
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          shadows: const [
            ui.Shadow(
              color: ui.Color(0xCC000000),
              blurRadius: 4,
              offset: ui.Offset(0, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 160);

    final center = ui.Offset(
      region.centroid.dx * size.width,
      region.centroid.dy * size.height,
    );
    painter.paint(
      canvas,
      center - ui.Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant WorldMapPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.cameraScale != cameraScale ||
        oldDelegate.selectedCountry != selectedCountry ||
        oldDelegate.selectedRegion != selectedRegion ||
        oldDelegate.playerCountryId != playerCountryId;
  }
}
