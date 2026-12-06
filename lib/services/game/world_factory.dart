import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:geopolitica_sim/geopolitica_sim.dart';

import '../../features/map/map_data.dart';
import 'capital_coordinates.dart';

enum WorldScenario {
  standard('Стандарт', 'Обычный мир без модификаторов.'),
  regionalCrisis(
    'Региональный кризис',
    'Мир нестабильнее: больше недовольства, армий и напряжённости.',
  ),
  blocConfrontation(
    'Противостояние блоков',
    'Блоки враждебнее, военные расходы выше, разведка активнее.',
  ),
  peaceful(
    'Мирное развитие',
    'Стабильность выше, армии меньше, отношения теплее.',
  );

  const WorldScenario(this.label, this.description);

  final String label;
  final String description;
}

class WorldFactory {
  static WorldState create(
    WorldMapData map,
    String playerCountryId, {
    AiDifficulty difficulty = AiDifficulty.normal,
    NationalAmbition ambition = NationalAmbition.survival,
    WorldScenario scenario = WorldScenario.standard,
  }) {
    final countries = <String, CountryState>{};
    final regionsByCountry = <String, List<MapRegion>>{};
    for (final region in map.regions) {
      regionsByCountry.putIfAbsent(region.country, () => []).add(region);
    }
    final capitals = <String, String>{};
    for (final country in map.countries.values) {
      final owned = regionsByCountry[country.id];
      if (owned == null || owned.isEmpty) continue;
      final capitalId = _capitalFor(country, owned);
      if (capitalId != null) capitals[country.id] = capitalId;
    }
    final regionWeights = <String, double>{};
    final countryWeights = <String, double>{};
    final portRegionsByCountry = <String, Set<String>>{};
    for (final entry in regionsByCountry.entries) {
      final coastal = !isLandlockedCountryId(entry.key);
      final capitalId = capitals[entry.key] ?? '';
      final ports = _portRegions(entry.value, coastal, capitalId);
      portRegionsByCountry[entry.key] = ports;
      var total = 0.0;
      for (final region in entry.value) {
        final capital = region.id == capitalId;
        final port = ports.contains(region.id);
        final weight =
            (capital ? 4.0 : 1.0) *
            (port ? 1.35 : 1.0) *
            (1.0 + (region.index % 5) * 0.08);
        regionWeights[region.id] = weight;
        total += weight;
      }
      countryWeights[entry.key] = total;
    }

    for (final country in map.countries.values) {
      final gdpBn = math.max(0.1, country.gdp / 1000);
      final populationM = math.max(0.01, country.population / 1000000);
      final gdpPerCapita = gdpBn * 1000 / populationM;
      final logIncome = math.log(gdpPerCapita) / math.ln10;

      final stability = (50 + (logIncome - 2) * 12).clamp(35.0, 85.0);
      final infrastructure = (30 + (logIncome - 2) * 20).clamp(10.0, 95.0);
      final tech = (1 + (logIncome - 2) * 2.5).clamp(1.0, 10.0);
      // Не устраиваем выборы во всех демократиях в один день: иначе
      // новостная лента превращается в сорок одинаковых заголовков.
      final electionOffset =
          country.id.codeUnits.fold<int>(0, (sum, code) => sum * 31 + code) %
          365;
      final government = governmentFor(country.id);

      final base = CountryState(
        id: country.id,
        name: country.nameRu,
        continent: country.continent,
        population: populationM,
        gdp: gdpBn,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        researchShare: 0.01,
        debt: gdpBn * 0.4,
        treasury: gdpBn * 0.03,
        stability: stability,
        legitimacy: stability,
        corruption: ((100 - stability) * 0.35).clamp(5.0, 45.0),
        government: government,
        lastElectionDay: -electionOffset,
        eliteSupport: stability,
        infrastructure: infrastructure,
        tech: tech,
        manpower: populationM * 0.005,
        army: populationM * 2,
        sovereign: country.sovereign,
        parentId: parentCountryFor(country.id),
        capitalRegionId: capitals[country.id] ?? '',
        aiProfile: aiProfileFor(20271231, country.id),
      );
      countries[country.id] = base.copyWith(
        leader: leaderFor(country.id, government),
        factions: initialFactions(base),
      );
    }

    final regions = <String, RegionState>{};
    for (final region in map.regions) {
      final country = countries[region.country];
      if (country == null) continue;
      final neighbors = <String>[
        for (final index in region.neighbors)
          if (index >= 0 && index < map.regions.length) map.regions[index].id,
      ];
      final totalWeight = countryWeights[region.country] ?? 1;
      final weight = regionWeights[region.id] ?? 1;
      final capitalId = capitals[region.country] ?? '';
      final capital = region.id == capitalId;
      final coastal = !isLandlockedCountryId(region.country);
      final port =
          portRegionsByCountry[region.country]?.contains(region.id) ?? false;
      final development =
          (country.infrastructure +
                  (capital ? 18 : 0) +
                  (port ? 5 : 0) -
                  (region.index % 7 == 0 ? 4 : 0))
              .clamp(0.0, 100.0);
      regions[region.id] = RegionState(
        id: region.id,
        name: region.name,
        countryId: region.country,
        ownerId: region.country,
        neighbors: neighbors,
        population: country.population * weight / totalWeight,
        gdp: country.gdp * weight / totalWeight,
        unrest: 0,
        fortification: 0,
        development: development,
        isCapital: capital,
        isPort: port,
        isCoastal: coastal,
        terrain: capital ? TerrainType.urban : _terrainFor(region),
      );
    }

    _distributeArmies(regions, countries);
    _assignResources(regions, countries);

    final state = WorldState(
      seed: 20271231,
      day: 0,
      playerCountryId: playerCountryId,
      countries: countries,
      regions: regions,
      news: const [],
      config: EconomyConfig.defaults,
      aiDifficulty: difficulty,
      tutorialDone: false,
      ambition: ambition,
    );
    final seeded = seedInitialAlliances(state);
    return _applyScenario(seeded, scenario);
  }

