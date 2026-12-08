import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  required double army,
  required String capital,
}) {
  return CountryState(
    id: id,
    name: id,
    population: 40,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.03,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 1,
    army: army,
    capitalRegionId: capital,
  );
}

RegionState _region(
  String id, {
  required String owner,
  required List<String> neighbors,
  double troops = 0,
  bool isCoastal = false,
  bool isPort = false,
  double mapX = 0.5,
  double mapY = 0.5,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: 100,
    unrest: 0,
    fortification: 0,
    isCoastal: isCoastal,
    isPort: isPort,
    mapX: mapX,
    mapY: mapY,
  );
}

WorldState _world({List<War> wars = const []}) {
  return WorldState(
    seed: 7,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', army: 100, capital: 'A1'),
      'BBB': _country('BBB', army: 50, capital: 'B1'),
    },
    regions: {
      'A1': _region('A1', owner: 'AAA', neighbors: ['A2'], troops: 40),
      'A2': _region('A2', owner: 'AAA', neighbors: ['A1', 'A3'], troops: 30),
      'A3': _region('A3', owner: 'AAA', neighbors: ['A2', 'B1'], troops: 0),
      'B1': _region('B1', owner: 'BBB', neighbors: ['A3', 'B2'], troops: 10),
      'B2': _region('B2', owner: 'BBB', neighbors: ['B1', 'A3'], troops: 0),
    },
    news: const [],
    config: EconomyConfig.defaults,
    wars: wars,
  );
}

/// Мир с отрезанным прибрежным регионом A3 и сухопутным тупиком A4.
WorldState _frontWorld() {
  return WorldState(
    seed: 7,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', army: 100, capital: 'A1'),
      'BBB': _country('BBB', army: 50, capital: 'B1'),
    },
    regions: {
      'A1': _region(
        'A1',
        owner: 'AAA',
        neighbors: ['A2'],
        troops: 70,
        isCoastal: true,
        isPort: true,
        mapX: 0.20,
        mapY: 0.40,
      ),
      'A2': _region(
        'A2',
        owner: 'AAA',
        neighbors: ['A1'],
        troops: 30,
        mapX: 0.24,
        mapY: 0.40,
      ),
      'A3': _region(
        'A3',
        owner: 'AAA',
        neighbors: const [],
        isCoastal: true,
        isPort: true,
        mapX: 0.30,
        mapY: 0.40,
      ),
      'A4': _region(
        'A4',
        owner: 'AAA',
        neighbors: const [],
        mapX: 0.36,
        mapY: 0.40,
      ),
      'B1': _region('B1', owner: 'BBB', neighbors: ['A2'], troops: 10),
    },
    news: const [],
    config: EconomyConfig.defaults,
  );
}

WorldState _clearStaff(WorldState state) {
  final player = state.countries[state.playerCountryId]!;
  return state.copyWith(
    countries: {
      ...state.countries,
      player.id: player.copyWith(armyMovementUsed: 0),
    },
  );
}

/// Мир с двумя отдельными участками фронта и глубоким тылом A5.
WorldState _splitWorld() {
  return WorldState(
    seed: 11,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', army: 100, capital: 'A5'),
      'BBB': _country('BBB', army: 50, capital: 'B1'),
    },
    regions: {
      'A1': _region('A1', owner: 'AAA', neighbors: ['A2', 'A5', 'B1']),
      'A2': _region('A2', owner: 'AAA', neighbors: ['A1', 'A5']),
      'A3': _region('A3', owner: 'AAA', neighbors: ['A4', 'A5', 'B2']),
      'A4': _region('A4', owner: 'AAA', neighbors: ['A3']),
      'A5': _region(
        'A5',
        owner: 'AAA',
        neighbors: ['A1', 'A2', 'A3'],
        troops: 100,
      ),
      'B1': _region('B1', owner: 'BBB', neighbors: ['A1'], troops: 10),
      'B2': _region('B2', owner: 'BBB', neighbors: ['A3'], troops: 10),
    },
    news: const [],
    config: EconomyConfig.defaults,
  );
}

