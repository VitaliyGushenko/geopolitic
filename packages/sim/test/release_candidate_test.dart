import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

/// Небольшой, но живой мир для финальных прогонов без тяжёлой карты.
WorldState releaseWorld(AiDifficulty difficulty) {
  final random = math.Random(7);
  final countries = <String, CountryState>{};
  final regions = <String, RegionState>{};
  for (var index = 0; index < 90; index += 1) {
    final id = 'R${index.toString().padLeft(3, '0')}';
    final gdp = 180 + random.nextDouble() * 900;
    final population = 10 + random.nextDouble() * 60;
    countries[id] = CountryState(
      id: id,
      name: id,
      continent: index.isEven ? 'Europe' : 'Asia',
      population: population,
      gdp: gdp,
      taxRate: 0.28,
      militaryShare: 0.018,
      socialShare: 0.12,
      intelShare: 0.004,
      infraShare: 0.03,
      debt: gdp * 0.35,
      treasury: gdp * 0.08,
      stability: 72 + random.nextDouble() * 12,
      infrastructure: 50 + random.nextDouble() * 20,
      tech: 3 + random.nextDouble() * 6,
      manpower: population * 0.006,
      army: 40 + random.nextDouble() * 90,
    );
    for (var region = 0; region < 3; region += 1) {
      final regionId = '$id-$region';
      regions[regionId] = RegionState(
        id: regionId,
        name: regionId,
        countryId: id,
        ownerId: id,
        population: population / 3,
        gdp: gdp / 3,
        unrest: random.nextDouble() * 4,
        fortification: 0,
      );
    }
  }
  return WorldState(
    seed: 1000,
    day: 0,
    playerCountryId: 'R000',
    countries: countries,
    regions: regions,
    news: const [],
    config: EconomyConfig.defaults,
    aiDifficulty: difficulty,
    ambition: NationalAmbition.survival,
  );
}

WorldState runFiveYears(WorldState start) {
  var state = start;
  for (var day = 0; day < 1825; day += 1) {
    state = advanceDay(state).state;
    if (state.gameEnd != null) break;
    if (state.pendingEvent != null) {
      state = autoResolvePendingEvent(state);
    }
    if (state.pendingPeace != null) {
      state = rejectAiPeaceOffer(state);
    }
    if (state.pendingNote != null) {
      state = respondToNote(state, withdraw: true).state;
    }
  }
  return state;
}

void main() {
  for (final difficulty in AiDifficulty.values) {
    test('пятилетний прогон на ${difficulty.label} без NaN и поломок', () {
      final state = runFiveYears(releaseWorld(difficulty));

      expect(state.gameEnd, isNotNull);
      if (state.gameEnd!.reason == GameEndReason.timeLimit) {
        expect(state.day, greaterThanOrEqualTo(1825));
      }
      for (final country in state.countries.values) {
        expect(country.gdp.isFinite, isTrue);
        expect(country.gdp, greaterThanOrEqualTo(0));
        expect(country.army.isFinite, isTrue);
        expect(country.army, greaterThanOrEqualTo(0));
        expect(country.stability, inInclusiveRange(0, 100));
        expect(country.debtRatio.isFinite, isTrue);
      }
      expect(state.influence, inInclusiveRange(0, WorldState.maxInfluence));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('текущее сохранение проходит кодирование и декодирование', () {
    final state = runFiveYears(releaseWorld(AiDifficulty.normal));
    final json = SaveCodec.encode(state);
    final restored = SaveCodec.decode(json);

    expect(restored.schemaVersion, currentSaveSchemaVersion);
    expect(restored.day, state.day);
    expect(restored.playerCountryId, state.playerCountryId);
    expect(restored.aiDifficulty, state.aiDifficulty);
    expect(restored.challenge, state.challenge);
    expect(restored.horizonDays, state.horizonDays);
    expect(restored.scenarioCode, state.scenarioCode);
    expect(restored.countries.length, state.countries.length);
    expect(restored.regions.length, state.regions.length);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
