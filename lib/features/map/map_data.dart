import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'strategic_sites.dart';
import 'country_profiles.dart';

/// Регион административного деления первого уровня (ADM1).
class MapRegion {
  MapRegion({
    required this.index,
    required this.id,
    required this.country,
    required this.name,
    required this.rings,
    required this.bounds,
    required this.centroid,
    required this.neighbors,
  });

  final int index;
  final String id;
  final String country;
  final String name;

  /// Плоские кольца: [x1, y1, x2, y2, ...] в нормализованных координатах 0..1.
  final List<List<double>> rings;
  final ui.Rect bounds;
  final ui.Offset centroid;
  final List<int> neighbors;

  /// Путь строится при первом обращении: загрузка карты не блокирует UI
  /// построением тысяч контуров, если они ещё не понадобились.
  late final ui.Path path = _buildPath(rings);

  factory MapRegion.fromJson(int index, Map<String, dynamic> json) {
    return MapRegion(
      index: index,
      id: json['id']?.toString() ?? 'region-$index',
      country: json['country']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Регион',
      rings: _parseRings(json['rings']),
      bounds: _parseRect(json['bbox']),
      centroid: _parseOffset(json['centroid']),
      neighbors:
          (json['neighbors'] as List?)
              ?.map((value) => (value as num).toInt())
              .toList(growable: false) ??
          const [],
    );
  }
}

/// Страна и её объединённый контур для отрисовки на низком зуме.
class MapCountry {
  MapCountry({
    required this.id,
    required this.nameRu,
    required this.nameEn,
    required this.continent,
    required this.population,
    required this.gdp,
    this.areaKm2 = 0,
    required this.sovereign,
    required this.label,
    required this.regionCount,
    required this.rings,
    required this.bounds,
    required this.centroid,
  });

  final String id;
  final String nameRu;
  final String nameEn;
  final String continent;
  final double population;
  final double gdp;

  /// ВВП страны в миллиардах долларов: в world.json значение хранится
  /// в миллионах, а симуляция и форматирование работают с миллиардами.
  double get gdpBillions => gdp / 1000;

  /// Население страны в миллионах человек.
  double get populationMillions => population / 1000000;

  /// Площадь страны в км² из Natural Earth (0 — если данных нет).
  final double areaKm2;
  final bool sovereign;
  final ui.Offset label;
  final int regionCount;
  final List<List<double>> rings;
  final ui.Rect bounds;
  final ui.Offset centroid;
  late final ui.Path path = _buildPath(rings);

  factory MapCountry.fromJson(String id, Map<String, dynamic> json) {
    return MapCountry(
      id: id,
      nameRu: json['nameRu']?.toString() ?? id,
      nameEn: json['nameEn']?.toString() ?? id,
      continent: json['continent']?.toString() ?? '',
      population: (json['population'] as num?)?.toDouble() ?? 0,
      gdp: (json['gdp'] as num?)?.toDouble() ?? 0,
      areaKm2: (json['areaKm2'] as num?)?.toDouble() ?? 0,
      sovereign: json['sovereign'] != false,
      label: _parseOffset(json['label'] ?? json['centroid']),
      regionCount: (json['regions'] as num?)?.toInt() ?? 0,
      rings: _parseRings(json['rings']),
      bounds: _parseRect(json['bbox']),
      centroid: _parseOffset(json['centroid']),
    );
  }
}

class WorldMapData {
  WorldMapData._({
    required this.regions,
    required this.countries,
    required this.bounds,
    required this.regionsByCountry,
    required this.colorIndex,
    this.strategicSites,
    this.countryProfiles,
  });

  final List<MapRegion> regions;
  final Map<String, MapCountry> countries;
  final ui.Rect bounds;
  final Map<String, List<MapRegion>> regionsByCountry;
  final Map<String, int> colorIndex;
  final StrategicSites? strategicSites;
  final CountryProfiles? countryProfiles;

  late final Map<String, MapRegion> regionsById = {
    for (final region in regions) region.id: region,
  };

  static WorldMapData? _cached;

  static Future<WorldMapData> load() async {
    final source = await rootBundle.loadString('assets/map/world.json');
    final json = await compute(_decodeWorld, source);
    final sites = await StrategicSites.load();
    final profiles = await CountryProfiles.load();
    return WorldMapData.fromJson(
      json,
      strategicSites: sites,
      countryProfiles: profiles,
    );
  }

  /// Загружает карту один раз на сессию.
  ///
  /// Экран выбора территорий открывается поверх переговоров и не должен
  /// каждый раз заново разбирать 2000+ регионов.
  static Future<WorldMapData> loadCached() async {
    final cached = _cached;
    if (cached != null) return cached;
    final loaded = await load();
    _cached = loaded;
    return loaded;
  }

  factory WorldMapData.fromJson(
    Map<String, dynamic> json, {
    StrategicSites? strategicSites,
    CountryProfiles? countryProfiles,
  }) {
    final countries = <String, MapCountry>{};
    final rawCountries = json['countries'] as Map<String, dynamic>? ?? {};
    rawCountries.forEach((id, value) {
      if (value is Map<String, dynamic>) {
        countries[id] = MapCountry.fromJson(id, value);
      }
    });

    final regions = <MapRegion>[];
    final byCountry = <String, List<MapRegion>>{};
    final rawRegions = json['regions'] as List<dynamic>? ?? [];

    for (var index = 0; index < rawRegions.length; index += 1) {
      final value = rawRegions[index];
      if (value is! Map<String, dynamic>) continue;
      final region = MapRegion.fromJson(index, value);
      if (region.country.isEmpty) continue;

      countries.putIfAbsent(
        region.country,
        () => MapCountry(
          id: region.country,
          nameRu: region.country,
          nameEn: region.country,
          continent: '',
          population: 0,
          gdp: 0,
          sovereign: true,
          label: ui.Offset.zero,
          regionCount: 0,
          rings: const [],
          bounds: ui.Rect.zero,
          centroid: ui.Offset.zero,
        ),
      );

      regions.add(region);
      byCountry.putIfAbsent(region.country, () => []).add(region);
    }

    return WorldMapData._(
      regions: regions,
      countries: countries,
      bounds: _parseRect(json['bounds']),
      regionsByCountry: byCountry,
      colorIndex: _colorCountries(countries.keys, regions),
      strategicSites: strategicSites,
      countryProfiles: countryProfiles,
    );
  }