WorldState _advanceToArrival(WorldState state) {
  var next = state;
  for (var day = 0; day < 20 && next.movements.isNotEmpty; day += 1) {
    next = advanceArmyMovements(next);
  }
  expect(next.movements, isEmpty);
  return next;
}

void main() {
  group('колонны войск', () {
    test('дальний марш идёт по соседям и прибывает через N дней', () {
      final state = _world();
      final result = orderArmyMove(
        state,
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      );

      expect(result.ok, isTrue);
      expect(result.state.regions['A1']!.troops, 30);
      expect(result.state.regions['A3']!.troops, 0);
      expect(result.state.movements, hasLength(1));
      final movement = result.state.movements.single;
      expect(movement.path, ['A1', 'A2', 'A3']);
      expect(movement.remainingDays, 2);
      expect(movement.totalDays, 2);
      expect(movement.progressFraction, 0);
      expect(armyReserve(result.state, 'AAA'), 30);

      final dayOne = advanceArmyMovements(result.state);
      expect(dayOne.regions['A3']!.troops, 0);
      expect(dayOne.movements.single.remainingDays, 1);
      expect(dayOne.movements.single.progressFraction, 0.5);

      final dayTwo = advanceArmyMovements(dayOne);
      expect(dayTwo.regions['A3']!.troops, 10);
      expect(dayTwo.movements, isEmpty);
      expect(armyReserve(dayTwo, 'AAA'), 30);
    });

    test('нет пути — приказа нет', () {
      final base = _world();
      final blocked = base.copyWith(
        regions: {
          ...base.regions,
          'A2': base.regions['A2']!.copyWith(occupierId: 'BBB'),
        },
      );

      final result = orderArmyMove(
        blocked,
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 5,
      );

      expect(result.ok, isFalse);
      expect(result.state.movements, isEmpty);
      expect(result.message, contains('Нет пути'));
    });

    test('отрезанный прибрежный регион получает войска морем', () {
      final result = orderArmyMove(
        _frontWorld(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      );

      expect(result.ok, isTrue);
      expect(result.message, contains('морем'));
      final movement = result.state.movements.single;
      expect(movement.mode, ArmyMoveMode.naval);
      expect(movement.attackOnArrival, isFalse);
      expect(movement.path, ['A1', 'A3']);
      expect(movement.remainingDays, greaterThanOrEqualTo(2));

      var next = result.state;
      for (var day = 0; day < 10 && next.movements.isNotEmpty; day += 1) {
        next = advanceArmyMovements(next);
      }
      expect(next.movements, isEmpty);
      expect(next.regions['A3']!.troops, 10);
    });

    test('отрезанный сухопутный регион честно отклоняет приказ', () {
      final result = orderArmyMove(
        _frontWorld(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A4',
        troops: 10,
      );

      expect(result.ok, isFalse);
      expect(result.message, contains('морского'));
      expect(result.state.movements, isEmpty);
    });

    test('фронт отправляет войска в отрезанный порт морем', () {
      final result = formFront(
        _frontWorld(),
        countryId: 'AAA',
        targetRegionIds: ['A1', 'A2', 'A3'],
      );

      expect(result.ok, isTrue);
      expect(result.message, isNot(contains('Нет пути')));
      final sea = result.state.movements.where(
        (movement) =>
            movement.mode == ArmyMoveMode.naval &&
            movement.destinationRegionId == 'A3',
      );
      expect(sea, isNotEmpty);

      var next = result.state;
      for (var day = 0; day < 10 && next.movements.isNotEmpty; day += 1) {
        next = advanceArmyMovements(next);
      }
      expect(next.movements, isEmpty);
      expect(next.regions['A3']!.troops, greaterThan(0));
    });

    test('фронт называет регион, куда нет ни земли, ни моря', () {
      final result = formFront(
        _frontWorld(),
        countryId: 'AAA',
        targetRegionIds: ['A1', 'A2', 'A4'],
      );

      expect(result.ok, isTrue);
      expect(result.message, contains('Нет пути в: A4'));
    });

    test('резерв не тратится дважды, пока колонна в пути', () {
      final state = _world();
      final reserveBefore = armyReserve(state, 'AAA');
      final result = orderArmyMove(
        state,
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
        fromReserve: true,
      );

      expect(result.ok, isTrue);
      expect(result.state.regions['A1']!.troops, 40);
      expect(armyReserve(result.state, 'AAA'), reserveBefore - 10);
      expect(armyInTransit(result.state, 'AAA'), 10);

      final again = orderArmyMove(
        result.state,
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 25,
        fromReserve: true,
        ignoreDailyLimit: true,
      );
      expect(again.ok, isFalse);
    });

    test('фронт равномерно распределяет армию и не дублирует приказ', () {
      final state = _world();
      final result = formFront(
        state,
        countryId: 'AAA',
        targetRegionIds: ['A1', 'A2', 'A3'],
      );

      expect(result.ok, isTrue);
      expect(result.state.movements, isNotEmpty);
      expect(result.state.countries['AAA']!.armyMovementUsed, greaterThan(0));
      expect(result.state.countries['AAA']!.frontRegionIds, ['A1', 'A2', 'A3']);

      var next = result.state;
      for (var day = 0; day < 3; day += 1) {
        next = advanceArmyMovements(next);
      }
      expect(next.regions['A1']!.troops, closeTo(100 / 3, 0.6));
      expect(next.regions['A2']!.troops, closeTo(100 / 3, 0.6));
      expect(next.regions['A3']!.troops, closeTo(100 / 3, 0.6));
      expect(next.movements, isEmpty);

      final repeated = formFront(
        _clearStaff(next),
        countryId: 'AAA',
        targetRegionIds: ['A1', 'A2', 'A3'],
      );
      expect(repeated.ok, isTrue);
      expect(repeated.state.movements, isEmpty);
      expect(repeated.message, contains('уже сбалансирован'));
    });

    test('ИИ перебрасывает войска теми же колоннами, а не телепортом', () {
      final state = _world(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
      );
      final next = deployArmyToWarFronts(state, 'AAA');

      expect(next.movements, isNotEmpty);
      expect(next.regions['A3']!.troops, 0);
      expect(next.countries['AAA']!.armyMovementUsed, greaterThan(0));
      expect(next.countries['AAA']!.frontRegionIds, contains('A3'));

      final arrived = advanceArmyMovements(
        advanceArmyMovements(advanceArmyMovements(next)),
      );
      expect(arrived.regions['A3']!.troops, greaterThan(0));
    });

    test('чужие колонны видны только при активной разведке', () {
      final moved = orderArmyMove(
        _world(),
        countryId: 'BBB',
        sourceRegionId: 'B1',
        targetRegionId: 'B2',
        troops: 6,
      ).state;
      expect(moved.movements, hasLength(1));

      expect(movementsVisibleTo(moved, 'AAA'), isEmpty);
      expect(
        visibleIncomingTroopsToRegions(
          moved,
          observerId: 'AAA',
          countryId: 'BBB',
          destinationRegionIds: const {'B2'},
        ),
        0,
      );

      final withIntel = moved.copyWith(
        intelReveals: [
          const IntelReveal(
            actorId: 'AAA',
            targetId: 'BBB',
            startDay: 0,
            expiresDay: 30,
          ),
        ],
      );
      expect(movementsVisibleTo(withIntel, 'AAA'), hasLength(1));
      expect(
        visibleIncomingTroopsToRegions(
          withIntel,
          observerId: 'AAA',
          countryId: 'BBB',
          destinationRegionIds: const {'B2'},
        ),
        closeTo(6, 0.001),
      );
    });

    test('объявленный фронт переживает сохранение', () {
      final front = formFront(
        _world(),
        countryId: 'AAA',
        targetRegionIds: const ['A1', 'A2', 'A3'],
        share: 0.5,
      ).state;
      final decoded = SaveCodec.decode(SaveCodec.encode(front));

      expect(decoded.countries['AAA']!.frontRegionIds, ['A1', 'A2', 'A3']);
      expect(decoded.fronts.single.share, 0.5);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });

    test('колонны переживают сохранение', () {
      final moved = orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 12,
      ).state;

      final decoded = SaveCodec.decode(SaveCodec.encode(moved));

      expect(decoded.movements, hasLength(1));
      final movement = decoded.movements.single;
      expect(movement.troops, 12);
      expect(movement.path, ['A1', 'A2', 'A3']);
      expect(movement.remainingDays, 2);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });

    test('отмена марша разворачивает колонну, а не телепортирует', () {
      var state = orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      ).state;
      state = advanceArmyMovements(state);
      expect(state.movements.single.currentRegionId, 'A2');
      expect(state.regions['A2']!.troops, 30);

      final cancelled = cancelMovement(
        state,
        countryId: 'AAA',
        movementId: state.movements.single.id,
      );

      expect(cancelled.ok, isTrue);
      expect(cancelled.state.movements, hasLength(1));
      final retreat = cancelled.state.movements.single;
      expect(retreat.retreating, isTrue);
      expect(retreat.path, ['A2', 'A1']);
      expect(retreat.destinationRegionId, 'A1');
      expect(cancelled.state.regions['A2']!.troops, 30);

      final home = advanceArmyMovements(cancelled.state);
      expect(home.movements, isEmpty);
      expect(home.regions['A1']!.troops, 40);
    });

    test('отмена до выхода возвращает войска в исходный регион', () {
      final moved = orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      ).state;
      expect(moved.regions['A1']!.troops, 30);

      final cancelled = cancelMovement(
        moved,
        countryId: 'AAA',
        movementId: moved.movements.single.id,
      );

      expect(cancelled.ok, isTrue);
      expect(cancelled.state.movements, isEmpty);
      expect(cancelled.state.regions['A1']!.troops, 40);
    });

    test('потеря региона под колонной разворачивает её домой', () {
      var state = orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      ).state;
      state = advanceArmyMovements(state);
      state = state.copyWith(
        regions: {
          ...state.regions,
          'A2': state.regions['A2']!.copyWith(occupierId: 'BBB'),
        },
      );

      final retreated = advanceArmyMovements(state);

      expect(retreated.movements, hasLength(1));
      final retreat = retreated.movements.single;
      expect(retreat.retreating, isTrue);
      expect(retreat.destinationRegionId, 'A1');
      expect(retreat.path, ['A2', 'A1']);

      final home = advanceArmyMovements(retreated);
      expect(home.movements, isEmpty);
      expect(home.regions['A1']!.troops, 40);
    });

    test('ИИ переставляет фронт не чаще раза в 10 дней', () {
      final base = _world(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
      );
      final first = deployArmyToWarFronts(base, 'AAA');
      expect(first.movements, isNotEmpty);
      expect(first.countries['AAA']!.lastFrontDay, 0);
      final active = first.movements.length;

      final sameDay = deployArmyToWarFronts(_clearStaff(first), 'AAA');
      expect(sameDay.movements.length, active);
      expect(sameDay.countries['AAA']!.lastFrontDay, 0);

      final dayNine = deployArmyToWarFronts(
        _clearStaff(sameDay.copyWith(day: 9)),
        'AAA',
      );
      expect(dayNine.movements.length, active);
      expect(dayNine.countries['AAA']!.lastFrontDay, 0);

      final dayTen = deployArmyToWarFronts(
        _clearStaff(sameDay.copyWith(day: 10)),
        'AAA',
      );
      expect(dayTen.countries['AAA']!.lastFrontDay, 10);
    });

    test('день фронта и отступающая колонна переживают сохранение', () {
      final formed = formFront(
        _world(),
        countryId: 'AAA',
        targetRegionIds: const ['A1', 'A2', 'A3'],
      ).state;
      final decodedFront = SaveCodec.decode(SaveCodec.encode(formed));
      expect(decodedFront.countries['AAA']!.lastFrontDay, 0);

      var moved = orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      ).state;
      moved = advanceArmyMovements(moved);
      final retreat = cancelMovement(
        moved,
        countryId: 'AAA',
        movementId: moved.movements.single.id,
      ).state;
      final decodedRetreat = SaveCodec.decode(SaveCodec.encode(retreat));
      expect(decodedRetreat.movements.single.retreating, isTrue);
    });

    test('доля армии делит войска между двумя фронтами', () {
      final first = formFront(
        _splitWorld(),
        countryId: 'AAA',
        targetRegionIds: const ['A1', 'A2'],
        share: 0.5,
        keepOtherFronts: true,
      );
      expect(first.ok, isTrue);
      expect(first.state.fronts.single.share, 0.5);

      var next = _advanceToArrival(first.state);
      expect(next.regions['A1']!.troops, closeTo(25, 1));
      expect(next.regions['A2']!.troops, closeTo(25, 1));
      expect(next.regions['A5']!.troops, closeTo(50, 1));

      final second = formFront(
        _clearStaff(next),
        countryId: 'AAA',
        targetRegionIds: const ['A3', 'A4'],
        share: 0.5,
        keepOtherFronts: true,
      );
      expect(second.ok, isTrue);
      expect(second.state.fronts, hasLength(2));

      next = _advanceToArrival(second.state);
      expect(next.regions['A1']!.troops, closeTo(25, 1));
      expect(next.regions['A2']!.troops, closeTo(25, 1));
      expect(next.regions['A3']!.troops, closeTo(25, 1));
      expect(next.regions['A4']!.troops, closeTo(25, 1));
      expect(next.regions['A5']!.troops, 0);
    });

    test('при объявлении войны привязываются все фронты у границы', () {
      var state = formFront(
        _splitWorld(),
        countryId: 'AAA',
        targetRegionIds: const ['A1', 'A2'],
        share: 0.5,
        stance: FrontStance.defend,
        keepOtherFronts: true,
      ).state;
      state = formFront(
        _clearStaff(state),
        countryId: 'AAA',
        targetRegionIds: const ['A3', 'A4'],
        share: 0.5,
        stance: FrontStance.attack,
        keepOtherFronts: true,
      ).state;
      expect(state.fronts, hasLength(2));

      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final bound = bindDeclaredFrontToWar(
        state.copyWith(wars: [war]),
        countryId: 'AAA',
        warId: war.id,
      );

      expect(bound.fronts, hasLength(2));
      expect(bound.fronts.every((front) => front.warId == war.id), isTrue);
      expect(
        bound.fronts.map((front) => front.stance).toSet(),
        containsAll([FrontStance.defend, FrontStance.attack]),
      );
      expect(bound.fronts.where((front) => front.warId.isEmpty), isEmpty);
    });

    test('объявленный фронт привязывается к войне без перестановки войск', () {
      final formed = formFront(
        _splitWorld(),
        countryId: 'AAA',
        targetRegionIds: const ['A1', 'A2'],
        share: 0.5,
      ).state;
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final atWar = formed.copyWith(wars: [war]);

      final bound = bindDeclaredFrontToWar(
        atWar,
        countryId: 'AAA',
        warId: war.id,
      );
      expect(bound.fronts, hasLength(1));
      final front = bound.fronts.single;
      expect(front.warId, war.id);
      expect(front.share, 0.5);
      expect(frontAttackTargets(bound, front), isNotEmpty);
    });

    test('365 дней с маршами не дают NaN и отрицательных войск', () {
      var state = _world(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
      );
      for (var day = 0; day < 365; day += 1) {
        if (day % 5 == 0) {
          final ordered = orderArmyMove(
            state,
            countryId: 'AAA',
            sourceRegionId: 'A1',
            targetRegionId: 'A3',
            troops: 1,
            ignoreDailyLimit: true,
          );
          if (ordered.ok) state = ordered.state;
        }
        state = advanceDay(state).state;
        for (final country in state.countries.values) {
          expect(country.army.isFinite, isTrue);
          expect(country.army, greaterThanOrEqualTo(0));
        }
        for (final region in state.regions.values) {
          expect(region.troops.isFinite, isTrue);
          expect(region.troops, greaterThanOrEqualTo(0));
        }
        for (final movement in state.movements) {
          expect(movement.troops.isFinite, isTrue);
          expect(movement.troops, greaterThan(0));
        }
      }
    });
  });
}
