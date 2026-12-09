import 'dart:convert';
import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';

/// Синтетический мир, близкий по размеру к реальной карте.
WorldState buildWorld({int countries = 160, int regionsPerCountry = 5}) {
  final random = math.Random(42);
  final countryStates = <String, CountryState>{};
  final regionStates = <String, RegionState>{};
  for (var index = 0; index < countries; index += 1) {
    final id = 'C${index.toString().padLeft(3, '0')}';
    final gdp = 50 + random.nextDouble() * 2500;
    final population = 5 + random.nextDouble() * 250;
    countryStates[id] = CountryState(
      id: id,
      name: id,
      continent: index.isEven ? 'Europe' : 'Asia',
      population: population,
      gdp: gdp,
      taxRate: 0.28,
      militaryShare: 0.02,
      socialShare: 0.12,
      intelShare: 0.005,
      infraShare: 0.03,
      debt: gdp * 0.45,
      treasury: gdp * 0.05,
      stability: 60 + random.nextDouble() * 20,
      infrastructure: 40 + random.nextDouble() * 30,
      tech: 2 + random.nextDouble() * 8,
      manpower: population * 0.005,
      army: 30 + random.nextDouble() * 300,
    );
    for (var region = 0; region < regionsPerCountry; region += 1) {
      final regionId = '$id-$region';
      regionStates[regionId] = RegionState(
        id: regionId,
        name: regionId,
        countryId: id,
        ownerId: id,
        population: population / regionsPerCountry,
        gdp: gdp / regionsPerCountry,
        unrest: random.nextDouble() * 10,
        fortification: 0,
      );
    }
  }
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'C000',
    countries: countryStates,
    regions: regionStates,
    news: const [],
    config: EconomyConfig.defaults,
  );
}

void main() {
  var state = buildWorld();
  for (var day = 0; day < 30; day += 1) {
    state = advanceDay(state).state;
  }

  const days = 90;
  final times = <int>[];
  final watch = Stopwatch()..start();
  for (var day = 0; day < days; day += 1) {
    final dayWatch = Stopwatch()..start();
    state = advanceDay(state).state;
    dayWatch.stop();
    times.add(dayWatch.elapsedMicroseconds);
  }
  watch.stop();
  times.sort();
  final average = watch.elapsedMicroseconds / days / 1000;
  final median = times[times.length ~/ 2] / 1000;
  final p90 = times[(times.length * 0.9).floor()] / 1000;

  final encodeWatch = Stopwatch()..start();
  final encoded = jsonEncode(state.toJson());
  encodeWatch.stop();

  // ignore: avoid_print
  print(
    'countries=${state.countries.length} regions=${state.regions.length} '
    'avg=${average.toStringAsFixed(1)}ms '
    'median=${median.toStringAsFixed(1)}ms '
    'p90=${p90.toStringAsFixed(1)}ms '
    'save=${(encoded.length / 1024).toStringAsFixed(0)}KB '
    'encode=${encodeWatch.elapsedMilliseconds}ms',
  );
}
