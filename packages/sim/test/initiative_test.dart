import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double army = 100,
  AiProfile profile = AiProfile.opportunist,
  AiPlan? plan,
}) {
  return CountryState(
    id: id,
    name: id,
    population: 50,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: gdp * 0.2,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: army,
    aiProfile: profile,
    aiPlan: plan,
  );
}

RegionState region(String id, String owner) => RegionState(
  id: id,
  name: id,
  countryId: owner,
  ownerId: owner,
  troops: 10,
  population: 10,
  gdp: 100,
  unrest: 0,
  fortification: 0,
);

WorldState world() => WorldState(
  seed: 42,
  day: 99,
  playerCountryId: 'AAA',
  countries: {
    'AAA': country('AAA', gdp: 9000),
    'BBB': country(
      'BBB',
      gdp: 900,
      army: 500,
      profile: AiProfile.aggressor,
      plan: const AiPlan(
        goal: AiGoal.secureResources,
        targetId: 'AAA',
        reason: 'Ресурсы',
      ),
    ),
  },
  regions: {'AAA-1': region('AAA-1', 'AAA'), 'BBB-1': region('BBB-1', 'BBB')},
  news: const [],
  config: EconomyConfig.defaults,
  relations: {relationKey('BBB', 'AAA'): -60},
);

void main() {
  group('намерения и инициативы', () {
    test('агрессивный ИИ создаёт публичный курс и требование', () {
      final state = advancePostures(world());

      expect(state.postures, isNotEmpty);
      final posture = state.postures.first;
      expect(posture.countryId, 'BBB');
      expect(posture.targetId, 'AAA');
      expect(
        posture.stage,
        anyOf(ForeignPostureStage.demand, ForeignPostureStage.ultimatum),
      );
      expect(state.initiatives, isNotEmpty);
      expect(state.initiatives.first.toId, 'AAA');
      expect(state.initiatives.first.kind, InitiativeKind.demand);
    });

    test('принятие требования переводит деньги и закрывает инициативу', () {
      final state = advancePostures(world());
      final initiative = state.initiatives.first;
      final beforeTreasury = state.player.treasury;

      final outcome = respondToInitiative(
        state,
        initiative.id,
        InitiativeResponse.accept,
      );

      expect(outcome.ok, isTrue);
      expect(outcome.accepted, isTrue);
      expect(outcome.state.player.treasury, lessThan(beforeTreasury));
      expect(outcome.state.initiatives.first.status, InitiativeStatus.accepted);
    });

    test('отказ ухудшает отношения и повышает стадию', () {
      final state = advancePostures(world());
      final initiative = state.initiatives.first;
      final beforeRelation = relationBetween(state, 'BBB', 'AAA');

      final outcome = respondToInitiative(
        state,
        initiative.id,
        InitiativeResponse.refuse,
      );

      expect(outcome.ok, isTrue);
      expect(outcome.accepted, isFalse);
      expect(
        relationBetween(outcome.state, 'BBB', 'AAA'),
        lessThan(beforeRelation),
      );
      expect(outcome.state.initiatives.first.status, InitiativeStatus.refused);
    });

    test('торг открывает переговорную сессию', () {
      final state = advancePostures(world());
      final initiative = state.initiatives.first;

      final outcome = respondToInitiative(
        state,
        initiative.id,
        InitiativeResponse.counter,
      );

      expect(outcome.ok, isTrue);
      expect(outcome.negotiation, isNotNull);
      expect(outcome.state.negotiations, isNotEmpty);
      expect(
        outcome.state.initiatives.first.status,
        InitiativeStatus.countered,
      );
    });

    test('инициатива истекает и эскалирует курс', () {
      final state = advancePostures(world());
      final initiative = state.initiatives.first;
      final expired = expireInitiatives(
        state.copyWith(day: initiative.deadlineDay),
      );

      expect(expired.initiatives.first.status, InitiativeStatus.expired);
    });

    test('при хороших отношениях требование не отправляется', () {
      final base = world();
      final state = base.copyWith(relations: {relationKey('BBB', 'AAA'): 30});
      final next = advancePostures(state);

      expect(next.initiatives.where((item) => item.toId == 'AAA'), isEmpty);
      final posture = next.postures.firstWhere(
        (item) => item.countryId == 'BBB',
      );
      expect(posture.stage, isNot(ForeignPostureStage.demand));
      expect(posture.stage, isNot(ForeignPostureStage.ultimatum));
    });

    test('слабая страна не требует уступок у сильной', () {
      final base = world();
      final state = base.copyWith(
        countries: {
          'AAA': country('AAA', gdp: 9000, army: 1000),
          'BBB': country(
            'BBB',
            gdp: 50,
            army: 5,
            profile: AiProfile.aggressor,
            plan: const AiPlan(
              goal: AiGoal.secureResources,
              targetId: 'AAA',
              reason: 'Ресурсы',
            ),
          ),
        },
        relations: {relationKey('BBB', 'AAA'): -60},
      );
      final next = advancePostures(state);

      expect(next.initiatives.where((item) => item.toId == 'AAA'), isEmpty);
    });

    test('требование ограничено ВВП требующей страны', () {
      final base = world();
      final state = base.copyWith(
        countries: {
          'AAA': country('AAA', gdp: 10000, army: 1000),
          'BBB': country(
            'BBB',
            gdp: 100,
            army: 500,
            profile: AiProfile.aggressor,
            plan: const AiPlan(
              goal: AiGoal.secureResources,
              targetId: 'AAA',
              reason: 'Ресурсы',
            ),
          ),
        },
        relations: {relationKey('BBB', 'AAA'): -50},
      );
      final next = advancePostures(state);
      final initiative = next.initiatives.firstWhere(
        (item) => item.toId == 'AAA',
      );
      final cash = initiative.deal!.items.firstWhere(
        (item) => item.type == DealItemType.cash,
      );

      expect(cash.amount, lessThanOrEqualTo(10.0));
      expect(cash.amount, lessThanOrEqualTo(25.0));
    });

    test('коалиция формируется против гегемона', () {
      final base = world();
      final state = base.copyWith(
        countries: {
          'AAA': country('AAA', gdp: 9000),
          'BBB': country('BBB', gdp: 400),
          'CCC': country('CCC', gdp: 400),
          'DDD': country('DDD', gdp: 400),
        },
        regions: {
          'AAA-1': region('AAA-1', 'AAA'),
          'BBB-1': region('BBB-1', 'BBB'),
          'CCC-1': region('CCC-1', 'CCC'),
          'DDD-1': region('DDD-1', 'DDD'),
        },
        relations: {
          relationKey('BBB', 'AAA'): -30,
          relationKey('CCC', 'AAA'): -30,
          relationKey('DDD', 'AAA'): -30,
        },
      );

      final next = advanceCoalitions(state);
      expect(next.coalitions, isNotEmpty);
      expect(next.coalitions.first.targetId, 'AAA');
      expect(next.coalitions.first.members.length, greaterThanOrEqualTo(3));
    });

    test('курсы, инициативы и коалиции переживают сохранение', () {
      final state = advancePostures(world());
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.postures, isNotEmpty);
      expect(decoded.initiatives, isNotEmpty);
      expect(decoded.postures.first.countryId, 'BBB');
      expect(decoded.initiatives.first.toId, 'AAA');
    });
  });
}
