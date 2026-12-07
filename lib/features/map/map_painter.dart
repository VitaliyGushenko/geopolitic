import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'map_data.dart';
import 'map_layers.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Кэш цветов стран: один и тот же ISO-код всегда одного цвета.
class MapColors {
  MapColors(this.colorIndex, {this.colorblind = false});

  final Map<String, int> colorIndex;
  final bool colorblind;
  final Map<String, ui.Color> _cache = {};

  static const List<ui.Color> _palette = [
    ui.Color(0xFF7FA8D9),
    ui.Color(0xFF8FBF8F),
    ui.Color(0xFFD9A88F),
    ui.Color(0xFFA98FD9),
    ui.Color(0xFF7FC4B8),
    ui.Color(0xFFD9C47F),
    ui.Color(0xFFC48FA8),
    ui.Color(0xFF8F9FD9),
    ui.Color(0xFFC4A87F),
    ui.Color(0xFF8FC48F),
    ui.Color(0xFFD98F8F),
    ui.Color(0xFF7F9FD9),
  ];

  static const List<ui.Color> _colorblindPalette = [
    ui.Color(0xFF4E79A7),
    ui.Color(0xFFF28E2B),
    ui.Color(0xFF59A14F),
    ui.Color(0xFFB07AA1),
    ui.Color(0xFF76B7B2),
    ui.Color(0xFFEDC948),
    ui.Color(0xFFFF9DA7),
    ui.Color(0xFF9C755F),
    ui.Color(0xFFBAB0AC),
    ui.Color(0xFF6B8E23),
    ui.Color(0xFF8C6BB1),
    ui.Color(0xFF2F4B7C),
  ];

  ui.Color forCountry(String id, {bool selected = false, bool dimmed = false}) {
    final key = '$id|$selected|$dimmed';
    final cached = _cache[key];
    if (cached != null) return cached;

    var hash = 0;
    for (final code in id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }

    final palette = colorblind ? _colorblindPalette : _palette;
    final assigned = colorIndex[id];
    var color = assigned == null
        ? palette[hash % palette.length]
        : palette[assigned % palette.length];
    if (selected) {
      color = ui.Color.lerp(color, const ui.Color(0xFFD7E3FF), 0.35)!;
    }
    if (dimmed) {
      color = ui.Color.lerp(color, AppColors.background, 0.58)!;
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
    this.selectedRegionIds = const {},
    this.playerRegionIds = const {},
    this.occupations = const {},
    this.owners = const {},
    this.ownerBorderPaths = const {},
    this.attackableRegionIds = const {},
    this.warSourceRegionId,
    this.warTargetRegionId,
    this.redeployTargetRegionId,
    this.focusCountryIds = const {},
    this.focusCountryColors = const {},
    this.layer = MapLayer.political,
    this.layerCountryColors = const {},
    this.layerRegionColors = const {},
    this.rebelRegionIds = const {},
    this.drawWarArrows = true,
  });

  final WorldMapData data;
  final double cameraScale;
  final MapColors colors;
  final String? selectedCountry;
  final int? selectedRegion;
  final String? playerCountryId;

  /// Регионы, которые сейчас контролирует выбранная страна.
  final Set<String> selectedRegionIds;

  /// Регионы, которые сейчас контролирует игрок.
  final Set<String> playerRegionIds;

  /// regionId -> страна-оккупант.
  final Map<String, String> occupations;

  /// regionId -> фактический владелец (для аннексий).
  final Map<String, String> owners;

  /// Объединённые контуры стран, у которых изменились владения.
  /// Позволяют не рисовать старую границу поверх аннексированных регионов.
  final Map<String, ui.Path> ownerBorderPaths;

  /// Регионы, доступные для атаки из выбранной своей области.
  final Set<String> attackableRegionIds;
  final String? warSourceRegionId;
  final String? warTargetRegionId;
  final String? redeployTargetRegionId;

  /// Страны, которые нужно подсветить; остальные приглушаются.
  final Set<String> focusCountryIds;

  /// Цвет стороны конфликта для каждой подсвеченной страны.
  final Map<String, ui.Color> focusCountryColors;

  /// Текущий слой карты и его цвета.
  final MapLayer layer;
  final Map<String, ui.Color> layerCountryColors;
  final Map<String, ui.Color> layerRegionColors;

  /// Регионы под контролем повстанцев в гражданской войне.
  final Set<String> rebelRegionIds;
  final bool drawWarArrows;

