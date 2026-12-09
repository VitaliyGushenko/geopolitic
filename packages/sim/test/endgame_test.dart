import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState endCountry(
  String id, {
  double gdp = 500,
  double population = 20,
  double army = 100,
  double tech = 5,
  double stability = 60,
  String continent = 'Test',
}) {
  return CountryState(
    id: id,
    name: id,
    continent: continent,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: gdp * 0.02,
    stability: stability,
    infrastructure: 50,
    tech: tech,
    manpower: population * 0.005,
    army: army,
  );
}

WorldState endWorld({
  int day = 0,
  double playerStability = 60,
  bool playerHasRegion = true,
  int lowStabilityDays = 0,
  NationalAmbition ambition = NationalAmbition.greatPower,
  GameEnd? gameEnd,
}) {
  final regions = <String, RegionState>{
    'BBB-1': RegionState(
      id: 'BBB-1',
      name: 'BBB-1',
      countryId: 'BBB',
      ownerId: 'BBB',
      neighbors: const [],
      troops: 20,
      population: 20,
      gdp: 500,
      unrest: 0,
      fortification: 0,
    ),
  };
  if (playerHasRegion) {
    regions['AAA-1'] = RegionState(
      id: 'AAA-1',
      name: 'AAA-1',
      countryId: 'AAA',
      ownerId: 'AAA',
      neighbors: const [],
      troops: 100,
      population: 10,
      gdp: 1000,
      unrest: 0,
      fortification: 0,
    );
  }
  return WorldState(
    seed: 42,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': endCountry(
        'AAA',
        gdp: 1000,
        population: 10,
        army: 200,
        tech: 9,
        stability: playerStability,
      ),
      'BBB': endCountry(
        'BBB',
        gdp: 100,
        population: 50,
        army: 10,
        tech: 2,
        stability: 30,
      ),
    },
    regions: regions,
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    lowStabilityDays: lowStabilityDays,
    ambition: ambition,
    gameEnd: gameEnd,
  );
}

void main() {
  test('сильная страна получает более высокий индекс влияния', () {
    final ranking = buildWorldRanking(endWorld());
    final strong = ranking.scoreOf('AAA')!;
    final weak = ranking.scoreOf('BBB')!;

    expect(ranking.total, 2);
    expect(strong.rank, 1);
    expect(strong.score, greaterThan(weak.score));
    expect(strong.score, inInclusiveRange(0, 100));
  });

  test('партия завершается через 1825 дней', () {
    final next = advanceDay(endWorld(day: 1824)).state;

    expect(next.gameEnd, isNotNull);
    expect(next.gameEnd!.reason, GameEndReason.timeLimit);
    expect(next.gameEnd!.rank, greaterThan(0));
    expect(next.gameEndAcknowledged, isFalse);
  });

  test('потеря всех регионов завершает партию', () {
    final next = updateGameEnd(endWorld(playerHasRegion: false));

    expect(next.gameEnd?.reason, GameEndReason.collapsed);
  });

  test('30 дней нулевой стабильности дают переворот', () {
    final state = endWorld(playerStability: 0, lowStabilityDays: 29);
    final next = updateGameEnd(state);

    expect(next.gameEnd?.reason, GameEndReason.coup);
  });

  test('итоги можно подвести досрочно после года', () {
    final early = finishGameEarly(endWorld(day: 100));
    expect(early.gameEnd, isNull);

    final allowed = finishGameEarly(endWorld(day: 400));
    expect(allowed.gameEnd?.reason, GameEndReason.playerEnded);
    expect(canFinishGameEarly(endWorld(day: 400)), isTrue);
  });

  test('национальная цель и итог сохраняются', () {
    final ended = finishGameEarly(endWorld(day: 400));
    final decoded = SaveCodec.decode(SaveCodec.encode(ended));

    expect(decoded.ambition, NationalAmbition.greatPower);
    expect(decoded.gameEnd?.reason, GameEndReason.playerEnded);
    expect(decoded.gameEnd?.score, greaterThan(0));
    expect(decoded.gameEndAcknowledged, isFalse);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('сохранение v9 мигрирует до текущей схемы', () {
    final json = SaveCodec.encode(endWorld());
    json['schemaVersion'] = 9;
    json.remove('ambition');
    json.remove('lowStabilityDays');
    json.remove('gameEnd');
    json.remove('gameEndAcknowledged');
    final rawCountries = json['countries'] as Map<String, dynamic>;
    for (final value in rawCountries.values) {
      (value as Map<String, dynamic>).remove('continent');
    }

    final decoded = SaveCodec.decode(json);

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.ambition, NationalAmbition.survival);
    expect(decoded.lowStabilityDays, 0);
    expect(decoded.gameEnd, isNull);
    expect(decoded.gameEndAcknowledged, isFalse);
  });

  test('цель «Великая держава» выполняется при первом месте', () {
    final state = endWorld(ambition: NationalAmbition.greatPower);
    final result = evaluateAmbition(state, buildWorldRanking(state));

    expect(result.success, isTrue);
    expect(result.title, 'Великая держава');
  });

  test('итоговый экран можно подтвердить', () {
    final ended = finishGameEarly(endWorld(day: 400));
    final acknowledged = acknowledgeGameEnd(ended);

    expect(acknowledged.gameEnd, isNotNull);
    expect(acknowledged.gameEndAcknowledged, isTrue);
  });

  test('прогресс амбиции считает подцели и бонус', () {
    final state = endWorld(ambition: NationalAmbition.greatPower);
    final progress = ambitionProgress(state, buildWorldRanking(state));

    expect(progress.title, 'Великая держава');
    expect(progress.subgoals.length, 5);
    expect(progress.percent, inInclusiveRange(0, 100));
    expect(progress.bonus, contains('влияние'));
    expect(progress.nextStep, isNotEmpty);
  });

  test('все амбиции дают корректный прогресс', () {
    for (final ambition in NationalAmbition.values) {
      final state = endWorld(ambition: ambition);
      final progress = ambitionProgress(state, buildWorldRanking(state));
      expect(progress.subgoals, isNotEmpty);
      expect(progress.percent, inInclusiveRange(0, 100));
      expect(progress.nextStep, isNotEmpty);
    }
  });
}
