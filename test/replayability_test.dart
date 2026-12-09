import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/country_archetype.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:geopolitica/services/meta/meta_progress.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

WorldMapData _loadMap() {
  final source = File('assets/map/world.json').readAsStringSync();
  return WorldMapData.fromJson(jsonDecode(source) as Map<String, dynamic>);
}

void main() {
  late WorldMapData map;

  setUpAll(() {
    map = _loadMap();
  });

  test('испытание «Долговая петля» даёт долг 120% ВВП', () {
    final state = WorldFactory.create(
      map,
      'DEU',
      challenge: sim.GameChallenge.debtLoop,
    );
    expect(state.challenge, sim.GameChallenge.debtLoop);
    expect(state.player.debtRatio, closeTo(1.2, 0.01));
  });

  test('короткая смена завершает партию на 365-й день', () {
    final state = WorldFactory.create(
      map,
      'DEU',
      challenge: sim.GameChallenge.shortShift,
    );
    expect(state.horizonDays, 365);
    expect(sim.updateGameEnd(state).gameEnd, isNull);
    final ended = sim.updateGameEnd(state.copyWith(day: 365));
    expect(ended.gameEnd?.reason, sim.GameEndReason.timeLimit);
  });

  test('марафон даёт 3650 дней', () {
    final state = WorldFactory.create(
      map,
      'DEU',
      challenge: sim.GameChallenge.marathon,
    );
    expect(state.horizonDays, 3650);
    final atFiveYears = sim.updateGameEnd(state.copyWith(day: 1825));
    expect(atFiveYears.gameEnd, isNull);
  });

  test('пацифист не может объявить войну', () {
    final state = WorldFactory.create(
      map,
      'DEU',
      challenge: sim.GameChallenge.pacifist,
    );
    final target = state.countries.values.firstWhere(
      (country) => country.id != state.playerCountryId && country.sovereign,
    );
    expect(sim.warDeclarationBlock(state, target.id), contains('Пацифист'));
  });

  test('рекорды группируются по стране и сложности', () {
    RunRecord run({
      required String country,
      required String difficulty,
      required double score,
    }) {
      return RunRecord(
        id: '$country|$difficulty|$score',
        date: '2026-12-09T12:00:00Z',
        countryId: country,
        countryName: country,
        ambition: 'Выживание',
        difficulty: difficulty,
        endReason: 'Пятилетка завершена',
        seedCode: '000001',
        scenario: 'standard',
        challenge: '',
        horizonDays: 1825,
        days: 1825,
        rank: 3,
        totalCountries: 100,
        score: score,
        success: true,
        gdp: 500,
        regions: 5,
        stability: 80,
        wars: 0,
        alliances: 2,
        debtRatio: 0.2,
      );
    }

    final progress = MetaProgress(
      runs: [
        run(country: 'DEU', difficulty: 'Normal', score: 60),
        run(country: 'DEU', difficulty: 'Normal', score: 75),
        run(country: 'DEU', difficulty: 'Hard', score: 50),
      ],
      unlocked: const {},
    );

    final records = progress.countryRecords;
    expect(records, hasLength(2));
    expect(records.first.score, 75);
  });

  test('страновые архетипы различаются', () {
    final petro = CountryArchetype.of(
      id: 'SAU',
      gdp: 1000,
      population: 35,
      continent: 'Asia',
      regions: 10,
    );
    final small = CountryArchetype.of(
      id: 'LUX',
      gdp: 80,
      population: 1,
      continent: 'Europe',
      regions: 1,
    );
    expect(petro.code, 'petro');
    expect(small.code, isNot(petro.code));
    expect(petro.advice, hasLength(3));
  });
}
