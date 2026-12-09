import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';

import '../../features/map/map_data.dart';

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
    GameChallenge challenge = GameChallenge.none,
    int? horizonDays,
    int? seed,
  }) {
    final effectiveSeed = seed ?? 20271231;
    final sites = map.strategicSites;
    final countries = <String, CountryState>{};
    final regionsByCountry = <String, List<MapRegion>>{};
    for (final region in map.regions) {
      regionsByCountry.putIfAbsent(region.country, () => []).add(region);
    }
    final populationWeights = <String, double>{};
    final gdpWeights = <String, double>{};
    final countryPopulationWeights = <String, double>{};
    final countryGdpWeights = <String, double>{};
    for (final entry in regionsByCountry.entries) {
      var populationTotal = 0.0;
      var gdpTotal = 0.0;
      for (final region in entry.value) {
        final profile = sites?.regionOf(region.id);
        final populationWeight =
            profile?.populationWeight ?? (1.0 + (region.index % 5) * 0.08);
        final gdpWeight = profile?.gdpWeight ?? populationWeight;
        populationWeights[region.id] = populationWeight;
        gdpWeights[region.id] = gdpWeight;
        populationTotal += populationWeight;
        gdpTotal += gdpWeight;
      }
      countryPopulationWeights[entry.key] = populationTotal;
      countryGdpWeights[entry.key] = gdpTotal;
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
      final partySupport = _partySupportFor(
        government,
        stability,
        gdpPerCapita,
        0.12,
      );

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
        aiProfile: aiProfileFor(effectiveSeed, country.id),
        sectorShares: _sectorSharesFor(country.id, gdpPerCapita),
        inflation: (2 + (100 - stability) * 0.12).clamp(1.0, 25.0),
        unemployment: (5 + (100 - stability) * 0.15).clamp(3.0, 30.0),
        inequality:
            (0.25 +
                    (100 - stability) * 0.002 +
                    (gdpPerCapita < 5000 ? 0.15 : 0))
                .clamp(0.15, 0.75),
        researchFocus: ResearchFocus.balanced,
        reputation: 50,
        partySupport: partySupport,
        armyComposition: _armyCompositionFor(
          tech,
          coastal: !isLandlockedCountryId(country.id),
        ),
      );
      countries[country.id] = base.copyWith(
        leader: leaderFor(country.id, government),
        factions: initialFactions(base),
        coalition: _coalitionFor(partySupport),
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
      final profile = sites?.regionOf(region.id);
      final populationTotal = countryPopulationWeights[region.country] ?? 1;
      final gdpTotal = countryGdpWeights[region.country] ?? 1;
      final populationWeight = populationWeights[region.id] ?? 1;
      final gdpWeight = gdpWeights[region.id] ?? populationWeight;
      final development = profile == null
          ? (country.infrastructure - (region.index % 7 == 0 ? 4 : 0)).clamp(
              0.0,
              100.0,
            )
          : (country.infrastructure * 0.25 + profile.urbanization * 100 * 0.75)
                .clamp(0.0, 100.0);
      regions[region.id] = RegionState(
        id: region.id,
        name: region.name,
        countryId: region.country,
        ownerId: region.country,
        neighbors: neighbors,
        population: country.population * populationWeight / populationTotal,
        gdp: country.gdp * gdpWeight / gdpTotal,
        unrest: 0,
        fortification: 0,
        development: development,
        isCapital: profile?.isCapital ?? false,
        isPort: profile?.isPort ?? false,
        isCoastal: profile?.isCoastal ?? false,
        terrain: profile == null
            ? _terrainFor(region)
            : TerrainType.fromCode(profile.terrain),
        cityName: profile?.cityName ?? '',
        cityPopulation: profile?.cityPopulation ?? 0,
        mapX: region.centroid.dx,
        mapY: region.centroid.dy,
      );
    }

    // Столица страны всегда указывает на конкретный регион карты.
    if (sites != null) {
      for (final entry in countries.entries.toList(growable: false)) {
        final capital = sites.capitalOf(entry.key);
        if (capital == null || capital.regionId.isEmpty) continue;
        countries[entry.key] = entry.value.copyWith(
          capitalRegionId: capital.regionId,
        );
      }
    }

    _distributeArmies(regions, countries);
    _assignResources(regions, countries);

    final state = WorldState(
      seed: effectiveSeed,
      day: 0,
      playerCountryId: playerCountryId,
      countries: countries,
      regions: regions,
      news: const [],
      config: EconomyConfig.defaults,
      aiDifficulty: difficulty,
      tutorialDone: false,
      ambition: ambition,
      challenge: challenge,
      horizonDays: horizonDays ?? challenge.horizonDays,
      scenarioCode: scenario.name,
    );
    final seeded = refineAiProfiles(seedInitialAlliances(state));
    return _applyChallenge(_applyScenario(seeded, scenario), challenge);
  }

  static Map<String, double> _sectorSharesFor(
    String countryId,
    double gdpPerCapita,
  ) {
    final exports = resourceExports(countryId);
    var agriculture = gdpPerCapita < 4000
        ? 0.30
        : gdpPerCapita < 15000
        ? 0.14
        : 0.04;
    var energy = 0.08;
    var industry = gdpPerCapita < 4000
        ? 0.18
        : gdpPerCapita < 15000
        ? 0.24
        : 0.20;
    var services = gdpPerCapita < 4000
        ? 0.38
        : gdpPerCapita < 15000
        ? 0.45
        : 0.55;
    var technology = gdpPerCapita < 4000
        ? 0.06
        : gdpPerCapita < 15000
        ? 0.09
        : 0.16;
    if (exports.contains(ResourceKind.energy)) energy += 0.08;
    if (exports.contains(ResourceKind.food)) agriculture += 0.06;
    if (exports.contains(ResourceKind.metals)) industry += 0.04;
    if (exports.contains(ResourceKind.technology)) technology += 0.05;
    return _normalizedShares({
      'agriculture': agriculture,
      'energy': energy,
      'industry': industry,
      'services': services,
      'technology': technology,
    });
  }

  static Map<String, double> _normalizedShares(Map<String, double> raw) {
    final total = raw.values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return raw;
    return {
      for (final entry in raw.entries)
        entry.key: (entry.value / total).clamp(0.01, 0.90),
    };
  }

  static Map<String, double> _partySupportFor(
    GovernmentType government,
    double stability,
    double gdpPerCapita,
    double socialShare,
  ) {
    final raw = <String, double>{
      PoliticalParty.order.code: 24 + (100 - stability) * 0.15,
      PoliticalParty.business.code: 22 + (gdpPerCapita / 5000).clamp(0, 12),
      PoliticalParty.social.code: 22 + socialShare * 60,
      PoliticalParty.regional.code: 18 + (100 - stability) * 0.08,
      PoliticalParty.green.code:
          8 +
          (government == GovernmentType.democracy ? 6 : 0) +
          (gdpPerCapita / 8000).clamp(0, 8),
    };
    return _normalizedShares(raw);
  }

  static List<String> _coalitionFor(Map<String, double> support) {
    final sorted = support.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.isEmpty) return const [];
    final coalition = <String>[sorted.first.key];
    var total = sorted.first.value;
    for (final entry in sorted.skip(1)) {
      if (total >= 50) break;
      if (entry.value < 8) break;
      coalition.add(entry.key);
      total += entry.value;
    }
    return coalition;
  }

  static Map<String, double> _armyCompositionFor(
    double tech, {
    required bool coastal,
  }) {
    final air = (0.04 + tech * 0.006).clamp(0.03, 0.12);
    final navy = coastal ? (0.03 + tech * 0.004).clamp(0.02, 0.10) : 0.0;
    final armor = (0.14 + tech * 0.008).clamp(0.10, 0.24);
    final artillery = (0.12 + tech * 0.004).clamp(0.10, 0.18);
    final infantry = (1 - air - navy - armor - artillery).clamp(0.35, 0.70);
    return _normalizedShares({
      'infantry': infantry,
      'armor': armor,
      'artillery': artillery,
      'air': air,
      'navy': navy,
    });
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

  static WorldState _applyChallenge(WorldState state, GameChallenge challenge) {
    if (challenge == GameChallenge.none ||
        challenge == GameChallenge.smallPower ||
        challenge == GameChallenge.pacifist ||
        challenge == GameChallenge.shortShift ||
        challenge == GameChallenge.marathon) {
      return state;
    }

    final playerId = state.playerCountryId;
    final player = state.player;
    final countries = <String, CountryState>{...state.countries};
    final relations = <String, int>{...state.relations};
    final alliances = [...state.alliances];
    final sanctions = [...state.sanctions];
    final ranked =
        state.countries.values
            .where(
              (country) =>
                  country.id != playerId &&
                  country.sovereign &&
                  !country.collapsed,
            )
            .toList(growable: false)
          ..sort((a, b) => b.gdp.compareTo(a.gdp));

    switch (challenge) {
      case GameChallenge.debtLoop:
        countries[playerId] = player.copyWith(
          debt: player.gdp * 1.2,
          treasury: math.max(0, player.treasury * 0.3),
        );
        break;
      case GameChallenge.isolation:
        for (final country in ranked.take(10)) {
          relations[relationKey(playerId, country.id)] = -35;
        }
        alliances.removeWhere((alliance) => alliance.involves(playerId));
        break;
      case GameChallenge.armsRace:
        for (final entry in countries.entries) {
          final country = entry.value;
          final extra = entry.key == playerId ? 0.02 : 0.012;
          countries[entry.key] = country.copyWith(
            militaryShare: (country.militaryShare + extra).clamp(0.01, 0.12),
            army: country.army * 1.12,
          );
        }
        for (final country in ranked.take(6)) {
          final key = relationKey(playerId, country.id);
          relations[key] = (relationBetween(state, playerId, country.id) - 12)
              .clamp(-100, 100);
        }
        break;
      case GameChallenge.underSanctions:
        for (final country in ranked.take(5)) {
          sanctions.add(
            Sanction(
              senderId: country.id,
              targetId: playerId,
              startDay: 0,
              expiresDay: 365,
              severity: 2,
            ),
          );
        }
        break;
      case GameChallenge.none:
      case GameChallenge.smallPower:
      case GameChallenge.pacifist:
      case GameChallenge.shortShift:
      case GameChallenge.marathon:
        break;
    }

    return state.copyWith(
      countries: countries,
      relations: relations,
      alliances: alliances,
      sanctions: sanctions,
    );
  }

  /// Восстанавливает метаданные стран и стратегические признаки регионов
  /// для старых сохранений: суверенитет, столицу, порты, берег, рельеф.
  static WorldState attachCountryMetadata(WorldState state, WorldMapData map) {
    final sites = map.strategicSites;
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
      final capital = sites?.capitalOf(entry.key);
      if (capital != null && capital.regionId.isNotEmpty) {
        if (country.capitalRegionId != capital.regionId) {
          country = country.copyWith(capitalRegionId: capital.regionId);
          changed = true;
        }
      } else if (sites == null && country.capitalRegionId.isNotEmpty) {
        country = country.copyWith(capitalRegionId: '');
        changed = true;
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
      final profile = sites?.regionOf(entry.key);
      final region = entry.value;
      final isCapital = profile?.isCapital ?? false;
      final isPort = profile?.isPort ?? false;
      final coastal =
          profile?.isCoastal ?? (!isLandlockedCountryId(region.ownerId));
      final terrain = profile == null
          ? region.terrain
          : TerrainType.fromCode(profile.terrain);
      final cityName = profile?.cityName ?? region.cityName;
      final cityPopulation = profile?.cityPopulation ?? region.cityPopulation;
      if (region.isCapital != isCapital ||
          region.isPort != isPort ||
          region.isCoastal != coastal ||
          region.terrain != terrain ||
          region.cityName != cityName ||
          region.cityPopulation != cityPopulation) {
        regions[entry.key] = region.copyWith(
          isCapital: isCapital,
          isPort: isPort,
          isCoastal: coastal,
          terrain: terrain,
          cityName: cityName,
          cityPopulation: cityPopulation,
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
      final owned = regions.values
          .where((region) => region.ownerId == country.id)
          .toList(growable: false);
      if (owned.isEmpty) continue;
      final used = <String>{};
      for (final kind in exports) {
        final candidates =
            owned
                .where((region) => !used.contains(region.id))
                .toList(growable: false)
              ..sort((a, b) {
                final byScore = _resourceScore(
                  b,
                  kind,
                ).compareTo(_resourceScore(a, kind));
                if (byScore != 0) return byScore;
                return a.id.compareTo(b.id);
              });
        if (candidates.isEmpty) break;
        final region = candidates.first;
        used.add(region.id);
        regions[region.id] = region.copyWith(resource: kind);
      }
    }
  }

  static double _resourceScore(RegionState region, ResourceKind kind) {
    final population = math.max(0.01, region.population);
    switch (kind) {
      case ResourceKind.energy:
        final terrain = switch (region.terrain) {
          TerrainType.desert => 0.6,
          TerrainType.plains => 0.35,
          TerrainType.hills => 0.1,
          _ => 0.0,
        };
        return terrain + 1 / (1 + population) + (region.isCoastal ? 0.05 : 0);
      case ResourceKind.food:
        final terrain = switch (region.terrain) {
          TerrainType.plains => 0.6,
          TerrainType.jungle => 0.4,
          TerrainType.hills => 0.15,
          TerrainType.desert => -0.5,
          _ => 0.0,
        };
        return terrain + population / 50 + (region.isCoastal ? 0.05 : 0);
      case ResourceKind.metals:
        final terrain = switch (region.terrain) {
          TerrainType.mountains => 0.7,
          TerrainType.hills => 0.45,
          TerrainType.desert => 0.2,
          _ => 0.0,
        };
        return terrain + 1 / (1 + population) + region.development / 300;
      case ResourceKind.technology:
        final terrain = switch (region.terrain) {
          TerrainType.urban => 0.8,
          TerrainType.plains => 0.2,
          _ => 0.0,
        };
        return terrain +
            region.development / 100 +
            population / 40 +
            (region.isCapital ? 0.5 : 0);
    }
  }

  static void _distributeArmies(
    Map<String, RegionState> regions,
    Map<String, CountryState> countries,
  ) {
    final byCountry = <String, List<String>>{};
    for (final region in regions.values) {
      byCountry.putIfAbsent(region.ownerId, () => []).add(region.id);
    }
    for (final entry in byCountry.entries) {
      final country = countries[entry.key];
      if (country == null || entry.value.isEmpty) continue;
      final weights = <String, double>{};
      var totalWeight = 0.0;
      for (final regionId in entry.value) {
        final region = regions[regionId];
        if (region == null) continue;
        final bordersOther = region.neighbors.any((neighborId) {
          final neighbor = regions[neighborId];
          return neighbor != null && neighbor.ownerId != country.id;
        });
        final weight =
            math.max(0.01, region.population) *
            (region.isCapital ? 0.7 : 1.0) *
            (region.isPort ? 0.9 : 1.0) *
            (bordersOther ? 2.0 : 1.0);
        weights[regionId] = weight;
        totalWeight += weight;
      }
      if (totalWeight <= 0) continue;
      for (final regionId in entry.value) {
        final region = regions[regionId];
        if (region == null) continue;
        final weight = weights[regionId] ?? 0;
        regions[regionId] = region.copyWith(
          troops: country.army * weight / totalWeight,
        );
      }
    }
  }
}