  final ui.Paint _ocean = ui.Paint()..color = AppColors.ocean;
  final ui.Paint _fill = ui.Paint()..style = ui.PaintingStyle.fill;
  final ui.Paint _border = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round;
  final ui.Paint _highlight = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round;
  final ui.Paint _hatch = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.butt;
  final ui.Paint _arrowLine = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round;
  final ui.Paint _arrowHead = ui.Paint()..style = ui.PaintingStyle.fill;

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
      _paintCountries(canvas, visible);
      _paintChangedOwners(canvas, visible);
      _paintOccupations(canvas, visible, pixelsPerUnit);
      _paintCountryBorders(canvas, visible, borderWidth);
      _paintOwnerBorders(canvas, visible, borderWidth);
    } else {
      _paintRegions(canvas, visible, borderWidth, pixelsPerUnit);
    }

    if (selectedRegionIds.isNotEmpty) {
      _paintRegionOutlines(
        canvas,
        visible,
        selectedRegionIds,
        const ui.Color(0xFF3D5AFE),
        pixelsPerUnit,
        width: 2.0,
      );
    } else {
      final selectedCountryData = selectedCountry == null
          ? null
          : data.countries[selectedCountry];
      if (selectedCountryData != null &&
          selectedCountryData.bounds.overlaps(visible)) {
        _highlight
          ..color = const ui.Color(0xFF3D5AFE)
          ..strokeWidth = (2.0 / pixelsPerUnit).clamp(0.00001, 0.05);
        canvas.drawPath(selectedCountryData.path, _highlight);
      }
    }

    if (playerRegionIds.isNotEmpty) {
      _paintRegionOutlines(
        canvas,
        visible,
        playerRegionIds,
        const ui.Color(0xFFB26A00),
        pixelsPerUnit,
        width: 2.5,
      );
    } else {
      final playerCountryData = playerCountryId == null
          ? null
          : data.countries[playerCountryId];
      if (playerCountryData != null &&
          playerCountryData.bounds.overlaps(visible)) {
        _highlight
          ..color = const ui.Color(0xFFB26A00)
          ..strokeWidth = (2.5 / pixelsPerUnit).clamp(0.00001, 0.06);
        canvas.drawPath(playerCountryData.path, _highlight);
      }
    }

    _paintWarOverlay(canvas, visible, pixelsPerUnit);
    _paintConflictFocus(canvas, visible, pixelsPerUnit);

    if (selectedRegionData != null) {
      _fill.color = const ui.Color(0x66FFD166);
      canvas.drawPath(selectedRegionData.path, _fill);
      _highlight
        ..color = const ui.Color(0xFFB26A00)
        ..strokeWidth = (1.8 / pixelsPerUnit).clamp(0.00001, 0.05);
      canvas.drawPath(selectedRegionData.path, _highlight);
    }

    canvas.restore();

    if (selectedRegionData != null && cameraScale > 0.75) {
      _paintRegionLabel(canvas, size, selectedRegionData);
    }
    _paintStrategicSites(canvas, size);
    _paintRegionLabels(canvas, size, visible);
  }

  void _paintStrategicSites(ui.Canvas canvas, ui.Size size) {
    final sites = data.strategicSites;
    if (sites == null || cameraScale < 0.55) return;
    final capitalPaint = ui.Paint()..color = const ui.Color(0xFFB26A00);
    final outline = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (1.2 / cameraScale).clamp(0.08, 2.0)
      ..color = ui.Color(0xFFFFFFFF);
    final capitalRadius = (4.2 / cameraScale).clamp(0.45, 6.0);
    final anchorSize = (10.0 / cameraScale).clamp(0.9, 9.0);
    final anchorOutline = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (3.0 / cameraScale).clamp(0.15, 2.6)
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..color = ui.Color(0xFFFFFFFF);
    final anchorPaint = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (1.5 / cameraScale).clamp(0.08, 1.4)
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..color = const ui.Color(0xFF1F6FB2);
    for (final capital in sites.capitals.values) {
      final center = _projectSite(capital.lat, capital.lon, size);
      canvas.drawCircle(center, capitalRadius, capitalPaint);
      canvas.drawCircle(center, capitalRadius, outline);
    }
    if (cameraScale < 0.9) return;
    for (final list in sites.ports.values) {
      for (final port in list) {
        final center = _projectSite(port.lat, port.lon, size);
        _paintAnchor(canvas, center, anchorSize, anchorOutline);
        _paintAnchor(canvas, center, anchorSize, anchorPaint);
      }
    }
  }

  void _paintAnchor(
    ui.Canvas canvas,
    ui.Offset center,
    double size,
    ui.Paint paint,
  ) {
    final top = center.dy - size * 0.62;
    final bottom = center.dy + size * 0.62;
    final ringRadius = size * 0.16;
    canvas.drawCircle(
      ui.Offset(center.dx, top + ringRadius),
      ringRadius,
      paint,
    );
    canvas.drawLine(
      ui.Offset(center.dx, top + ringRadius * 2),
      ui.Offset(center.dx, bottom),
      paint,
    );
    final crossY = top + ringRadius * 2 + size * 0.18;
    canvas.drawLine(
      ui.Offset(center.dx - size * 0.30, crossY),
      ui.Offset(center.dx + size * 0.30, crossY),
      paint,
    );
    final arms = ui.Path()
      ..moveTo(center.dx - size * 0.42, bottom - size * 0.28)
      ..quadraticBezierTo(
        center.dx - size * 0.42,
        bottom,
        center.dx,
        bottom,
      )
      ..quadraticBezierTo(
        center.dx + size * 0.42,
        bottom,
        center.dx + size * 0.42,
        bottom - size * 0.28,
      );
    canvas.drawPath(arms, paint);
  }

  ui.Offset _projectSite(double lat, double lon, ui.Size size) {
    final rad = lat * math.pi / 180;
    final x = (lon + 180) / 360;
    final y =
        (1 - math.log(math.tan(math.pi / 4 + rad / 2)) / math.pi) / 2;
    return ui.Offset(x * size.width, y * size.height);
  }

  void _paintRegionLabels(
    ui.Canvas canvas,
    ui.Size size,
    ui.Rect visible,
  ) {
    if (cameraScale < 1.7) return;
    final placed = <ui.Rect>[];
    var count = 0;
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      if (region.name.isEmpty) continue;
      final center = ui.Offset(
        region.centroid.dx * size.width,
        region.centroid.dy * size.height,
      );
      if (center.dx < 0 ||
          center.dy < 0 ||
          center.dx > size.width ||
          center.dy > size.height) {
        continue;
      }
      final fontSize = (12.0 / cameraScale).clamp(1.2, 20.0);
      final painter = TextPainter(
        text: TextSpan(
          text: region.name,
          style: TextStyle(
            color: const ui.Color(0xFF1C2638),
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            shadows: [
              ui.Shadow(
                color: const ui.Color(0xE6FFFFFF),
                blurRadius: (4 / cameraScale).clamp(0.5, 8.0),
                offset: ui.Offset(0, (1 / cameraScale).clamp(0.2, 2.0)),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: (150 / cameraScale).clamp(24.0, 500.0));
      final rect = ui.Rect.fromCenter(
        center: center,
        width: painter.width,
        height: painter.height,
      ).inflate((2 / cameraScale).clamp(0.3, 4.0));
      if (placed.any((item) => item.overlaps(rect))) continue;
      placed.add(rect);
      painter.paint(
        canvas,
        center - ui.Offset(painter.width / 2, painter.height / 2),
      );
      count += 1;
      if (count >= 90) break;
    }
  }

  void _paintRegionOutlines(
    ui.Canvas canvas,
    ui.Rect visible,
    Set<String> regionIds,
    ui.Color color,
    double pixelsPerUnit, {
    required double width,
  }) {
    _highlight
      ..color = color
      ..strokeWidth = (width / pixelsPerUnit).clamp(0.00001, 0.06);
    for (final id in regionIds) {
      final region = data.regionsById[id];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      canvas.drawPath(region.path, _highlight);
    }
  }

  void _paintWarOverlay(
    ui.Canvas canvas,
    ui.Rect visible,
    double pixelsPerUnit,
  ) {
    for (final id in attackableRegionIds) {
      final region = data.regionsById[id];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      _paintRegionOverlay(
        canvas,
        region,
        const ui.Color(0xFFFFB74D),
        pixelsPerUnit,
        fillAlpha: 0.22,
      );
    }

    final source = warSourceRegionId == null
        ? null
        : data.regionsById[warSourceRegionId];
    if (source != null && source.bounds.overlaps(visible)) {
      _paintRegionOverlay(
        canvas,
        source,
        const ui.Color(0xFF66D9A8),
        pixelsPerUnit,
        fillAlpha: 0.25,
      );
    }

    if (source != null && redeployTargetRegionId != null) {
      final target = data.regionsById[redeployTargetRegionId];
      if (target != null) {
        _paintRegionOverlay(
          canvas,
          target,
          const ui.Color(0xFF66D9A8),
          pixelsPerUnit,
          fillAlpha: 0.24,
        );
        if (drawWarArrows) {
          _paintArrow(
            canvas,
            source,
            target,
            const ui.Color(0xFF66D9A8),
            pixelsPerUnit,
          );
        }
      }
    }

    if (source != null && warTargetRegionId != null) {
      final target = data.regionsById[warTargetRegionId];
      if (target != null) {
        _paintRegionOverlay(
          canvas,
          target,
          const ui.Color(0xFFFF5252),
          pixelsPerUnit,
          fillAlpha: 0.26,
        );
        if (drawWarArrows) {
          _paintArrow(
            canvas,
            source,
            target,
            const ui.Color(0xFFFF5252),
            pixelsPerUnit,
          );
        }
      }
    }
  }

  void _paintConflictFocus(
    ui.Canvas canvas,
    ui.Rect visible,
    double pixelsPerUnit,
  ) {
    if (focusCountryIds.isEmpty) return;

    _fill.color = AppColors.background;
    for (final country in data.countries.values) {
      if (focusCountryIds.contains(country.id)) continue;
      if (!country.bounds.overlaps(visible)) continue;
      canvas.drawPath(country.path, _fill);
    }

    for (final id in focusCountryIds) {
      final country = data.countries[id];
      if (country == null || !country.bounds.overlaps(visible)) continue;
      final color = focusCountryColors[id] ?? AppColors.text;
      _fill.color = color.withAlpha(38);
      canvas.drawPath(country.path, _fill);
      _highlight
        ..color = color
        ..strokeWidth = (3.0 / pixelsPerUnit).clamp(0.00001, 0.05);
      canvas.drawPath(country.path, _highlight);
    }
  }

  void _paintRegionOverlay(
    ui.Canvas canvas,
    MapRegion region,
    ui.Color color,
    double pixelsPerUnit, {
    required double fillAlpha,
  }) {
    _fill.color = color.withAlpha((255 * fillAlpha).round());
    canvas.drawPath(region.path, _fill);
    _highlight
      ..color = color
      ..strokeWidth = (2.2 / pixelsPerUnit).clamp(0.00001, 0.05);
    canvas.drawPath(region.path, _highlight);
  }

  void _paintArrow(
    ui.Canvas canvas,
    MapRegion from,
    MapRegion to,
    ui.Color color,
    double pixelsPerUnit,
  ) {
    final start = from.centroid;
    final end = to.centroid;
    final delta = end - start;
    final length = delta.distance;
    if (length <= 0) return;
    final unit = delta / length;
    final perp = ui.Offset(-unit.dy, unit.dx);
    final head = (14.0 / pixelsPerUnit).clamp(0.006, 0.07);

    _arrowLine
      ..color = color
      ..strokeWidth = (3.0 / pixelsPerUnit).clamp(0.00002, 0.03);
    canvas.drawLine(start, end - unit * head * 0.9, _arrowLine);

    final path = ui.Path()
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
    _arrowHead.color = color;
    canvas.drawPath(path, _arrowHead);
  }

  ui.Color _countryColor(String id) {
    if (layer == MapLayer.political) return colors.forCountry(id);
    return layerCountryColors[id] ?? colors.forCountry(id);
  }

  ui.Color _regionColor(String regionId, String ownerId) {
    if (layer == MapLayer.political) return colors.forCountry(ownerId);
    return layerRegionColors[regionId] ?? _countryColor(ownerId);
  }

  void _paintCountries(ui.Canvas canvas, ui.Rect visible) {
    for (final country in data.countries.values) {
      if (!country.bounds.overlaps(visible)) continue;
      _fill.color = _countryColor(country.id);
      canvas.drawPath(country.path, _fill);
    }
  }

  void _paintCountryBorders(
    ui.Canvas canvas,
    ui.Rect visible,
    double borderWidth,
  ) {
    _border
      ..color = AppColors.mapBorder.withValues(alpha: 0.72)
      ..strokeWidth = (borderWidth * 1.4).clamp(0.00001, 0.03);
    for (final country in data.countries.values) {
      if (!country.bounds.overlaps(visible)) continue;
      if (ownerBorderPaths.containsKey(country.id)) continue;
      canvas.drawPath(country.path, _border);
    }
  }

  void _paintOwnerBorders(
    ui.Canvas canvas,
    ui.Rect visible,
    double borderWidth,
  ) {
    if (ownerBorderPaths.isEmpty) return;
    _border
      ..color = AppColors.mapBorder.withValues(alpha: 0.72)
      ..strokeWidth = (borderWidth * 1.4).clamp(0.00001, 0.03);
    for (final path in ownerBorderPaths.values) {
      if (!path.getBounds().overlaps(visible)) continue;
      canvas.drawPath(path, _border);
    }
  }

  void _paintChangedOwners(ui.Canvas canvas, ui.Rect visible) {
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      final owner = owners[region.id] ?? region.country;
      if (owner == region.country) continue;
      _fill.color = _countryColor(owner);
      canvas.drawPath(region.path, _fill);
    }
  }

  void _paintOccupations(
    ui.Canvas canvas,
    ui.Rect visible,
    double pixelsPerUnit,
  ) {
    if (occupations.isEmpty) return;
    final step = (8 / pixelsPerUnit).clamp(0.0005, 0.02);
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      final occupier = occupations[region.id];
      if (occupier == null) continue;
      final owner = owners[region.id] ?? region.country;
      final bounds = region.bounds;

      canvas.save();
      canvas.clipPath(region.path);
      _fill.color = _countryColor(occupier);
      canvas.drawRect(bounds, _fill);

      _hatch
        ..color = _countryColor(owner).withAlpha(120)
        ..strokeWidth = (1.4 / pixelsPerUnit).clamp(0.00001, 0.02);
      for (
        var x = bounds.left - bounds.height;
        x < bounds.right + bounds.height;
        x += step
      ) {
        canvas.drawLine(
          ui.Offset(x, bounds.bottom),
          ui.Offset(x + bounds.height, bounds.top),
          _hatch,
        );
      }
      canvas.restore();
    }
  }

  void _paintRebels(
    ui.Canvas canvas,
    ui.Rect visible,
    double pixelsPerUnit,
  ) {
    if (rebelRegionIds.isEmpty) return;
    for (final id in rebelRegionIds) {
      final region = data.regionsById[id];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      _paintRegionOverlay(
        canvas,
        region,
        const ui.Color(0xFFC0392B),
        pixelsPerUnit,
        fillAlpha: 0.35,
      );
    }
  }

  void _paintRegions(
    ui.Canvas canvas,
    ui.Rect visible,
    double borderWidth,
    double pixelsPerUnit,
  ) {
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      final owner = owners[region.id] ?? region.country;
      _fill.color = _regionColor(region.id, owner);
      canvas.drawPath(region.path, _fill);
    }

    _paintOccupations(canvas, visible, pixelsPerUnit);
    _paintRebels(canvas, visible, pixelsPerUnit);

    _border
      ..color = AppColors.mapBorder.withValues(alpha: 0.55)
      ..strokeWidth = borderWidth;
    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      canvas.drawPath(region.path, _border);
    }
  }

  void _paintRegionLabel(ui.Canvas canvas, ui.Size size, MapRegion region) {
    final fontSize = (12.0 / cameraScale).clamp(1.2, 28.0);
    final painter = TextPainter(
      text: TextSpan(
        text: region.name,
        style: TextStyle(
          color: AppColors.text,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          shadows: [
            ui.Shadow(
              color: const ui.Color(0xCCFFFFFF),
              blurRadius: (4 / cameraScale).clamp(0.5, 8.0),
              offset: ui.Offset(0, (1 / cameraScale).clamp(0.2, 2.0)),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: (160 / cameraScale).clamp(24.0, 500.0));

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
        oldDelegate.playerCountryId != playerCountryId ||
        !setEquals(oldDelegate.selectedRegionIds, selectedRegionIds) ||
        !setEquals(oldDelegate.playerRegionIds, playerRegionIds) ||
        !mapEquals(oldDelegate.occupations, occupations) ||
        !mapEquals(oldDelegate.owners, owners) ||
        !mapEquals(oldDelegate.ownerBorderPaths, ownerBorderPaths) ||
        !setEquals(oldDelegate.attackableRegionIds, attackableRegionIds) ||
        oldDelegate.warSourceRegionId != warSourceRegionId ||
        oldDelegate.warTargetRegionId != warTargetRegionId ||
        oldDelegate.redeployTargetRegionId != redeployTargetRegionId ||
        !setEquals(oldDelegate.focusCountryIds, focusCountryIds) ||
        !mapEquals(oldDelegate.focusCountryColors, focusCountryColors) ||
        oldDelegate.layer != layer ||
        !mapEquals(oldDelegate.layerCountryColors, layerCountryColors) ||
        !mapEquals(oldDelegate.layerRegionColors, layerRegionColors) ||
        !setEquals(oldDelegate.rebelRegionIds, rebelRegionIds) ||
        oldDelegate.drawWarArrows != drawWarArrows;
  }
}
