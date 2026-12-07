import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  required double gdp,
  required double population,
  double militaryShare = 0.02,
  double treasury = 20,
  double stability = 60,
  double tech = 5,
  double manpower = 0.5,
  double army = 100,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: militaryShare,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: stability,
    infrastructure: 50,
    tech: tech,
    manpower: manpower,
    army: army,
  );
}

RegionState region(
  String id, {
  required String country,
  required double gdp,
  required double population,
  List<String> neighbors = const [],
  String occupierId = '',
  double troops = 0,
  double unrest = 0,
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
    unrest: unrest,
    fortification: 0,
  );
}

WorldState warWorld({
  int seed = 42,
  double attackerMilitary = 0.10,
  double defenderMilitary = 0.01,
  bool border = true,
  List<Treaty> treaties = const [],
  List<War> wars = const [],
  Map<String, int> relations = const {},
}) {
  return WorldState(
    seed: seed,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': country(
        'AAA',
        gdp: 5000,
        population: 100,
        militaryShare: attackerMilitary,
        treasury: 100,
        manpower: 0.5,
        army: 100,
      ),
      'BBB': country(
        'BBB',
        gdp: 300,
        population: 40,
        militaryShare: defenderMilitary,
        treasury: 30,
        manpower: 0.2,
        army: 20,
      ),
      'CCC': country('CCC', gdp: 1000, population: 60, treasury: 40, army: 50),
    },
    regions: {
      'AAA-1': region(
        'AAA-1',
        country: 'AAA',
        gdp: 5000,
        population: 100,
        troops: 100,
        neighbors: border ? ['BBB-1'] : const [],
      ),
      'AAA-2': region(
        'AAA-2',
        country: 'AAA',
        gdp: 0,
        population: 0,
        neighbors: border ? ['AAA-1', 'BBB-1'] : ['AAA-1'],
      ),
      'BBB-1': region(
        'BBB-1',
        country: 'BBB',
        gdp: 150,
        population: 20,
        troops: 10,
        neighbors: border ? ['AAA-1', 'AAA-2', 'BBB-2'] : ['BBB-2'],
      ),
      'BBB-2': region(
        'BBB-2',
        country: 'BBB',
        gdp: 150,
        population: 20,
        troops: 10,
        neighbors: ['BBB-1'],
      ),
      'CCC-1': region(
        'CCC-1',
        country: 'CCC',
        gdp: 1000,
        population: 60,
        troops: 50,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    treaties: treaties,
    wars: wars,
    relations: relations,
  );
}

WorldState declaredWorld({int seed = 42}) {
  return declareWar(warWorld(seed: seed), 'BBB').state;
}

WorldState occupiedWorld({
  int seed = 42,
  bool both = false,
  int victories = 1,
}) {
  final base = warWorld(seed: seed);
  final war = War.start(
    attackerId: 'AAA',
    defenderId: 'BBB',
    startDay: 0,
  ).copyWith(attackerVictories: victories);
  final regions = <String, RegionState>{...base.regions};
  regions['BBB-1'] = regions['BBB-1']!.copyWith(occupierId: 'AAA', unrest: 5);
  if (both) {
    regions['BBB-2'] = regions['BBB-2']!.copyWith(occupierId: 'AAA', unrest: 5);
  }
  return base.copyWith(wars: [war], regions: regions);
}

