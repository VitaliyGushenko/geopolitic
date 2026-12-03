import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';

import '../../features/map/map_data.dart';

class WorldFactory {
  static WorldState create(WorldMapData map, String playerCountryId) {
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
        population: populationM,
        gdp: gdpBn,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        debt: gdpBn * 0.4,
        treasury: gdpBn * 0.02,
        stability: stability,
        infrastructure: infrastructure,
        tech: tech,
        manpower: populationM * 0.005,
      );
    }

    final regions = <String, RegionState>{};
    for (final region in map.regions) {
      final country = countries[region.country];
      if (country == null) continue;
      final count = math.max(1, map.regionsOf(region.country).length);
      regions[region.id] = RegionState(
        id: region.id,
        name: region.name,
        countryId: region.country,
        ownerId: region.country,
        population: country.population / count,
        gdp: country.gdp / count,
        unrest: 0,
        fortification: 0,
      );
    }

    return WorldState(
      seed: 20271231,
      day: 0,
      playerCountryId: playerCountryId,
      countries: countries,
      regions: regions,
      news: const [],
      config: EconomyConfig.defaults,
    );
  }
}
