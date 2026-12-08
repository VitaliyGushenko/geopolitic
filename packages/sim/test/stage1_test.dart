import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double population = 50,
  double army = 100,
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
    treasury: gdp * 0.03,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: army,
  );
}

RegionState region(
  String id, {
  required String owner,
  List<String> neighbors = const [],
  String occupier = '',
  double troops = 0,
  double gdp = 100,
  double population = 10,
  double control = 100,
  bool capital = false,
  double mapX = 0.5,
  double mapY = 0.5,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    occupierId: occupier,
    neighbors: neighbors,
    troops: troops,
    gdp: gdp,
    population: population,
    unrest: 0,
    fortification: 0,
    control: control,
    isCapital: capital,
    mapX: mapX,
    mapY: mapY,
  );
}

WorldState world({
  required Map<String, CountryState> countries,
  required Map<String, RegionState> regions,
  List<War> wars = const [],
  int day = 0,
}) {
  return WorldState(
    seed: 42,
    day: day,
    playerCountryId: 'AAA',
    countries: countries,
    regions: regions,
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: wars,
  );
}

void main() {
  group('оперативный темп и контроль', () {
    test('частичная атака оставляет войска в источнике', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state = world(
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 5000, army: 100),
          'BBB': country('BBB', gdp: 300, army: 5),
        },
        regions: {
          'AAA-1': region(
            'AAA-1',
            owner: 'AAA',
            neighbors: ['BBB-1'],
            troops: 100,
            capital: true,
          ),
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            neighbors: ['AAA-1'],
            troops: 1,
          ),
        },
      );

      final estimate = battleEstimate(
        state,
        state.wars.first,
        'BBB-1',
        sourceRegionId: 'AAA-1',
        troops: 40,
      );
      expect(estimate.attackerTroops, 40);
      expect(estimate.attackFactors, isNotEmpty);
      expect(estimate.defenseFactors, isNotEmpty);

      final result = attackRegion(
        state,
        state.wars.first.id,
        'BBB-1',
        sourceRegionId: 'AAA-1',
        troops: 40,
      );
      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.state.regions['BBB-1']!.controllerId, 'AAA');
      expect(result.state.regions['BBB-1']!.control, lessThan(60));
      expect(result.state.regions['AAA-1']!.troops, greaterThanOrEqualTo(60));
    });

    test('из незакреплённой оккупации нельзя наступать', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state = world(
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 5000),
          'BBB': country('BBB', gdp: 300),
        },
        regions: {
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'AAA',
            control: 30,
            troops: 50,
            neighbors: ['BBB-2'],
          ),
          'BBB-2': region(
            'BBB-2',
            owner: 'BBB',
            neighbors: ['BBB-1'],
            troops: 5,
          ),
        },
      );

      final estimate = battleEstimate(
        state,
        state.wars.first,
        'BBB-2',
        sourceRegionId: 'BBB-1',
      );
      expect(estimate.canAttack, isFalse);
      expect(estimate.reason, contains('не закреплён'));
    });

    test('контроль растёт с гарнизоном и падает без него', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state = world(
        day: 1,
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 5000),
          'BBB': country('BBB', gdp: 300),
        },
        regions: {
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'AAA',
            troops: 10,
            control: 30,
            gdp: 100,
            population: 10,
          ),
          'BBB-2': region(
            'BBB-2',
            owner: 'BBB',
            occupier: 'AAA',
            troops: 0,
            control: 30,
            gdp: 100,
            population: 10,
          ),
        },
      );

      final next = advanceWarDay(state, 1);
      expect(next.regions['BBB-1']!.control, greaterThan(30));
      expect(next.regions['BBB-2']!.control, lessThan(30));
    });

    test('военный счёт учитывает контроль', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      RegionState bbb(double control) => region(
        'BBB-1',
        owner: 'BBB',
        occupier: 'AAA',
        control: control,
        troops: 10,
        gdp: 1000,
        population: 50,
      );
      final low = world(
        wars: [war],
        countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
        regions: {'BBB-1': bbb(30)},
      );
      final high = low.copyWith(regions: {'BBB-1': bbb(100)});

      expect(
        warScoreFor(high, high.wars.first, 'AAA'),
        greaterThan(warScoreFor(low, low.wars.first, 'AAA')),
      );
    });

    test('полная оккупация требует закрепления', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      WorldState stateWith(double control) => world(
        day: 5,
        wars: [war],
        countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
        regions: {
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'AAA',
            troops: 10,
            control: control,
          ),
          'BBB-2': region(
            'BBB-2',
            owner: 'BBB',
            occupier: 'AAA',
            troops: 10,
            control: control,
            neighbors: ['BBB-1'],
          ),
        },
      );

      final loose = advanceWarDay(stateWith(30), 5);
      expect(loose.wars.first.fullOccupationSince, isNull);
      final solid = advanceWarDay(stateWith(95), 5);
      expect(solid.wars.first.fullOccupationSince, isNotNull);
    });

    test('перерезанный путь снабжения снижает снабжение', () {
      final state = world(
        countries: {
          'AAA': country('AAA', gdp: 1000).copyWith(capitalRegionId: 'A1'),
        },
        regions: {
          'A1': region(
            'A1',
            owner: 'AAA',
            capital: true,
            neighbors: ['A2'],
            mapX: 0.1,
            mapY: 0.1,
          ),
          'A2': region(
            'A2',
            owner: 'AAA',
            neighbors: ['A1', 'A3'],
            mapX: 0.4,
            mapY: 0.4,
          ),
          'A3': region(
            'A3',
            owner: 'AAA',
            neighbors: ['A2'],
            mapX: 0.8,
            mapY: 0.8,
          ),
        },
      );
      final connected = supplyLineFactor(state, 'AAA', state.regions['A3']!);
      final cut = state.copyWith(
        regions: {
          ...state.regions,
          'A2': state.regions['A2']!.copyWith(occupierId: 'BBB', control: 100),
        },
      );
      final cutSupply = supplyLineFactor(cut, 'AAA', cut.regions['A3']!);

      expect(connected, greaterThan(0.9));
      expect(cutSupply, lessThan(connected));
    });
  });

  group('очередь писем', () {
    PendingNote note(String id, NoteKind kind, int day) => PendingNote(
      id: id,
      kind: kind,
      fromCountryId: 'BBB',
      day: day,
      text: id,
    );

    test('второе письмо ждёт, а не блокируется', () {
      var state = world(
        countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
        regions: const {},
      );
      state = enqueueNote(state, note('first', NoteKind.treatyOffer, 1));
      state = enqueueNote(state, note('second', NoteKind.treatyOffer, 2));

      expect(state.pendingNote!.id, 'first');
      expect(state.noteQueue, hasLength(1));
      final cleared = state.copyWith(clearPendingNote: true);
      expect(cleared.pendingNote!.id, 'second');
      expect(cleared.noteQueue, isEmpty);
    });

    test('важное письмо потесняет текущее', () {
      var state = world(
        countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
        regions: const {},
      );
      state = enqueueNote(state, note('offer', NoteKind.treatyOffer, 1));
      state = enqueueNote(state, note('warning', NoteKind.troopWarning, 2));

      expect(state.pendingNote!.kind, NoteKind.troopWarning);
      expect(state.noteQueue.single.id, 'offer');
    });
  });

  group('журнал решений', () {
    test('стратегические записи не вытесняются бытовыми', () {
      var state = world(countries: {'AAA': country('AAA')}, regions: const {});
      state = recordAiDecision(
        state,
        countryId: 'AAA',
        action: 'war',
        summary: 'война',
      );
      for (var index = 0; index < 2105; index += 1) {
        state = recordAiDecision(
          state,
          countryId: 'AAA',
          action: 'event',
          summary: 'событие $index',
        );
      }

      expect(state.aiDecisions.length, lessThanOrEqualTo(2000));
      expect(
        state.aiDecisions.any(
          (item) =>
              item.action == 'war' &&
              item.importance == DecisionImportance.strategic,
        ),
        isTrue,
      );
    });
  });

  group('война и мир', () {
    test('превью показывает фронт, а не только общую армию', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state = world(
        wars: [war],
        countries: {
          'AAA': country('AAA', army: 200),
          'BBB': country('BBB', army: 100),
        },
        regions: {
          'AAA-1': region(
            'AAA-1',
            owner: 'AAA',
            neighbors: ['BBB-1'],
            troops: 20,
          ),
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            neighbors: ['AAA-1'],
            troops: 30,
          ),
        },
      );

      final preview = warDeclarationPreview(state, 'AAA', 'BBB');
      expect(preview.ownTotal, 200);
      expect(preview.enemyTotal, 100);
      expect(preview.ownFront, 20);
      expect(preview.enemyFront, 30);
      expect(preview.frontWarning, isNotNull);
    });

    test('аннексия требует закреплённого региона', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      WorldState stateWith(double control) => world(
        wars: [war],
        countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
        regions: {
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'AAA',
            control: control,
            troops: 10,
          ),
        },
      );

      expect(
        annexableRegions(stateWith(30), stateWith(30).wars.first),
        isEmpty,
      );
      expect(
        annexableRegions(stateWith(80), stateWith(80).wars.first),
        hasLength(1),
      );
    });
  });

  group('фронты', () {
    test('фронт создаётся, меняет приказ и сохраняется', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      var state = world(
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 5000, army: 100),
          'BBB': country('BBB', gdp: 300, army: 20),
        },
        regions: {
          'AAA-1': region(
            'AAA-1',
            owner: 'AAA',
            neighbors: ['AAA-2', 'BBB-1'],
            troops: 50,
            capital: true,
          ),
          'AAA-2': region(
            'AAA-2',
            owner: 'AAA',
            neighbors: ['AAA-1'],
            troops: 50,
          ),
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            neighbors: ['AAA-1'],
            troops: 10,
          ),
        },
      );
      final result = formFront(
        state,
        countryId: 'AAA',
        targetRegionIds: ['AAA-1', 'AAA-2'],
        warId: war.id,
        stance: FrontStance.attack,
        objectiveRegionId: 'BBB-1',
      );
      expect(result.ok, isTrue);
      expect(result.state.fronts, hasLength(1));
      final front = result.state.fronts.first;
      expect(front.countryId, 'AAA');
      expect(front.warId, war.id);
      expect(front.regionIds, containsAll(['AAA-1', 'AAA-2']));

      final defended = setFrontStance(
        result.state,
        front.id,
        FrontStance.defend,
      );
      expect(defended.fronts.first.stance, FrontStance.defend);

      final decoded = SaveCodec.decode(SaveCodec.encode(defended));
      expect(decoded.fronts, hasLength(1));
      expect(decoded.fronts.first.stance, FrontStance.defend);
      expect(decoded.fronts.first.regionIds, containsAll(['AAA-1', 'AAA-2']));
    });

    test('атака с фронта идёт один раз в день', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state =
          world(
            day: 2,
            wars: [war],
            countries: {
              'AAA': country('AAA', gdp: 5000, army: 100),
              'BBB': country('BBB', gdp: 300, army: 20),
            },
            regions: {
              'AAA-1': region(
                'AAA-1',
                owner: 'AAA',
                neighbors: ['BBB-1', 'BBB-2'],
                troops: 100,
                capital: true,
              ),
              'BBB-1': region(
                'BBB-1',
                owner: 'BBB',
                neighbors: ['AAA-1'],
                troops: 1,
              ),
              'BBB-2': region(
                'BBB-2',
                owner: 'BBB',
                neighbors: ['AAA-1', 'BBB-1'],
                troops: 1,
              ),
            },
          ).copyWith(
            fronts: [
              Front(
                id: 'front-1',
                countryId: 'AAA',
                warId: war.id,
                name: 'Тестовый фронт',
                regionIds: const ['AAA-1'],
                createdDay: 0,
              ),
            ],
          );

      final first = attackFromFront(state, 'front-1', 'BBB-1');
      expect(first.ok, isTrue);
      expect(first.state.regions['BBB-1']!.controllerId, 'AAA');
      expect(first.state.fronts.first.lastOperationDay, 2);

      final second = attackFromFront(first.state, 'front-1', 'BBB-2');
      expect(second.ok, isFalse);
      expect(second.message, contains('уже действовал'));
    });

    test('фронт видит свои цели и войска', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state = world(
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 5000, army: 100),
          'BBB': country('BBB', gdp: 300, army: 20),
        },
        regions: {
          'AAA-1': region(
            'AAA-1',
            owner: 'AAA',
            neighbors: ['BBB-1'],
            troops: 30,
            capital: true,
          ),
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            neighbors: ['AAA-1'],
            troops: 5,
          ),
        },
      );
      const front = Front(
        id: 'front-1',
        countryId: 'AAA',
        warId: 'AAA|BBB|0',
        name: 'Фронт',
        regionIds: ['AAA-1'],
        createdDay: 0,
      );

      expect(frontTroops(state, front), 30);
      final targets = frontAttackTargets(state, front);
      expect(targets.map((region) => region.id), contains('BBB-1'));
    });

    test('ИИ отводит фронт, когда проигрывает', () {
      final war = War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0);
      final state = world(
        day: 20,
        wars: [war],
        countries: {
          'AAA': country('AAA', gdp: 1000),
          'BBB': country(
            'BBB',
            gdp: 500,
            army: 40,
          ).copyWith(capitalRegionId: 'BBB-3', frontRegionIds: const ['BBB-2']),
          'CCC': country('CCC', gdp: 2000, army: 300),
        },
        regions: {
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'CCC',
            control: 90,
            troops: 30,
          ),
          'BBB-2': region(
            'BBB-2',
            owner: 'BBB',
            neighbors: ['BBB-1', 'BBB-3'],
            troops: 60,
          ),
          'BBB-3': region(
            'BBB-3',
            owner: 'BBB',
            neighbors: ['BBB-2'],
            troops: 10,
            capital: true,
          ),
        },
      );

      final next = advanceAi(state);
      expect(
        next.fronts.where((front) => front.countryId == 'BBB'),
        isNotEmpty,
      );
      final front = next.fronts.firstWhere(
        (item) => item.countryId == 'BBB' && item.warId == war.id,
      );
      expect(front.stance, FrontStance.withdraw);
      expect(
        next.movements.any(
          (movement) => movement.countryId == 'BBB' && movement.toReserve,
        ),
        isTrue,
      );
      expect(frontIsRetreating(next, 'BBB', war.id), isTrue);
    });

    test('отступление фронта отправляет войска в резерв маршем', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final state =
          world(
            day: 3,
            wars: [war],
            countries: {
              'AAA': country('AAA', gdp: 5000, army: 200),
              'BBB': country('BBB', gdp: 300, army: 20),
            },
            regions: {
              'AAA-1': region(
                'AAA-1',
                owner: 'AAA',
                neighbors: ['AAA-2'],
                capital: true,
                troops: 10,
              ),
              'AAA-2': region(
                'AAA-2',
                owner: 'AAA',
                neighbors: ['AAA-1', 'BBB-1'],
                troops: 60,
              ),
              'BBB-1': region(
                'BBB-1',
                owner: 'BBB',
                neighbors: ['AAA-2'],
                troops: 50,
              ),
            },
          ).copyWith(
            fronts: [
              Front(
                id: 'front-1',
                countryId: 'AAA',
                warId: war.id,
                name: 'Фронт',
                regionIds: const ['AAA-2'],
                createdDay: 0,
              ),
            ],
          );

      final result = retreatFront(state, 'front-1');
      expect(result.ok, isTrue);
      expect(result.state.fronts.first.stance, FrontStance.withdraw);
      expect(result.state.regions['AAA-2']!.troops, lessThan(60));
      expect(
        result.state.movements.any(
          (movement) => movement.countryId == 'AAA' && movement.toReserve,
        ),
        isTrue,
      );
      expect(frontIsRetreating(result.state, 'AAA', war.id), isTrue);

      final arrived = advanceArmyMovements(result.state);
      expect(
        arrived.movements.where((movement) => movement.toReserve),
        isEmpty,
      );
      expect(arrived.regions['AAA-1']!.troops, 10);
      expect(armyReserveFor(arrived, 'AAA'), greaterThan(10));
    });
  });

  test('контроль и очередь писем переживают сохранение', () {
    var state = world(
      countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
      regions: {
        'BBB-1': region('BBB-1', owner: 'BBB', occupier: 'AAA', control: 42),
      },
    );
    state = enqueueNote(
      state,
      PendingNote(
        id: 'n1',
        kind: NoteKind.treatyOffer,
        fromCountryId: 'BBB',
        day: 1,
        text: 'n1',
      ),
    );
    state = enqueueNote(
      state,
      PendingNote(
        id: 'n2',
        kind: NoteKind.treatyOffer,
        fromCountryId: 'BBB',
        day: 2,
        text: 'n2',
      ),
    );

    final decoded = SaveCodec.decode(SaveCodec.encode(state));
    expect(decoded.regions['BBB-1']!.control, 42);
    expect(decoded.noteQueue.single.id, 'n2');
  });
}
