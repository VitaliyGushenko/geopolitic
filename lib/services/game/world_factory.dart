import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';

import '../../features/map/map_data.dart';

class WorldFactory {
  static WorldState create(
    WorldMapData map,
    String playerCountryId, {
    AiDifficulty difficulty = AiDifficulty.normal,
    NationalAmbition ambition = NationalAmbition.survival,
  }) {
    final countries = <String, CountryState>{};

    for (final country in map.countries.values) {
      final gdpBn = math.max(0.1, country.gdp / 1000);
      final populationM = math.max(0.01, country.population / 1000000);
      final gdpPerCapita = gdpBn * 1000 / populationM;
      final logIncome = math.log(gdpPerCapita) / math.ln10;

      final stability = (50 + (logIncome - 2) * 12).clamp(35.0, 85.0);
      final infrastructure = (30 + (logIncome - 2) * 20).clamp(10.0, 95.0);
      final tech = (1 + (logIncome - 2) * 2.5).clamp(1.0, 10.0);

      countries[country.id] = CountryState(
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
        debt: gdpBn * 0.4,
        treasury: gdpBn * 0.03,
        stability: stability,
        infrastructure: infrastructure,
        tech: tech,
        manpower: populationM * 0.005,
        army: populationM * 2,
        aiProfile: aiProfileFor(20271231, country.id),
      );
    }

    final regions = <String, RegionState>{};
    for (final region in map.regions) {
      final country = countries[region.country];
      if (country == null) continue;
      final count = math.max(1, map.regionsOf(region.country).length);
      final neighbors = <String>[
        for (final index in region.neighbors)
          if (index >= 0 && index < map.regions.length) map.regions[index].id,
      ];
      regions[region.id] = RegionState(
        id: region.id,
        name: region.name,
        countryId: region.country,
        ownerId: region.country,
        neighbors: neighbors,
        population: country.population / count,
        gdp: country.gdp / count,
        unrest: 0,
        fortification: 0,
      );
    }

    _distributeArmies(regions, countries);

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
    return seedInitialAlliances(state);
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
