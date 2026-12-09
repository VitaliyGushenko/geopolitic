import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

WorldMapData _loadMap() {
  final source = File('assets/map/world.json').readAsStringSync();
  return WorldMapData.fromJson(jsonDecode(source) as Map<String, dynamic>);
}

/// Синтетический мир размером с реальную карту: движок должен считать день
/// быстрее 50 мс без накладных расходов Flutter-теста на загрузку карты.
sim.WorldState _benchmarkWorld({
  int countries = 160,
  int regionsPerCountry = 5,
}) {
  final random = math.Random(42);
  final countryStates = <String, sim.CountryState>{};
  final regionStates = <String, sim.RegionState>{};
  for (var index = 0; index < countries; index += 1) {
    final id = 'C${index.toString().padLeft(3, '0')}';
    final gdp = 50 + random.nextDouble() * 2500;
    final population = 5 + random.nextDouble() * 250;
    countryStates[id] = sim.CountryState(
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
      regionStates[regionId] = sim.RegionState(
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
  return sim.WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'C000',
    countries: countryStates,
    regions: regionStates,
    news: const [],
    config: sim.EconomyConfig.defaults,
  );
}

void main() {
  test('движок укладывает день мира в бюджет 50 мс', () {
    var state = _benchmarkWorld();
    for (var day = 0; day < 30; day += 1) {
      state = sim.advanceDay(state).state;
    }

    const days = 60;
    final times = <int>[];
    final watch = Stopwatch()..start();
    for (var day = 0; day < days; day += 1) {
      final dayWatch = Stopwatch()..start();
      state = sim.advanceDay(state).state;
      dayWatch.stop();
      times.add(dayWatch.elapsedMicroseconds);
    }
    watch.stop();
    times.sort();
    final average = watch.elapsedMicroseconds / days / 1000;
    final median = times[times.length ~/ 2] / 1000;
    expect(
      average,
      lessThan(50),
      reason: 'средний день занял ${average.toStringAsFixed(1)} мс',
    );
    expect(
      median,
      lessThan(50),
      reason: 'медианный день занял ${median.toStringAsFixed(1)} мс',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('сохранение укладывается в 1,5 с и не раздувается', () {
    final map = _loadMap();
    var state = WorldFactory.create(map, 'DEU');
    for (var day = 0; day < 30; day += 1) {
      state = sim.advanceDay(state).state;
    }

    final encodeWatch = Stopwatch()..start();
    final encoded = jsonEncode(state.toJson());
    encodeWatch.stop();
    expect(
      encodeWatch.elapsedMilliseconds,
      lessThan(1500),
      reason: 'сохранение мира должно собираться быстрее 1,5 с',
    );

    final decodeWatch = Stopwatch()..start();
    final restored = sim.WorldState.fromJson(
      jsonDecode(encoded) as Map<String, dynamic>,
    );
    decodeWatch.stop();
    expect(
      decodeWatch.elapsedMilliseconds,
      lessThan(1500),
      reason: 'загрузка сохранения должна укладываться в 1,5 с',
    );
    expect(restored.day, state.day);
    expect(restored.playerCountryId, state.playerCountryId);
    expect(
      encoded.length,
      lessThan(16 * 1024 * 1024),
      reason: 'сохранение не должно превышать 16 МБ',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
