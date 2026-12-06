import 'dart:convert';

import 'package:flutter/services.dart';

/// Реальная столица или морской порт, привязанные к региону карты.
class StrategicSite {
  const StrategicSite({
    required this.name,
    required this.lat,
    required this.lon,
    required this.regionId,
    this.size = '',
  });

  final String name;
  final double lat;
  final double lon;
  final String regionId;
  final String size;

  factory StrategicSite.fromJson(Map<String, dynamic> json) {
    return StrategicSite(
      name: json['name']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lon: (json['lon'] as num?)?.toDouble() ?? 0,
      regionId: json['regionId']?.toString() ?? '',
      size: json['size']?.toString() ?? '',
    );
  }
}

/// Профиль региона: население, экономика, рельеф и стратегические признаки.
class RegionProfile {
  const RegionProfile({
    required this.populationWeight,
    required this.gdpWeight,
    required this.urbanization,
    required this.terrain,
    required this.isCoastal,
    required this.isCapital,
    required this.isPort,
    required this.cityName,
    required this.cityPopulation,
  });

  final double populationWeight;
  final double gdpWeight;
  final double urbanization;
  final String terrain;
  final bool isCoastal;
  final bool isCapital;
  final bool isPort;
  final String cityName;
  final int cityPopulation;

  factory RegionProfile.fromJson(Map<String, dynamic> json) {
    return RegionProfile(
      populationWeight:
          (json['populationWeight'] as num?)?.toDouble() ?? 1,
      gdpWeight: (json['gdpWeight'] as num?)?.toDouble() ?? 1,
      urbanization: (json['urbanization'] as num?)?.toDouble() ?? 0.1,
      terrain: json['terrain']?.toString() ?? 'plains',
      isCoastal: json['isCoastal'] == true,
      isCapital: json['isCapital'] == true,
      isPort: json['isPort'] == true,
      cityName: json['cityName']?.toString() ?? '',
      cityPopulation: (json['cityPopulation'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Набор стратегических данных карты.
///
/// Файл собирается офлайн скриптом `tool/map/build_strategic_sites.js`
/// из Natural Earth, NGA World Port Index и координат столиц.
class StrategicSites {
  const StrategicSites({
    required this.capitals,
    required this.ports,
    required this.regions,
  });

  final Map<String, StrategicSite> capitals;
  final Map<String, List<StrategicSite>> ports;
  final Map<String, RegionProfile> regions;

  factory StrategicSites.fromJson(Map<String, dynamic> json) {
    final capitals = <String, StrategicSite>{};
    final ports = <String, List<StrategicSite>>{};
    final regions = <String, RegionProfile>{};

    final rawCapitals = json['capitals'] as Map<String, dynamic>? ?? {};
    rawCapitals.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        capitals[key] = StrategicSite.fromJson(value);
      }
    });

    final rawPorts = json['ports'] as Map<String, dynamic>? ?? {};
    rawPorts.forEach((key, value) {
      if (value is List) {
        ports[key] = [
          for (final item in value)
            if (item is Map<String, dynamic>) StrategicSite.fromJson(item),
        ];
      }
    });

    final rawRegions = json['regions'] as Map<String, dynamic>? ?? {};
    rawRegions.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        regions[key] = RegionProfile.fromJson(value);
      }
    });

    return StrategicSites(capitals: capitals, ports: ports, regions: regions);
  }

  static Future<StrategicSites?> load() async {
    try {
      final source = await rootBundle.loadString(
        'assets/map/strategic_sites.json',
      );
      final json = jsonDecode(source);
      if (json is! Map<String, dynamic>) return null;
      return StrategicSites.fromJson(json);
    } catch (_) {
      // Карта остаётся играбельной: при отсутствии файла используются
      // резервные веса и страновые признаки.
      return null;
    }
  }

  StrategicSite? capitalOf(String countryId) => capitals[countryId];

  List<StrategicSite> portsOf(String countryId) =>
      ports[countryId] ?? const [];

  RegionProfile? regionOf(String regionId) => regions[regionId];

  /// Все регионы, которые являются столичными или портовыми.
  Set<String> get strategicRegionIds => {
    for (final site in capitals.values) site.regionId,
    for (final list in ports.values)
      for (final site in list) site.regionId,
  };
}