  /// Точка столицы на карте. Проекция совпадает с world.json:
  /// x — долгота, y — Mercator с обрезкой по широте.
  static Offset? _capitalPointFor(String countryId) {
    final coords = capitalCoordinates[countryId];
    if (coords == null || coords.length < 2) return null;
    final lat = coords[0];
    final lon = coords[1];
    final x = ((lon + 180) / 360).clamp(0.0, 1.0);
    final mercator = math.log(math.tan(math.pi / 4 + lat * math.pi / 360));
    final y = (0.5004 - 0.1601 * mercator).clamp(0.0, 0.7);
    return Offset(x, y);
  }

  /// Столица — ближайший к реальной точке столицы регион.
  ///
  /// Если ближайший регион далеко (например, столица на границе),
  /// выбирается регион, в чей контур попала точка. Старое поведение
  /// (ближайший к label) остаётся только как резерв.
  static String? _capitalFor(MapCountry country, List<MapRegion> owned) {
    if (owned.isEmpty) return null;
    final point = _capitalPointFor(country.id);
    if (point != null) {
      MapRegion? nearest;
      var nearestDistance = double.infinity;
      for (final region in owned) {
        final dx = region.centroid.dx - point.dx;
        final dy = region.centroid.dy - point.dy;
        final distance = dx * dx + dy * dy;
        if (distance < nearestDistance) {
          nearestDistance = distance;
          nearest = region;
        }
      }
      if (nearest != null) {
        final nearestArea = nearest.bounds.width * nearest.bounds.height;
        // Если рядом есть заметно меньший регион (город внутри области),
        // предпочитаем его: Москва, Берлин, Дели.
        MapRegion? smaller;
        var smallerArea = double.infinity;
        for (final region in owned) {
          if (identical(region, nearest)) continue;
          final dx = region.centroid.dx - point.dx;
          final dy = region.centroid.dy - point.dy;
          final distance = dx * dx + dy * dy;
          if (distance > nearestDistance * 3.24) continue;
          final area = region.bounds.width * region.bounds.height;
          if (area > nearestArea * 0.3) continue;
          if (area < smallerArea) {
            smallerArea = area;
            smaller = region;
          }
        }
        if (smaller != null) return smaller.id;
        if (nearestDistance <= 0.006 * 0.006) return nearest.id;
      }
      MapRegion? contained;
      var bestArea = double.infinity;
      for (final region in owned) {
        if (!region.bounds.contains(point)) continue;
        if (!region.path.contains(point)) continue;
        final area = region.bounds.width * region.bounds.height;
        if (area < bestArea) {
          contained = region;
          bestArea = area;
        }
      }
      if (contained != null) return contained.id;
      if (nearest != null) return nearest.id;
    }
    final label = country.label == Offset.zero
        ? country.centroid
        : country.label;
    return _nearestCentroid(owned, label)?.id;
  }