void main() {
  group('цели войны', () {
    test('война получает цель из причины и географии', () {
      final state = warWorld(relations: {relationKey('AAA', 'BBB'): -80});
      final result = declareWar(state, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.wars.first.goal, isNotNull);
      expect(result.state.wars.first.goal!.type, WarGoalType.territory);
      expect(result.state.wars.first.goal!.regionId, isNotEmpty);
    });

    test('передача региона повышает реваншизм прежнего владельца', () {
      final state = warWorld();
      final next = transferRegion(state, 'BBB-1', 'AAA');

      expect(next.countries['BBB']!.revanchism, greaterThan(0));
      expect(next.regions['BBB-1']!.ownerId, 'AAA');
    });

    test('цель войны сохраняется и имеет прогресс', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.wars.first.goal?.type, war.goal?.type);
      expect(warGoalProgress(state, war, 'AAA'), inInclusiveRange(0, 100));
    });
  });

  group('переговоры', () {
    test('союзник может заблокировать мир', () {
      final base = warWorld();
      final war = War.start(
        attackerId: 'AAA',
        defenderId: 'BBB',
        startDay: 0,
      ).copyWith(attackerAllies: ['CCC']);
      final state = base.copyWith(
        wars: [war],
        relations: {relationKey('AAA', 'CCC'): -30},
      );

      expect(peaceAllyBlock(state, war, 'AAA'), isNotNull);
    });

    test('игрок может выбрать занятые регионы для обмена', () {
      final state = occupiedWorld(both: true);
      final regions = exchangeableRegions(state, state.wars.first);

      expect(regions, isNotEmpty);
      expect(
        regions.every((region) => region.controllerId == state.playerCountryId),
        isTrue,
      );
    });

    test('переговоры ограничены числом раундов', () {
      final base = declaredWorld();
      final state = base.copyWith(
        pendingPeace: PendingPeace(
          warId: base.wars.first.id,
          fromCountryId: 'BBB',
          day: 0,
          offer: PeaceOffer.whitePeace,
          round: 3,
          maxRounds: 3,
          text: 'Последний раунд.',
        ),
      );

      final result = counterPeaceOffer(state, PeaceOffer.whitePeace);

      expect(result.accepted, isFalse);
      expect(result.state.pendingPeace, isNull);
    });

    test('игрок принимает требование демилитаризации', () {
      final base = declaredWorld();
      final state = base.copyWith(
        pendingPeace: PendingPeace(
          warId: base.wars.first.id,
          fromCountryId: 'BBB',
          day: 0,
          offer: PeaceOffer.demilitarization,
          affectedCountryId: 'AAA',
          text: 'Требуем демилитаризации.',
        ),
      );

      final result = acceptAiPeaceOffer(state);

      expect(result.ok, isTrue);
      expect(result.state.wars, isEmpty);
      expect(
        result.state.player.militaryShare,
        lessThan(base.player.militaryShare),
      );
    });
  });

  group('объявление войны', () {
    test('без общей границы войну объявить нельзя', () {
      final state = warWorld(border: false);
      final result = declareWar(state, 'BBB');

      expect(result.ok, isFalse);
      expect(result.state.wars, isEmpty);
      expect(warDeclarationBlock(state, 'BBB'), contains('границ'));
    });

    test('пакт и военный союз запрещают войну', () {
      final pact = warWorld(
        treaties: [
          Treaty.between(
            TreatyType.nonAggressionPact,
            'AAA',
            'BBB',
            startDay: 0,
          ),
        ],
      );
      final alliance = warWorld().copyWith(
        alliances: [
          const Alliance(
            id: 'AL-TEST',
            name: 'Тестовый союз',
            type: AllianceType.military,
            members: ['AAA', 'BBB'],
            founderId: 'AAA',
            createdDay: 0,
          ),
        ],
      );

      expect(declareWar(pact, 'BBB').ok, isFalse);
      expect(declareWar(alliance, 'BBB').ok, isFalse);
    });

    test('война тратит влияние, отношения и стабильность', () {
      final before = warWorld();
      final result = declareWar(before, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.wars, hasLength(1));
      expect(result.state.influence, 9);
      expect(relationBetween(result.state, 'AAA', 'BBB'), -40);
      expect(result.state.player.stability, 55);
      expect(result.state.wars.first.attackerId, 'AAA');
      expect(result.state.wars.first.defenderId, 'BBB');
      expect(result.state.wars.first.casusBelliText, isNotEmpty);
      expect(result.state.wars.first.casusBelliType, isNotNull);
    });

    test('военный союз защитника вступает в войну целиком', () {
      final base = warWorld(relations: {relationKey('BBB', 'CCC'): 90})
          .copyWith(
            alliances: [
              const Alliance(
                id: 'AL-TEST',
                name: 'Тестовый союз',
                type: AllianceType.military,
                members: ['BBB', 'CCC'],
                founderId: 'BBB',
                createdDay: 0,
              ),
            ],
          );

      final result = declareWar(base, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.wars, hasLength(1));
      expect(result.state.wars.first.defenderAllies, contains('CCC'));
      expect(result.state.wars.first.defenderAllianceId, 'AL-TEST');
    });
  });

  group('бои и оккупация', () {
    test('сильная страна оккупирует соседний регион', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final before = state.player;

      final result = attackRegion(state, war.id, 'BBB-1');

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.state.regions['BBB-1']!.occupierId, 'AAA');
      expect(result.state.regions['BBB-1']!.ownerId, 'BBB');
      expect(result.state.wars.first.lastBattleDay, 0);
      expect(result.state.wars.first.attackerVictories, 1);
      expect(result.state.player.treasury, lessThan(before.treasury));
      expect(result.state.player.army, lessThan(before.army));
      expect(occupationIncome(result.state, 'AAA'), greaterThan(0));
      expect(occupationLoss(result.state, 'BBB'), greaterThan(0));
    });

    test('слабый игрок не может захватить регион', () {
      final state = declaredWorld();
      final weak = state.copyWith(
        regions: {
          ...state.regions,
          'AAA-1': state.regions['AAA-1']!.copyWith(troops: 1),
          'BBB-1': state.regions['BBB-1']!.copyWith(troops: 100),
        },
      );
      final war = weak.wars.first;

      final result = attackRegion(weak, war.id, 'BBB-1');

      expect(result.ok, isTrue);
      expect(result.accepted, isFalse);
      expect(result.state.regions['BBB-1']!.isOccupied, isFalse);
      expect(result.state.wars.first.defenderVictories, 1);
    });

    test('победа в бою даёт победителю пленных', () {
      final state = declaredWorld();
      final result = attackRegion(state, state.wars.first.id, 'BBB-1');

      expect(result.accepted, isTrue);
      final war = result.state.wars.first;
      expect(war.attackerPrisonersTaken, greaterThan(0));
      expect(war.defenderPrisonersTaken, 0);
      expect(war.battles.first.attackerPrisonersTaken, greaterThan(0));
      expect(war.battles.first.defenderPrisonersTaken, 0);

      final cohort = result.state.pows.single;
      expect(cohort.holderId, 'AAA');
      expect(cohort.originId, 'BBB');
      expect(cohort.count, greaterThan(0));
      expect(cohort.officers, greaterThan(0));
      expect(powsHeldBy(result.state, 'AAA'), closeTo(cohort.count, 1e-9));
    });

    test('провал даёт пленных обороняющемуся', () {
      final state = declaredWorld();
      final weak = state.copyWith(
        regions: {
          ...state.regions,
          'AAA-1': state.regions['AAA-1']!.copyWith(troops: 1),
          'BBB-1': state.regions['BBB-1']!.copyWith(troops: 100),
        },
      );

      final result = attackRegion(weak, weak.wars.first.id, 'BBB-1');

      expect(result.accepted, isFalse);
      final war = result.state.wars.first;
      expect(war.defenderPrisonersTaken, greaterThan(0));
      expect(war.attackerPrisonersTaken, 0);
      final cohort = result.state.pows.single;
      expect(cohort.holderId, 'BBB');
      expect(cohort.originId, 'AAA');
    });

    test('шанс захвата пленных ограничен 3–50%', () {
      final state = declaredWorld();
      final region = state.regions['BBB-1']!;
      final winner = state.countries['AAA']!;
      final loser = state.countries['BBB']!;
      final open = powCaptureRate(
        state: state,
        region: region,
        winner: winner,
        loser: loser,
        winnerSide: const {'AAA'},
      );
      final unenclosed = powCaptureRate(
        state: state,
        region: region,
        winner: winner,
        loser: loser,
        winnerSide: const {'ZZZ'},
      );
      final fortressState = state.copyWith(
        regions: {
          ...state.regions,
          'BBB-1': region.copyWith(fortification: 10),
        },
      );
      final fortress = powCaptureRate(
        state: fortressState,
        region: fortressState.regions['BBB-1']!,
        winner: winner,
        loser: loser,
        winnerSide: const {'AAA'},
      );

      expect(open, inInclusiveRange(0.03, 0.50));
      expect(fortress, inInclusiveRange(0.03, 0.50));
      expect(open, greaterThan(unenclosed));
      expect(fortress, lessThanOrEqualTo(open));
    });

    test('пленные переживают сохранение и старый сейв без них грузится', () {
      final withPows = addPows(
        declaredWorld(),
        holderId: 'AAA',
        originId: 'BBB',
        count: 12.5,
        officers: 4,
        day: 3,
      );
      final decoded = SaveCodec.decode(SaveCodec.encode(withPows));
      expect(decoded.pows.single.holderId, 'AAA');
      expect(decoded.pows.single.originId, 'BBB');
      expect(decoded.pows.single.count, 12.5);
      expect(decoded.pows.single.officers, 4);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);

      final legacy = SaveCodec.encode(declaredWorld())..remove('pows');
      final legacyDecoded = SaveCodec.decode(legacy);
      expect(legacyDecoded.pows, isEmpty);
    });

    test('в войне только один бой за день', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final first = attackRegion(state, war.id, 'BBB-1');
      final second = attackRegion(first.state, war.id, 'BBB-2');

      expect(second.ok, isFalse);
      expect(second.message, contains('уже был'));
    });

    test('после захвата открывается следующий регион', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final first = attackRegion(state, war.id, 'BBB-1');
      final targets = attackableRegions(first.state, first.state.wars.first);

      expect(targets.map((region) => region.id), contains('BBB-2'));
      expect(targets.map((region) => region.id), isNot(contains('BBB-1')));
    });

    test('атака идёт только из выбранной области', () {
      final state = declaredWorld();
      final war = state.wars.first;

      final emptySource = attackRegion(
        state,
        war.id,
        'BBB-1',
        sourceRegionId: 'AAA-2',
      );
      expect(emptySource.ok, isFalse);
      expect(emptySource.message, contains('нет войск'));

      final strongSource = attackRegion(
        state,
        war.id,
        'BBB-1',
        sourceRegionId: 'AAA-1',
      );
      expect(strongSource.accepted, isTrue);
      expect(strongSource.state.regions['BBB-1']!.occupierId, 'AAA');
    });

    test('военный счёт растёт от оккупации', () {
      final state = occupiedWorld(both: true);
      final war = state.wars.first;

      expect(warScoreFor(state, war, 'AAA'), greaterThan(0));
      expect(warScoreFor(state, war, 'BBB'), lessThan(0));
    });

    test('оккупация приносит доход и растит недовольство', () {
      final base = warWorld();
      final occupied = base.copyWith(
        regions: {
          ...base.regions,
          'BBB-1': base.regions['BBB-1']!.copyWith(
            occupierId: 'AAA',
            unrest: 99.8,
          ),
        },
      );

      final next = advanceDay(occupied).state;

      expect(next.regions['BBB-1']!.isOccupied, isFalse);
      expect(next.regions['BBB-1']!.unrest, 50);
    });
  });

  group('армия', () {
    test('резерв и распределение войск по регионам', () {
      final state = warWorld();
      expect(armyReserve(state, 'AAA'), 0);
      expect(state.player.armyMovementCapacity, 15);

      final reduced = setRegionTroops(state, 'AAA-1', 60);
      expect(reduced.ok, isTrue);
      expect(reduced.instant, isTrue);
      expect(reduced.state.regions['AAA-1']!.troops, 85);
      expect(armyReserve(reduced.state, 'AAA'), 15);
      expect(reduced.state.player.armyMovementRemaining, 0);

      final fresh = reduced.state.copyWith(
        countries: {
          ...reduced.state.countries,
          'AAA': reduced.state.player.copyWith(armyMovementUsed: 0),
        },
      );
      final deployed = setRegionTroops(fresh, 'AAA-2', 10);
      expect(deployed.ok, isTrue);
      expect(deployed.instant, isFalse);
      expect(deployed.state.regions['AAA-2']!.troops, 0);
      expect(deployed.state.movements, hasLength(1));
      expect(deployed.state.movements.single.toReserve, isFalse);
      expect(armyReserve(deployed.state, 'AAA'), 5);

      final arrived = advanceArmyMovements(deployed.state);
      expect(arrived.regions['AAA-2']!.troops, 10);
      expect(arrived.movements, isEmpty);
    });

    test('возврат в резерв идёт маршем, а не телепортом', () {
      final base = warWorld();
      final state = base.copyWith(
        regions: {
          ...base.regions,
          'AAA-1': base.regions['AAA-1']!.copyWith(troops: 90),
          'AAA-2': base.regions['AAA-2']!.copyWith(troops: 10),
        },
      );
      final beforeReserve = armyReserve(state, 'AAA');
      final outcome = setRegionTroops(state, 'AAA-2', 0);

      expect(outcome.ok, isTrue);
      expect(outcome.instant, isFalse);
      expect(outcome.state.regions['AAA-2']!.troops, 0);
      expect(outcome.state.movements, hasLength(1));
      expect(outcome.state.movements.single.toReserve, isTrue);
      expect(armyReserve(outcome.state, 'AAA'), beforeReserve);

      final arrived = advanceArmyMovements(outcome.state);
      expect(arrived.movements, isEmpty);
      expect(armyReserve(arrived, 'AAA'), beforeReserve + 10);
    });

    test('передислокация создаёт колонну и не превышает дневной лимит', () {
      final state = warWorld();
      final tooMuch = redeployTroops(state, 'AAA-1', 'AAA-2', 40);

      expect(tooMuch.ok, isFalse);

      final result = redeployTroops(state, 'AAA-1', 'AAA-2', 15);
      expect(result.ok, isTrue);
      expect(result.state.regions['AAA-1']!.troops, 85);
      expect(result.state.regions['AAA-2']!.troops, 0);
      expect(result.state.movements, hasLength(1));
      expect(result.state.movements.single.troops, 15);
      expect(result.state.movements.single.remainingDays, 1);
      expect(result.state.player.armyMovementUsed, 15);
      expect(result.state.player.armyMovementRemaining, 0);
      expect(armyReserve(result.state, 'AAA'), 0);

      final arrived = advanceArmyMovements(result.state);
      expect(arrived.regions['AAA-2']!.troops, 15);
      expect(arrived.movements, isEmpty);
      expect(armyReserve(arrived, 'AAA'), 0);
    });

    test('лимит перемещения обнуляется за день', () {
      final moved = redeployTroops(warWorld(), 'AAA-1', 'AAA-2', 15).state;
      expect(moved.player.armyMovementRemaining, 0);

      final next = advanceDay(moved).state;
      expect(next.player.armyMovementUsed, 0);
      expect(
        next.player.armyMovementRemaining,
        closeTo(next.player.armyMovementCapacity, 0.001),
      );
      expect(next.regions['AAA-2']!.troops, 15);
    });

    test('карта находит цели для атаки из выбранной области', () {
      final state = declaredWorld();
      final options = attackOptionsFromRegion(state, 'AAA-1');

      expect(options.map((option) => option.region.id), contains('BBB-1'));
      expect(options.first.war.defenderId, 'BBB');
    });
  });

  group('война и экономика', () {
    test('военная усталость снижает стабильность', () {
      final base = warWorld();
      final atWar = base.copyWith(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
      );

      final baseNext = advanceDay(base).state;
      final warNext = advanceDay(atWar).state;

      expect(warNext.player.stability, lessThan(baseNext.player.stability));
    });

    test('оккупация увеличивает доход оккупанта', () {
      final base = warWorld();
      final occupied = base.copyWith(
        regions: {
          ...base.regions,
          'BBB-1': base.regions['BBB-1']!.copyWith(occupierId: 'AAA'),
        },
      );

      final baseNext = advanceDay(base).state;
      final occupiedNext = advanceDay(occupied).state;

      expect(
        occupiedNext.player.treasury,
        greaterThan(baseNext.player.treasury),
      );
    });
  });

  group('союзники', () {
    test('союзника можно призвать в войну', () {
      final base = declaredWorld().copyWith(
        treaties: [
          Treaty.between(
            TreatyType.militaryAlliance,
            'AAA',
            'CCC',
            startDay: 0,
          ),
        ],
      );
      final war = base.wars.first;

      WarOutcome? accepted;
      for (var seed = 0; seed < 200 && accepted == null; seed += 1) {
        final state = base.copyWith(seed: seed);
        final result = callAllyToWar(state, war.id, 'CCC');
        if (result.accepted) accepted = result;
      }

      expect(accepted, isNotNull);
      expect(accepted!.state.wars.first.attackerAllies, contains('CCC'));
    });

    test('отказ союзника рвёт союз и отношения', () {
      final base = declaredWorld().copyWith(
        treaties: [
          Treaty.between(
            TreatyType.militaryAlliance,
            'AAA',
            'CCC',
            startDay: 0,
          ),
        ],
        relations: {relationKey('AAA', 'CCC'): -100},
      );
      final war = base.wars.first;

      WarOutcome? refused;
      for (var seed = 0; seed < 500 && refused == null; seed += 1) {
        final state = base.copyWith(seed: seed);
        final result = callAllyToWar(state, war.id, 'CCC');
        if (result.ok && !result.accepted) refused = result;
      }

      expect(refused, isNotNull);
      expect(refused!.state.treaties, isEmpty);
      expect(relationBetween(refused.state, 'AAA', 'CCC'), -100);
    });
  });

  group('мир', () {
    test('белый мир освобождает оккупированные регионы', () {
      final state = occupiedWorld(both: true);
      final war = state.wars.first;

      final result = proposePeace(state, war.id, PeaceOffer.whitePeace);

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.state.wars, isEmpty);
      expect(result.state.regions['BBB-1']!.isOccupied, isFalse);
      expect(result.state.regions['BBB-2']!.isOccupied, isFalse);
      expect(result.state.regions['BBB-1']!.ownerId, 'BBB');
    });

    test(
      'после мира войска из оккупированных регионов возвращаются в резерв',
      () {
        final attack = attackRegion(
          declaredWorld(),
          declaredWorld().wars.first.id,
          'BBB-1',
          sourceRegionId: 'AAA-1',
        );
        expect(attack.accepted, isTrue);

        final reserveAfterAttack = armyReserve(attack.state, 'AAA');
        final peace = proposePeace(
          attack.state,
          attack.state.wars.first.id,
          PeaceOffer.whitePeace,
        );

        expect(peace.ok, isTrue);
        expect(peace.state.player.army, attack.state.player.army);
        expect(
          armyReserve(peace.state, 'AAA'),
          greaterThan(reserveAfterAttack),
        );
        expect(peace.state.regions['BBB-1']!.troops, 0);
      },
    );

    test('ИИ предлагает мир, когда проигрывает', () {
      final state = occupiedWorld(both: true).copyWith(day: 10);
      final result = maybeAiPeaceOffer(state);

      expect(result.pendingPeace, isNotNull);
      expect(result.pendingPeace!.fromCountryId, 'BBB');
      expect(result.pendingPeace!.offer, PeaceOffer.capitulate);
      expect(result.wars.first.lastPeaceOfferDay, 10);
    });

    test('принятие предложения мира завершает войну', () {
      final state = maybeAiPeaceOffer(
        occupiedWorld(both: true).copyWith(day: 10),
      );
      final result = acceptAiPeaceOffer(state);

      expect(result.ok, isTrue);
      expect(result.state.pendingPeace, isNull);
      expect(result.state.wars, isEmpty);
      // Проигравший ИИ уступает занятые регионы вместе с капитуляцией.
      expect(result.state.regions['BBB-1']!.ownerId, 'AAA');
      expect(result.state.regions['BBB-2']!.ownerId, 'AAA');
      expect(result.state.regions['BBB-1']!.isOccupied, isFalse);
      expect(result.state.player.treasury, greaterThan(state.player.treasury));
    });

    test('отказ от мира оставляет войну', () {
      final state = maybeAiPeaceOffer(
        occupiedWorld(both: true).copyWith(day: 10),
      );
      final result = rejectAiPeaceOffer(state);

      expect(result.pendingPeace, isNull);
      expect(result.wars, hasLength(1));
    });

    test('повторное предложение мира не приходит сразу', () {
      final state = maybeAiPeaceOffer(
        occupiedWorld(both: true).copyWith(day: 10),
      );
      final rejected = rejectAiPeaceOffer(state);
      final tooEarly = maybeAiPeaceOffer(rejected.copyWith(day: 15));
      final later = maybeAiPeaceOffer(rejected.copyWith(day: 20));

      expect(tooEarly.pendingPeace, isNull);
      expect(later.pendingPeace, isNotNull);
    });

    test('предложение мира сохраняется', () {
      final state = maybeAiPeaceOffer(
        occupiedWorld(both: true).copyWith(day: 10),
      );
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.pendingPeace, isNotNull);
      expect(decoded.pendingPeace!.offer, PeaceOffer.capitulate);
      expect(decoded.wars.first.lastPeaceOfferDay, 10);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });

    test('сохранение v7 мигрирует до текущей схемы', () {
      final json = SaveCodec.encode(occupiedWorld());
      json['schemaVersion'] = 7;
      json.remove('pendingPeace');
      final rawWars = json['wars'] as List<dynamic>;
      for (final value in rawWars) {
        (value as Map<String, dynamic>).remove('lastPeaceOfferDay');
      }

      final decoded = SaveCodec.decode(json);

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(decoded.pendingPeace, isNull);
      expect(decoded.wars.first.lastPeaceOfferDay, -1);
    });

    test('победа позволяет получить репарации', () {
      final base = occupiedWorld(both: true, victories: 3);
      final war = base.wars.first;

      PeaceOutcome? accepted;
      for (var seed = 0; seed < 300 && accepted == null; seed += 1) {
        final state = base.copyWith(seed: seed);
        final result = proposePeace(state, war.id, PeaceOffer.reparations);
        if (result.accepted) accepted = result;
      }

      expect(accepted, isNotNull);
      expect(
        accepted!.state.player.treasury,
        greaterThan(base.player.treasury),
      );
      expect(accepted.state.wars, isEmpty);
    });

    test('аннексия передаёт оккупированные регионы победителю', () {
      final base = occupiedWorld(both: true, victories: 3);
      final war = base.wars.first;

      PeaceOutcome? accepted;
      for (var seed = 0; seed < 500 && accepted == null; seed += 1) {
        final state = base.copyWith(seed: seed);
        final result = proposePeace(state, war.id, PeaceOffer.annexOccupied);
        if (result.accepted) accepted = result;
      }

      expect(accepted, isNotNull);
      expect(accepted!.state.regions['BBB-1']!.ownerId, 'AAA');
      expect(accepted.state.regions['BBB-2']!.ownerId, 'AAA');
      expect(accepted.state.wars, isEmpty);
      expect(accepted.state.countries['BBB']!.gdp, lessThan(300));
    });

    test('капитуляция выплачивает репарации и завершает войну', () {
      final base = warWorld().copyWith(
        wars: [
          const War(
            id: 'AAA|BBB|0',
            attackerId: 'AAA',
            defenderId: 'BBB',
            startDay: 0,
            defenderVictories: 5,
          ),
        ],
        regions: {
          ...warWorld().regions,
          'AAA-1': warWorld().regions['AAA-1']!.copyWith(occupierId: 'BBB'),
        },
      );
      final war = base.wars.first;
      final result = proposePeace(base, war.id, PeaceOffer.capitulate);

      expect(result.ok, isTrue);
      expect(result.state.wars, isEmpty);
      expect(result.state.player.treasury, lessThan(base.player.treasury));
    });

    test('полная оккупация через 30 дней аннексирует страну', () {
      var state = occupiedWorld(both: true);

      for (var day = 0; day < 32; day += 1) {
        state = advanceDay(state).state;
      }

      expect(state.wars, isEmpty);
      expect(state.regions['BBB-1']!.ownerId, 'AAA');
      expect(state.regions['BBB-2']!.ownerId, 'AAA');
    });
  });

  group('сохранения', () {
    test('войны и оккупация переживают сохранение', () {
      final state = occupiedWorld(both: true);
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.wars, hasLength(1));
      expect(decoded.wars.first.attackerId, 'AAA');
      expect(decoded.regions['BBB-1']!.occupierId, 'AAA');
      expect(decoded.regions['BBB-1']!.neighbors, contains('AAA-1'));
    });

    test('сохранение v3 мигрирует до текущей схемы', () {
      final json = SaveCodec.encode(occupiedWorld());
      json['schemaVersion'] = 3;
      json.remove('wars');
      final rawRegions = json['regions'] as Map<String, dynamic>;
      for (final value in rawRegions.values) {
        final region = value as Map<String, dynamic>;
        region.remove('occupierId');
        region.remove('neighbors');
      }

      final decoded = SaveCodec.decode(json);

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(decoded.wars, isEmpty);
      expect(decoded.regions['BBB-1']!.occupierId, '');
      expect(decoded.regions['BBB-1']!.neighbors, isEmpty);
    });
  });

  group('конфликты', () {
    test('бой попадает в историю войны с потерями', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final result = attackRegion(
        state,
        war.id,
        'BBB-1',
        sourceRegionId: 'AAA-1',
      );

      expect(result.ok, isTrue);
      final updated = result.state.wars.first;
      expect(updated.battles, hasLength(1));
      expect(updated.battles.first.regionId, 'BBB-1');
      expect(updated.battles.first.attackerId, 'AAA');
      expect(updated.attackerLosses + updated.defenderLosses, greaterThan(0));
      if (updated.battles.first.success) {
        expect(updated.attackerCaptures, 1);
      }
    });

    test('захваченные регионы делятся по сторонам войны', () {
      final state = occupiedWorld();
      final war = state.wars.first;
      final byAttacker = warOccupiedRegions(state, war, byAttacker: true);
      final byDefender = warOccupiedRegions(state, war, byAttacker: false);

      expect(byAttacker.map((region) => region.id), contains('BBB-1'));
      expect(byDefender, isEmpty);
    });

    test('потери и захваты копятся по сторонам', () {
      var state = declaredWorld();
      state = recordWarBattle(
        state,
        state.wars.first,
        attackerId: 'AAA',
        defenderId: 'BBB',
        regionId: 'BBB-1',
        regionName: 'BBB-1',
        success: true,
        attackerLoss: 3,
        defenderLoss: 12,
      );
      expect(state.wars.first.attackerLosses, 3);
      expect(state.wars.first.defenderLosses, 12);
      expect(state.wars.first.attackerCaptures, 1);

      state = recordWarBattle(
        state,
        state.wars.first,
        attackerId: 'BBB',
        defenderId: 'AAA',
        regionId: 'AAA-1',
        regionName: 'AAA-1',
        success: false,
        attackerLoss: 4,
        defenderLoss: 2,
      );
      expect(state.wars.first.attackerLosses, 5);
      expect(state.wars.first.defenderLosses, 16);
      expect(state.wars.first.defenderCaptures, 0);
      expect(state.wars.first.battles, hasLength(2));
    });

    test('история конфликта сохраняется и читается', () {
      final state = declaredWorld();
      final war = state.wars.first;
      final result = attackRegion(
        state,
        war.id,
        'BBB-1',
        sourceRegionId: 'AAA-1',
      );
      final decoded = SaveCodec.decode(SaveCodec.encode(result.state));
      final saved = decoded.wars.first;

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(saved.battles, hasLength(1));
      expect(saved.attackerLosses + saved.defenderLosses, greaterThan(0));
    });

    test('сохранение v10 получает пустую историю конфликтов', () {
      final json = SaveCodec.encode(occupiedWorld());
      json['schemaVersion'] = 10;
      for (final item in (json['wars'] as List)) {
        final war = item as Map<String, dynamic>;
        war.remove('attackerLosses');
        war.remove('defenderLosses');
        war.remove('attackerCaptures');
        war.remove('defenderCaptures');
        war.remove('battles');
      }

      final decoded = SaveCodec.decode(json);
      final war = decoded.wars.first;

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(war.attackerLosses, 0);
      expect(war.defenderLosses, 0);
      expect(war.attackerCaptures, 0);
      expect(war.defenderCaptures, 0);
      expect(war.battles, isEmpty);
    });
  });

  test('снабжение падает с расстоянием от столицы', () {
    final near = region(
      'AAA-1',
      country: 'AAA',
      gdp: 100,
      population: 10,
    ).copyWith(mapX: 0.1, mapY: 0.1);
    final far = region(
      'AAA-2',
      country: 'AAA',
      gdp: 100,
      population: 10,
    ).copyWith(mapX: 0.8, mapY: 0.8);
    final state = WorldState(
      seed: 42,
      day: 10,
      playerCountryId: 'AAA',
      config: EconomyConfig.defaults,
      news: const [],
      countries: {
        'AAA': country(
          'AAA',
          gdp: 1000,
          population: 100,
        ).copyWith(capitalRegionId: 'AAA-1'),
      },
      regions: {'AAA-1': near, 'AAA-2': far},
    );

    expect(
      supplyLineFactor(state, 'AAA', near),
      greaterThan(supplyLineFactor(state, 'AAA', far)),
    );
    expect(supplyLineFactor(state, 'AAA', near), greaterThan(0.9));
    expect(supplyLineFactor(state, 'AAA', far), lessThan(0.9));
  });
}