  MapCountry? country(String id) => countries[id];

  List<MapRegion> regionsOf(String countryId) =>
      regionsByCountry[countryId] ?? const [];

  /// Находит регион под точкой в нормализованных координатах.
  ///
  /// При пересечении контуров выбирает регион с меньшим bounding box:
  /// так анклавы и небольшие территории получают приоритет.
  MapRegion? regionAt(ui.Offset point) {
    final cells = _spatialIndex;
    final gx = (point.dx * _gridSize).floor().clamp(0, _gridSize - 1);
    final gy = (point.dy * _gridSize).floor().clamp(0, _gridSize - 1);
    MapRegion? best;
    var bestArea = double.infinity;
    for (final region in cells[gy * _gridSize + gx]) {
      if (!region.bounds.contains(point)) continue;
      if (!region.path.contains(point)) continue;
      final area = region.bounds.width * region.bounds.height;
      if (area < bestArea) {
        best = region;
        bestArea = area;
      }
    }
    return best;
  }

  static const int _gridSize = 64;

  /// Пространственный индекс: регион попадает во все ячейки своего bbox.
  late final List<List<MapRegion>> _spatialIndex = _buildSpatialIndex();

  List<List<MapRegion>> _buildSpatialIndex() {
    final cells = List<List<MapRegion>>.generate(
      _gridSize * _gridSize,
      (_) => <MapRegion>[],
    );
    for (final region in regions) {
      final minX = (region.bounds.left * _gridSize).floor().clamp(
        0,
        _gridSize - 1,
      );
      final maxX = (region.bounds.right * _gridSize).floor().clamp(
        0,
        _gridSize - 1,
      );
      final minY = (region.bounds.top * _gridSize).floor().clamp(
        0,
        _gridSize - 1,
      );
      final maxY = (region.bounds.bottom * _gridSize).floor().clamp(
        0,
        _gridSize - 1,
      );
      for (var y = minY; y <= maxY; y += 1) {
        for (var x = minX; x <= maxX; x += 1) {
          cells[y * _gridSize + x].add(region);
        }
      }
    }
    return cells;
  }
}

/// Жадная раскраска графа стран: соседние страны получают разные индексы.
Map<String, int> _colorCountries(
  Iterable<String> countryIds,
  List<MapRegion> regions,
) {
  final adjacency = <String, Set<String>>{
    for (final id in countryIds) id: <String>{},
  };

  for (final region in regions) {
    final a = region.country;
    for (final neighborIndex in region.neighbors) {
      if (neighborIndex < 0 || neighborIndex >= regions.length) continue;
      final b = regions[neighborIndex].country;
      if (a == b) continue;
      adjacency[a]?.add(b);
      adjacency[b]?.add(a);
    }
  }

  final order = countryIds.toList()
    ..sort(
      (a, b) =>
          (adjacency[b]?.length ?? 0).compareTo(adjacency[a]?.length ?? 0),
    );

  final colors = <String, int>{};
  for (final id in order) {
    final used = <int>{};
    for (final neighbor in adjacency[id] ?? const <String>{}) {
      final color = colors[neighbor];
      if (color != null) used.add(color);
    }
    var color = 0;
    while (used.contains(color)) {
      color += 1;
    }
    colors[id] = color;
  }
  return colors;
}

Map<String, dynamic> _decodeWorld(String source) {
  return jsonDecode(source) as Map<String, dynamic>;
}

ui.Path _buildPath(List<List<double>> rings) {
  final path = ui.Path()..fillType = ui.PathFillType.evenOdd;
  for (final ring in rings) {
    if (ring.length < 6) continue;
    path.moveTo(ring[0], ring[1]);
    for (var index = 2; index < ring.length; index += 2) {
      path.lineTo(ring[index], ring[index + 1]);
    }
    path.close();
  }
  return path;
}

List<List<double>> _parseRings(dynamic value) {
  if (value is! List) return const [];
  final result = <List<double>>[];
  for (final ring in value) {
    if (ring is! List) continue;
    final flat = <double>[];
    for (final coordinate in ring) {
      if (coordinate is num) {
        flat.add(coordinate.toDouble());
      }
    }
    if (flat.length >= 6) result.add(flat);
  }
  return result;
}

ui.Rect _parseRect(dynamic value) {
  if (value is List && value.length >= 4) {
    return ui.Rect.fromLTRB(
      (value[0] as num).toDouble(),
      (value[1] as num).toDouble(),
      (value[2] as num).toDouble(),
      (value[3] as num).toDouble(),
    );
  }
  return ui.Rect.zero;
}

ui.Offset _parseOffset(dynamic value) {
  if (value is List && value.length >= 2) {
    return ui.Offset(
      (value[0] as num).toDouble(),
      (value[1] as num).toDouble(),
    );
  }
  return ui.Offset.zero;
}