  static MapRegion? _nearestCentroid(List<MapRegion> owned, Offset point) {
    MapRegion? best;
    var bestDistance = double.infinity;
    for (final region in owned) {
      final dx = region.centroid.dx - point.dx;
      final dy = region.centroid.dy - point.dy;
      final distance = dx * dx + dy * dy;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = region;
      }
    }
    return best;
  }

  static Set<String> _portRegions(
    List<MapRegion> regions,
    bool coastal,
    String capitalId,
  ) {
    if (!coastal) return const {};
    final sorted = [...regions]
      ..sort((a, b) {
        final areaA = a.bounds.width * a.bounds.height;
        final areaB = b.bounds.width * b.bounds.height;
        return areaB.compareTo(areaA);
      });
    return {
      if (capitalId.isNotEmpty) capitalId,
      ...sorted.take(2).map((region) => region.id),
    };
  }

  static TerrainType _terrainFor(MapRegion region) {
    var hash = 0;
    for (final code in region.id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return switch (hash % 20) {
      0 || 1 => TerrainType.mountains,
      2 || 3 || 4 => TerrainType.hills,
      5 => TerrainType.desert,
      6 => TerrainType.jungle,
      _ => TerrainType.plains,
    };
  }

  static WorldState _applyScenario(WorldState state, WorldScenario scenario) {
    if (scenario == WorldScenario.standard) return state;

    final countries = <String, CountryState>{};
    for (final entry in state.countries.entries) {
      final country = entry.value;
      final updated = switch (scenario) {
        WorldScenario.regionalCrisis => country.copyWith(
          stability: (country.stability - 8).clamp(0.0, 100.0),
          legitimacy: (country.legitimacy - 6).clamp(0.0, 100.0),
          corruption: (country.corruption + 5).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare + 0.006).clamp(0.01, 0.10),
        ),
        WorldScenario.blocConfrontation => country.copyWith(
          stability: (country.stability - 3).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare + 0.012).clamp(0.01, 0.10),
          intelShare: (country.intelShare + 0.002).clamp(0.002, 0.02),
        ),
        WorldScenario.peaceful => country.copyWith(
          stability: (country.stability + 6).clamp(0.0, 100.0),
          legitimacy: (country.legitimacy + 4).clamp(0.0, 100.0),
          corruption: (country.corruption - 3).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare - 0.005).clamp(0.01, 0.10),
        ),
        WorldScenario.standard => country,
      };
      countries[entry.key] = updated;
    }

    final relationDelta = switch (scenario) {
      WorldScenario.regionalCrisis => -8,
      WorldScenario.blocConfrontation => -20,
      WorldScenario.peaceful => 8,
      WorldScenario.standard => 0,
    };
    final relations = <String, int>{
      for (final entry in state.relations.entries)
        entry.key: (entry.value + relationDelta).clamp(-100, 100),
    };
    // Сценарий должен быть заметен игроку: меняем его отношения со всеми,
    // не раздувая сохранение полным графом отношений.
    for (final id in state.countries.keys) {
      if (id == state.playerCountryId) continue;
      final key = relationKey(state.playerCountryId, id);
      relations[key] =
          (relationBetween(state, state.playerCountryId, id) + relationDelta)
              .clamp(-100, 100);
    }

    final regions = <String, RegionState>{};
    for (final entry in state.regions.entries) {
      final region = entry.value;
      regions[entry.key] = scenario == WorldScenario.regionalCrisis
          ? region.copyWith(unrest: (region.unrest + 8).clamp(0.0, 100.0))
          : region;
    }

    return state.copyWith(
      countries: countries,
      relations: relations,
      regions: regions,
    );
  }

  /// Восстанавливает признак суверенитета для старых сейвов.
  static WorldState attachCountryMetadata(WorldState state, WorldMapData map) {
    var changed = false;
    final countries = <String, CountryState>{...state.countries};
    for (final entry in state.countries.entries) {
      final meta = map.country(entry.key);
      if (meta == null) continue;
      var country = entry.value;
      final parentId = parentCountryFor(entry.key);
      if (country.parentId != parentId) {
        country = country.copyWith(parentId: parentId);
        changed = true;
      }
      if (meta.sovereign != country.sovereign) {
        country = country.copyWith(sovereign: meta.sovereign);
        changed = true;
      }
      if (country.capitalRegionId.isEmpty) {
        final owned = map.regionsOf(entry.key);
        if (owned.isNotEmpty) {
          country = country.copyWith(capitalRegionId: owned.first.id);
          changed = true;
        }
      } else {
        final owned = map.regionsOf(entry.key);
        final capitalId = owned.isEmpty ? null : _capitalFor(meta, owned);
        if (capitalId != null && capitalId != country.capitalRegionId) {
          country = country.copyWith(capitalRegionId: capitalId);
          changed = true;
        }
      }
      // Старые сохранения начинали все выборы в один день. Разносим их
      // при загрузке, чтобы лента новостей не превращалась в спам.
      if (country.government == GovernmentType.democracy &&
          country.lastElectionDay == 0) {
        final offset =
            entry.key.codeUnits.fold<int>(0, (sum, code) => sum * 31 + code) %
            365;
        country = country.copyWith(lastElectionDay: -offset);
        changed = true;
      }
      if (country.leader.isEmpty) {
        country = country.copyWith(
          leader: leaderFor(entry.key, country.government),
        );
        changed = true;
      }
      if (country.factions.isEmpty) {
        country = country.copyWith(factions: initialFactions(country));
        changed = true;
      }
      if (!identical(country, entry.value)) {
        countries[entry.key] = country;
      }
    }
    final regions = <String, RegionState>{...state.regions};
    var regionsChanged = false;
    for (final entry in state.regions.entries) {
      final country = countries[entry.value.ownerId];
      if (country == null) continue;
      final capital = country.capitalRegionId == entry.key;
      final coastal = !isLandlockedCountryId(country.id);
      final port = capital && coastal;
      final region = entry.value;
      if (region.isCapital != capital ||
          region.isCoastal != coastal ||
          (port && !region.isPort)) {
        regions[entry.key] = region.copyWith(
          isCapital: capital,
          isCoastal: coastal,
          isPort: port || region.isPort,
        );
        regionsChanged = true;
      }
    }
    return changed || regionsChanged
        ? state.copyWith(
            countries: countries,
            regions: regionsChanged ? regions : null,
          )
        : state;
  }

  /// Восстанавливает соседство регионов для старых сейвов без поля neighbors.
  static WorldState attachNeighbors(WorldState state, WorldMapData map) {
    final byId = <String, MapRegion>{
      for (final region in map.regions) region.id: region,
    };
    var changed = false;
    final regions = <String, RegionState>{...state.regions};
    for (final entry in state.regions.entries) {
      final mapRegion = byId[entry.key];
      if (mapRegion == null || entry.value.neighbors.isNotEmpty) continue;
      final neighbors = <String>[
        for (final index in mapRegion.neighbors)
          if (index >= 0 && index < map.regions.length) map.regions[index].id,
      ];
      if (neighbors.isEmpty) continue;
      regions[entry.key] = entry.value.copyWith(neighbors: neighbors);
      changed = true;
    }
    return changed ? state.copyWith(regions: regions) : state;
  }

  /// Для старых сейвов: армия из населения и гарнизоны по регионам.
  static WorldState ensureArmies(WorldState state) {
    final anyTroops = state.regions.values.any((region) => region.troops > 0);
    final regions = <String, RegionState>{...state.regions};
    final countries = <String, CountryState>{...state.countries};
    var changed = false;

    for (final entry in state.countries.entries) {
      var country = entry.value;
      if (country.collapsed) continue;
      if (country.army <= 0) {
        country = country.copyWith(army: country.population * 2);
        changed = true;
      }
      final owned = regions.values
          .where((region) => region.ownerId == country.id)
          .toList(growable: false);
      if (!anyTroops && owned.isNotEmpty) {
        final per = country.army / owned.length;
        for (final region in owned) {
          regions[region.id] = region.copyWith(troops: per);
        }
        changed = true;
      }
      countries[country.id] = country;
    }

    return changed
        ? state.copyWith(countries: countries, regions: regions)
        : state;
  }

  /// Привязывает ресурсные сектора к конкретным регионам. При захвате
  /// региона ресурс переходит к новому владельцу вместе с землёй.
  static void _assignResources(
    Map<String, RegionState> regions,
    Map<String, CountryState> countries,
  ) {
    for (final country in countries.values) {
      final exports = resourceExports(country.id).toList(growable: false);
      if (exports.isEmpty) continue;
      final owned =
          regions.values
              .where((region) => region.ownerId == country.id)
              .toList(growable: false)
            ..sort((a, b) => a.id.compareTo(b.id));
      if (owned.isEmpty) continue;
      final used = <String>{};
      for (var index = 0; index < exports.length; index += 1) {
        final kind = exports[index];
        var regionIndex =
            (country.id.codeUnits.fold<int>(0, (sum, code) => sum * 31 + code) +
                kind.index * 5 +
                index) %
            owned.length;
        for (var attempt = 0; attempt < owned.length; attempt += 1) {
          final region = owned[regionIndex];
          if (!used.contains(region.id) && region.resource == null) {
            used.add(region.id);
            regions[region.id] = region.copyWith(resource: kind);
            break;
          }
          regionIndex = (regionIndex + 1) % owned.length;
        }
      }
    }
  }

  static void _distributeArmies(
    Map<String, RegionState> regions,
    Map<String, CountryState> countries,
  ) {
    final byCountry = <String, List<String>>{};
    for (final region in regions.values) {
      byCountry.putIfAbsent(region.countryId, () => []).add(region.id);
    }
    for (final entry in byCountry.entries) {
      final country = countries[entry.key];
      if (country == null || entry.value.isEmpty) continue;
      final per = country.army / entry.value.length;
      for (final regionId in entry.value) {
        final region = regions[regionId];
        if (region == null) continue;
        regions[regionId] = region.copyWith(troops: per);
      }
    }
  }
}
