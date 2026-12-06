import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double population = 50,
  double treasury = 20,
  double stability = 60,
  double tech = 5,
  double intelShare = 0.005,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: intelShare,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: stability,
    infrastructure: 50,
    tech: tech,
    manpower: population * 0.005,
  );
}

WorldState world({
  int seed = 42,
  double playerIntel = 0.005,
  double targetIntel = 0.005,
  double playerTech = 5,
  double targetTech = 5,
  double targetStability = 60,
  double playerTreasury = 20,
}) {
  final player = country(
    'AAA',
    gdp: 1200,
    population: 60,
    treasury: playerTreasury,
    tech: playerTech,
    intelShare: playerIntel,
  );
  final target = country(
    'BBB',
    gdp: 300,
    population: 20,
    stability: targetStability,
    tech: targetTech,
    intelShare: targetIntel,
  );
  return WorldState(
    seed: seed,
    day: 0,
    playerCountryId: 'AAA',
    countries: {'AAA': player, 'BBB': target},
    regions: {
      'AAA-1': RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: 60,
        gdp: 1200,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        population: 20,
        gdp: 300,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

IntelOutcome runUntil(
  IntelOperationType type, {
  required bool success,
  WorldState Function(int seed)? build,
}) {
  for (var seed = 0; seed < 500; seed += 1) {
    final state = (build ?? (seed) => world(seed: seed))(seed);
    final outcome = runIntelOperation(state, 'BBB', type);
    if (outcome.ok && outcome.success == success) {
      return outcome;
    }
  }
  fail('Не удалось подобрать исход для ${type.code}');
}

void main() {
  group('шанс успеха', () {
    test('контрразведка создаёт защитный эффект', () {
      WorldState? result;
      for (var seed = 0; seed < 500; seed += 1) {
        final state = world(seed: seed);
        final outcome = runCounterintelligence(state);
        if (outcome.ok && outcome.success) {
          result = outcome.state;
          break;
        }
      }

      expect(result, isNotNull);
      expect(
        result!.intelEffects.any(
          (effect) =>
              effect.type == IntelEffectType.counterintelligence &&
              effect.targetId == 'AAA',
        ),
        isTrue,
      );
    });

    test('провал операции вызывает политический скандал', () {
      final outcome = runUntil(IntelOperationType.sabotage, success: false);

      expect(outcome.ok, isTrue);
      expect(outcome.state.player.legitimacy, lessThan(60));
      expect(outcome.state.player.eliteSupport, lessThan(50));
    });

    test('растёт от бюджета разведки и падает от контрразведки', () {
      final weak = intelSuccessChance(
        world(playerIntel: 0.002, targetIntel: 0.02),
        'BBB',
        IntelOperationType.reconnaissance,
      );
      final strong = intelSuccessChance(
        world(playerIntel: 0.02, targetIntel: 0.002),
        'BBB',
        IntelOperationType.reconnaissance,
      );

      expect(weak, greaterThanOrEqualTo(10));
      expect(strong, lessThanOrEqualTo(90));
      expect(strong, greaterThan(weak));
    });

    test('технологии помогают краже технологий', () {
      final behind = intelSuccessChance(
        world(playerTech: 2, targetTech: 9),
        'BBB',
        IntelOperationType.techTheft,
      );
      final ahead = intelSuccessChance(
        world(playerTech: 9, targetTech: 2),
        'BBB',
        IntelOperationType.techTheft,
      );

      expect(ahead, greaterThan(behind));
    });
  });

  group('операции', () {
    test('разведка раскрывает страну и уходит в кулдаун', () {
      final result = runUntil(IntelOperationType.reconnaissance, success: true);

      expect(result.ok, isTrue);
      expect(isIntelRevealed(result.state, 'BBB'), isTrue);
      expect(activeIntelReveal(result.state, 'AAA', 'BBB')!.expiresDay, 30);

      final retry = runIntelOperation(
        result.state,
        'BBB',
        IntelOperationType.reconnaissance,
      );
      expect(retry.ok, isFalse);
      expect(
        intelCooldownRemaining(
          result.state,
          'BBB',
          IntelOperationType.reconnaissance,
        ),
        30,
      );

      final nextDay = advanceDay(result.state).state;
      expect(
        intelCooldownRemaining(
          nextDay,
          'BBB',
          IntelOperationType.reconnaissance,
        ),
        29,
      );
    });

    test('разведданные истекают через 30 дней', () {
      var state = runUntil(
        IntelOperationType.reconnaissance,
        success: true,
      ).state;

      for (var day = 0; day < 30; day += 1) {
        state = advanceDay(state).state;
      }

      expect(isIntelRevealed(state, 'BBB'), isFalse);
      expect(
        state.news.any((item) => item.title == 'Разведданные устарели'),
        isTrue,
      );
    });

    test('кража технологий повышает технологии игрока', () {
      final before = world();
      final result = runUntil(IntelOperationType.techTheft, success: true);

      expect(result.state.player.tech, greaterThan(before.player.tech));
      expect(
        result.state.countries['BBB']!.tech,
        before.countries['BBB']!.tech,
      );
    });

    test('саботаж бьёт по казне и росту ВВП цели', () {
      final before = world();
      final result = runUntil(IntelOperationType.sabotage, success: true);

      expect(
        result.state.countries['BBB']!.treasury,
        lessThan(before.countries['BBB']!.treasury),
      );
      expect(intelGrowthPenalty(result.state, 'BBB'), greaterThan(0));
      expect(intelGrowthPenalty(result.state, 'AAA'), 0);

      final base = advanceDay(world()).state;
      final sabotaged = advanceDay(result.state).state;
      expect(
        sabotaged.countries['BBB']!.gdp,
        lessThan(base.countries['BBB']!.gdp),
      );
    });

    test('дестабилизация снижает стабильность и повышает недовольство', () {
      final before = world();
      final result = runUntil(
        IntelOperationType.destabilization,
        success: true,
      );

      expect(
        result.state.countries['BBB']!.stability,
        lessThan(before.countries['BBB']!.stability),
      );
      expect(intelStabilityPenalty(result.state, 'BBB'), greaterThan(0));
      expect(result.state.regions['BBB-1']!.unrest, greaterThan(0));

      final nextDay = advanceDay(result.state).state;
      expect(
        nextDay.countries['BBB']!.stability,
        lessThan(result.state.countries['BBB']!.stability),
      );
    });

    test('не хватает денег — операция не запускается', () {
      final result = runIntelOperation(
        world(playerTreasury: 0),
        'BBB',
        IntelOperationType.sabotage,
      );

      expect(result.ok, isFalse);
      expect(result.state.intelMissions, isEmpty);
    });
  });

  group('провал и последствия', () {
    WorldState lowChanceWorld(int seed) {
      return world(
        seed: seed,
        playerIntel: 0.002,
        targetIntel: 0.02,
        playerTech: 1,
        targetTech: 10,
      );
    }

    test('провал раскрывает операцию, бьёт отношения и рвёт союз', () {
      final base = lowChanceWorld(0).copyWith(
        treaties: [
          Treaty.between(
            TreatyType.militaryAlliance,
            'AAA',
            'BBB',
            startDay: 0,
          ),
        ],
      );
      final result = runUntil(
        IntelOperationType.sabotage,
        success: false,
        build: (seed) => base.copyWith(seed: seed),
      );

      expect(result.ok, isTrue);
      expect(result.success, isFalse);
      expect(result.state.intelMissions.last.exposed, isTrue);
      expect(relationBetween(result.state, 'AAA', 'BBB'), -35);
      expect(result.state.treaties, isEmpty);
      expect(result.state.player.stability, lessThan(60));
      expect(result.state.sanctions, hasLength(1));
      expect(result.state.sanctions.first.senderId, 'BBB');
      expect(result.state.sanctions.first.targetId, 'AAA');
      expect(
        result.state.news.any((item) => item.title == 'Провал операции'),
        isTrue,
      );
    });

    test('провал разведки даёт меньший штраф и не вводит санкции', () {
      final result = runUntil(
        IntelOperationType.reconnaissance,
        success: false,
        build: lowChanceWorld,
      );

      expect(relationBetween(result.state, 'AAA', 'BBB'), -8);
      expect(result.state.sanctions, isEmpty);
    });
  });

  group('сохранения', () {
    test('разведка переживает сохранение и загрузку', () {
      final state = world().copyWith(
        intelMissions: [
          const IntelMission(
            actorId: 'AAA',
            targetId: 'BBB',
            type: IntelOperationType.reconnaissance,
            day: 2,
            success: true,
            exposed: false,
          ),
        ],
        intelReveals: [
          const IntelReveal(
            actorId: 'AAA',
            targetId: 'BBB',
            startDay: 2,
            expiresDay: 32,
          ),
        ],
        intelEffects: [
          const IntelEffect(
            type: IntelEffectType.sabotage,
            actorId: 'AAA',
            targetId: 'BBB',
            startDay: 2,
            expiresDay: 92,
            magnitude: 0.03,
          ),
        ],
      );

      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.intelMissions, hasLength(1));
      expect(
        decoded.intelMissions.first.type,
        IntelOperationType.reconnaissance,
      );
      expect(decoded.intelReveals, hasLength(1));
      expect(decoded.intelEffects, hasLength(1));
      expect(decoded.intelEffects.first.magnitude, closeTo(0.03, 1e-9));
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });

    test('сохранение v2 мигрирует до текущей схемы', () {
      final json = SaveCodec.encode(world());
      json['schemaVersion'] = 2;
      json.remove('intelMissions');
      json.remove('intelReveals');
      json.remove('intelEffects');

      final decoded = SaveCodec.decode(json);

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(decoded.intelMissions, isEmpty);
      expect(decoded.intelReveals, isEmpty);
      expect(decoded.intelEffects, isEmpty);
    });
  });

  group('контрразведка ИИ', () {
    test('активная контрразведка цели снижает шанс операции игрока', () {
      final base = world();
      final protected = base.copyWith(
        intelEffects: [
          const IntelEffect(
            type: IntelEffectType.counterintelligence,
            actorId: 'BBB',
            targetId: 'BBB',
            startDay: 0,
            expiresDay: 30,
            magnitude: 0.5,
          ),
        ],
      );

      expect(
        intelSuccessChance(protected, 'BBB', IntelOperationType.reconnaissance),
        lessThan(
          intelSuccessChance(base, 'BBB', IntelOperationType.reconnaissance),
        ),
      );
    });

    test('ИИ проводит контрразведку и тратит казну', () {
      WorldState? result;
      for (var seed = 0; seed < 500; seed += 1) {
        final state = world(seed: seed);
        final next = runAiCounterintelligence(state, 'BBB');
        if (hasActiveCounterintel(next, 'BBB')) {
          result = next;
          break;
        }
      }

      expect(result, isNotNull);
      expect(result!.countries['BBB']!.treasury, lessThan(20));
      final effect = result.intelEffects.firstWhere(
        (item) =>
            item.type == IntelEffectType.counterintelligence &&
            item.targetId == 'BBB',
      );
      expect(effect.actorId, 'BBB');
      expect(effect.magnitude, greaterThan(0));
    });

    test('ИИ раскрывает недавнюю проваленную операцию игрока', () {
      WorldState? result;
      for (var seed = 0; seed < 500; seed += 1) {
        final base = world(seed: seed).copyWith(
          intelMissions: [
            const IntelMission(
              actorId: 'AAA',
              targetId: 'BBB',
              type: IntelOperationType.sabotage,
              day: 0,
              success: false,
              exposed: true,
            ),
          ],
        );
        final next = runAiCounterintelligence(base, 'BBB');
        if (hasActiveCounterintel(next, 'BBB')) {
          result = next;
          break;
        }
      }

      expect(result, isNotNull);
      expect(relationBetween(result!, 'AAA', 'BBB'), -10);
      expect(
        result.news.any(
          (item) =>
              item.title == 'Контрразведка' &&
              item.body.contains('раскрыла вашу операцию'),
        ),
        isTrue,
      );
    });

    test('без денег контрразведка ИИ не запускается', () {
      final state = world().copyWith(
        countries: {
          'AAA': country('AAA', gdp: 1200, population: 60),
          'BBB': country('BBB', gdp: 300, population: 20, treasury: 0),
        },
      );

      final next = runAiCounterintelligence(state, 'BBB');

      expect(hasActiveCounterintel(next, 'BBB'), isFalse);
      expect(next.countries['BBB']!.treasury, 0);
    });

    test('истёкшая контрразведка не снижает шанс', () {
      final state = world().copyWith(
        intelEffects: [
          const IntelEffect(
            type: IntelEffectType.counterintelligence,
            actorId: 'BBB',
            targetId: 'BBB',
            startDay: 0,
            expiresDay: 5,
            magnitude: 0.5,
          ),
        ],
        day: 10,
      );

      expect(
        intelSuccessChance(state, 'BBB', IntelOperationType.reconnaissance),
        intelSuccessChance(world(), 'BBB', IntelOperationType.reconnaissance),
      );
    });
  });
}
