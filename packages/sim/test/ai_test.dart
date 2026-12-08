import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState aiCountry(
  String id, {
  AiProfile profile = AiProfile.opportunist,
  double gdp = 500,
  double population = 30,
  double army = 100,
  double treasury = 50,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
    army: army,
    aiProfile: profile,
  );
}

RegionState aiRegion(
  String id, {
  required String country,
  required List<String> neighbors,
  double gdp = 100,
  double population = 10,
  double troops = 20,
  String occupierId = '',
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
    population: population,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

WorldState aiWorld({
  int seed = 42,
  int day = 0,
  AiDifficulty difficulty = AiDifficulty.normal,
  AiProfile profile = AiProfile.aggressor,
  int relation = 0,
  List<Treaty> treaties = const [],
  List<War> wars = const [],
}) {
  final player = aiCountry('AAA', gdp: 1000, army: 100);
  final ai = aiCountry('BBB', profile: profile, gdp: 500, army: 300);
  final third = aiCountry('CCC', profile: AiProfile.defender, army: 20);
  return WorldState(
    seed: seed,
    day: day,
    playerCountryId: 'AAA',
    countries: {'AAA': player, 'BBB': ai, 'CCC': third},
    regions: {
      'AAA-1': aiRegion(
        'AAA-1',
        country: 'AAA',
        neighbors: ['BBB-1'],
        gdp: 1000,
        population: 20,
        troops: 50,
      ),
      'BBB-1': aiRegion(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'BBB-2', 'CCC-1'],
        gdp: 300,
        population: 20,
        troops: 200,
      ),
      'BBB-2': aiRegion(
        'BBB-2',
        country: 'BBB',
        neighbors: ['BBB-1'],
        gdp: 200,
        population: 10,
        troops: 100,
      ),
      'CCC-1': aiRegion(
        'CCC-1',
        country: 'CCC',
        neighbors: ['BBB-1'],
        gdp: 100,
        population: 10,
        troops: 10,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    treaties: treaties,
    wars: wars,
    relations: {relationKey('AAA', 'BBB'): relation},
    aiDifficulty: difficulty,
  );
}

void main() {
  test('профиль ИИ детерминирован и лежит в допустимом наборе', () {
    final first = aiProfileFor(42, 'BBB');
    final second = aiProfileFor(42, 'BBB');
    expect(first, second);
    expect(AiProfile.values, contains(first));
    expect(aiProfileFor(43, 'BBB'), isA<AiProfile>());
  });

  test('оценка армии ИИ не всезнающая, но разведка даёт точность', () {
    final state = aiWorld(day: 10);
    final estimate = aiArmyEstimate(state, 'BBB', 'AAA', 100);
    final again = aiArmyEstimate(state, 'BBB', 'AAA', 100);

    expect(estimate, greaterThan(0));
    expect(estimate, equals(again));

    final revealed = state.copyWith(
      intelReveals: [
        IntelReveal(
          actorId: 'BBB',
          targetId: 'AAA',
          startDay: 0,
          expiresDay: 40,
        ),
      ],
    );
    expect(aiArmyEstimate(revealed, 'BBB', 'AAA', 100), 100);
  });

  test('страна ИИ может провести разведывательную операцию', () {
    final state = aiWorld(day: 20, profile: AiProfile.aggressor);
    final next = runAiIntelOperation(
      state,
      'BBB',
      'AAA',
      IntelOperationType.sabotage,
    );

    expect(next.intelMissions.length, greaterThan(state.intelMissions.length));
    expect(
      aiIntelChance(state, 'BBB', 'AAA', IntelOperationType.sabotage),
      inInclusiveRange(0.1, 0.9),
    );
  });

  test('ИИ корректирует бюджет под профиль', () {
    final state = aiWorld(day: 13, profile: AiProfile.aggressor);
    final next = advanceAi(state);
    final ai = next.countries['BBB']!;

    expect(ai.militaryShare, greaterThan(0.02));
    expect(ai.taxRate, greaterThan(0.28));
  });

  test('агрессор ухудшает отношения с соседями', () {
    final state = aiWorld(day: 16, profile: AiProfile.aggressor);
    final next = advanceAi(state);

    expect(relationBetween(next, 'AAA', 'BBB'), lessThan(0));
  });

  test('сильный агрессор объявляет войну', () {
    var state = aiWorld(day: 10, relation: -60, difficulty: AiDifficulty.hard);

    for (var step = 0; step < 80 && state.wars.isEmpty; step += 1) {
      state = advanceAi(state.copyWith(day: state.day + 1));
    }

    expect(state.wars, isNotEmpty);
    expect(state.wars.any((war) => war.attackerId == 'BBB'), isTrue);
  });

  test('план ИИ хранится в стране и переживает сохранение', () {
    final state = refreshAiPlan(aiWorld(day: 40), 'BBB');
    final plan = state.countries['BBB']!.aiPlan;
    expect(plan, isNotNull);
    expect(plan!.reviewDay, greaterThan(state.day));

    final restored = WorldState.fromJson(state.toJson());
    final restoredPlan = restored.countries['BBB']!.aiPlan;
    expect(restoredPlan, isNotNull);
    expect(restoredPlan!.goal, plan.goal);
    expect(restoredPlan.targetId, plan.targetId);
    expect(restoredPlan.reviewDay, plan.reviewDay);
  });

  test('журнал решений хранится по стране и не теряется', () {
    var state = aiWorld(day: 1);
    for (var index = 0; index < 12; index += 1) {
      state = recordAiDecision(
        state,
        countryId: 'BBB',
        action: 'test',
        summary: 'решение $index',
      );
    }

    expect(state.countries['BBB']!.recentDecisions, hasLength(12));
    expect(state.aiDecisions, hasLength(12));
    expect(state.countries['BBB']!.recentDecisions.first.summary, 'решение 11');
  });

  test('пакт о ненападении блокирует войну ИИ', () {
    var state = aiWorld(
      day: 10,
      relation: -60,
      difficulty: AiDifficulty.hard,
      treaties: [
        Treaty.between(TreatyType.nonAggressionPact, 'AAA', 'BBB', startDay: 0),
      ],
    );

    for (var step = 0; step < 80; step += 1) {
      state = advanceAi(state.copyWith(day: state.day + 1));
    }

    expect(state.wars.any((war) => war.involves('AAA')), isFalse);
  });

  test('ИИ ведёт бои в своей войне', () {
    final war = War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0);
    final state = aiWorld(day: 0, wars: [war]);
    final next = advanceAi(state);
    final updated = next.wars.first;

    expect(updated.lastBattleDay, 0);
    expect(next.regions['CCC-1']!.controllerId, 'BBB');
    expect(updated.attackerPrisonersTaken, greaterThan(0));
    expect(
      next.pows.any(
        (cohort) => cohort.holderId == 'BBB' && cohort.originId == 'CCC',
      ),
      isTrue,
    );
  });

  test('война ИИ против ИИ заканчивается после закрепления оккупации', () {
    final war = War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0);
    var state = aiWorld(day: 0, wars: [war]);
    for (var day = 0; day < 140; day += 1) {
      state = advanceDay(state).state;
      if (state.wars.isEmpty) break;
    }

    expect(state.wars, isEmpty);
    expect(state.news.any((item) => item.title == 'Мир'), isTrue);
  });

  test('365 дней с ИИ не дают NaN и снежного кома войн', () {
    var state = aiWorld(day: 0, difficulty: AiDifficulty.hard);
    for (var day = 0; day < 365; day += 1) {
      state = advanceDay(state).state;
    }

    expect(state.wars.length, lessThan(20));
    for (final country in state.countries.values) {
      expect(country.gdp.isFinite, isTrue);
      expect(country.gdp, greaterThan(0));
      expect(country.army.isFinite, isTrue);
      expect(country.stability, inInclusiveRange(0, 100));
    }
    for (final cohort in state.pows) {
      expect(cohort.count.isFinite, isTrue);
      expect(cohort.count, greaterThan(0));
      expect(cohort.officers, greaterThanOrEqualTo(0));
    }
  });

  test('ИИ освобождает пленных при низкой репутации', () {
    final base = aiWorld(day: 5);
    final state = base.copyWith(
      countries: {
        ...base.countries,
        'BBB': base.countries['BBB']!.copyWith(reputation: 10),
      },
      pows: [
        const PowCohort(
          id: 'pow|BBB|CCC',
          holderId: 'BBB',
          originId: 'CCC',
          count: 10,
          officers: 1,
          sinceDay: 0,
        ),
      ],
    );

    final next = advanceAi(state);

    expect(next.pows.where((cohort) => cohort.holderId == 'BBB'), isEmpty);
    expect(next.countries['BBB']!.reputation, greaterThan(10));
  });

  test('профиль и сложность сохраняются', () {
    final state = aiWorld(
      profile: AiProfile.trader,
      difficulty: AiDifficulty.hard,
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.countries['BBB']!.aiProfile, AiProfile.trader);
    expect(decoded.aiDifficulty, AiDifficulty.hard);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('сохранение v5 мигрирует до текущей схемы', () {
    final json = SaveCodec.encode(aiWorld());
    json['schemaVersion'] = 5;
    json.remove('aiDifficulty');
    final rawCountries = json['countries'] as Map<String, dynamic>;
    for (final value in rawCountries.values) {
      (value as Map<String, dynamic>).remove('aiProfile');
    }

    final decoded = SaveCodec.decode(json);

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.aiDifficulty, AiDifficulty.normal);
    expect(decoded.countries['BBB']!.aiProfile, AiProfile.opportunist);
  });
}
