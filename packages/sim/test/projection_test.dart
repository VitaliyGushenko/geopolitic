import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  String continent = 'Europe',
  double army = 100,
}) {
  return CountryState(
    id: id,
    name: id,
    continent: continent,
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: army,
  );
}

RegionState _region(
  String id, {
  required String country,
  List<String> neighbors = const [],
  double troops = 0,
  bool isCoastal = false,
  bool isPort = false,
  double mapX = 0.5,
  double mapY = 0.5,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: troops,
    population: 20,
    gdp: 100,
    unrest: 0,
    fortification: 0,
    isCoastal: isCoastal,
    isPort: isPort,
    mapX: mapX,
    mapY: mapY,
  );
}

WorldState _world({List<Alliance> alliances = const []}) {
  final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return WorldState(
    seed: 42,
    day: 30,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA'),
      'BBB': _country('BBB'),
      'CCC': _country('CCC'),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        country: 'AAA',
        troops: 0,
        isCoastal: true,
        isPort: true,
        mapX: 0.10,
        mapY: 0.40,
      ),
      'BBB-1': _region(
        'BBB-1',
        country: 'BBB',
        neighbors: ['CCC-1'],
        troops: 10,
        isCoastal: true,
        mapX: 0.12,
        mapY: 0.41,
      ),
      'CCC-1': _region(
        'CCC-1',
        country: 'CCC',
        neighbors: ['BBB-1'],
        troops: 10,
        isCoastal: true,
        mapX: 0.14,
        mapY: 0.42,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: [war],
    alliances: alliances,
  );
}

void main() {
  test('войну можно объявить без границы, если обе страны у моря', () {
    final state = _world().copyWith(wars: const []);
    expect(warDeclarationBlockBetween(state, 'AAA', 'BBB'), isNull);
  });

  test('landlocked-страна не может воевать через море', () {
    final state = _world();
    final locked = state.copyWith(
      countries: {...state.countries, 'CHE': _country('CHE')},
    );

    expect(
      warDeclarationBlockBetween(locked, 'CHE', 'BBB'),
      contains('выхода к морю'),
    );
  });

  test('морская высадка открывает цель без общей границы', () {
    final state = _world();
    final targets = strategicTargets(
      state,
      state.wars.first.id,
      mode: StrategicAttackMode.naval,
    );

    expect(targets, isNotEmpty);
    expect(targets.first.region.id, 'BBB-1');

    final estimate = strategicAttackEstimate(
      state,
      state.wars.first.id,
      'BBB-1',
      50,
      mode: StrategicAttackMode.naval,
    );
    expect(estimate.canAttack, isTrue);
    expect(estimate.maxTroops, greaterThan(0));
  });

  test('дальняя морская высадка идёт дольше ближней', () {
    final base = _world();
    final state = base.copyWith(
      regions: {
        ...base.regions,
        'BBB-2': _region(
          'BBB-2',
          country: 'BBB',
          troops: 5,
          isCoastal: true,
          mapX: 0.30,
          mapY: 0.40,
        ),
      },
    );
    final near = strategicAttackEstimate(
      state,
      state.wars.first.id,
      'BBB-1',
      50,
      mode: StrategicAttackMode.naval,
    );
    final far = strategicAttackEstimate(
      state,
      state.wars.first.id,
      'BBB-2',
      50,
      mode: StrategicAttackMode.naval,
    );

    expect(far.travelDays, greaterThan(near.travelDays));
  });

  test('морская высадка сначала идёт конвоем, потом даёт бой', () {
    final state = _world();
    final result = strategicAttack(
      state,
      state.wars.first.id,
      'BBB-1',
      50,
      mode: StrategicAttackMode.naval,
    );

    expect(result.ok, isTrue);
    expect(result.state.wars.first.totalBattles, 0);
    expect(
      result.state.movements.where((movement) => movement.attackOnArrival),
      hasLength(1),
    );
    expect(result.state.player.army, state.player.army);

    var next = result.state;
    for (var day = 0; day < 6 && next.movements.isNotEmpty; day += 1) {
      next = advanceArmyMovements(next);
    }
    next = resolveNavalLandings(next);

    expect(next.wars.first.totalBattles, 1);
    expect(next.wars.first.battles, hasLength(1));
    expect(next.wars.first.battles.first.attackerLoss, greaterThanOrEqualTo(0));
    expect(next.player.army, lessThanOrEqualTo(state.player.army));
  });

  test('отмена конвоя у берега возвращает его морем', () {
    final state = _world();
    final result = strategicAttack(
      state,
      state.wars.first.id,
      'BBB-1',
      50,
      mode: StrategicAttackMode.naval,
    );
    expect(result.ok, isTrue);

    var next = result.state;
    for (var day = 0; day < 6; day += 1) {
      next = advanceArmyMovements(next);
      if (next.movements.isNotEmpty && next.movements.single.isComplete) {
        break;
      }
    }
    expect(next.movements.single.isComplete, isTrue);

    final cancelled = cancelMovement(
      next,
      countryId: 'AAA',
      movementId: next.movements.single.id,
    );
    expect(cancelled.ok, isTrue);
    final retreat = cancelled.state.movements.single;
    expect(retreat.retreating, isTrue);
    expect(retreat.mode, ArmyMoveMode.naval);
    expect(retreat.destinationRegionId, 'AAA-1');

    var home = cancelled.state;
    for (var day = 0; day < 6 && home.movements.isNotEmpty; day += 1) {
      home = advanceArmyMovements(home);
    }
    expect(home.movements, isEmpty);
    expect(armyInTransit(home, 'AAA'), 0);
  });

  test('конвой возвращается, если цель перестала быть вражеской', () {
    final base = _world();
    final withGarrison = base.copyWith(
      regions: {
        ...base.regions,
        'AAA-1': base.regions['AAA-1']!.copyWith(troops: 50),
      },
    );
    final landing = orderNavalLanding(
      withGarrison,
      countryId: 'AAA',
      warId: withGarrison.wars.first.id,
      targetRegionId: 'BBB-1',
      troops: 20,
      sourceRegionId: 'AAA-1',
    );
    expect(landing.ok, isTrue);

    var next = landing.state;
    for (var day = 0; day < 6; day += 1) {
      next = advanceArmyMovements(next);
      if (next.movements.isNotEmpty && next.movements.single.isComplete) {
        break;
      }
    }
    expect(next.movements.single.isComplete, isTrue);

    next = next.copyWith(
      regions: {
        ...next.regions,
        'BBB-1': next.regions['BBB-1']!.copyWith(occupierId: 'CCC'),
      },
    );
    final resolved = resolveNavalLandings(next);

    expect(resolved.movements, hasLength(1));
    final retreat = resolved.movements.single;
    expect(retreat.retreating, isTrue);
    expect(retreat.mode, ArmyMoveMode.naval);
    expect(retreat.destinationRegionId, 'AAA-1');

    var home = resolved;
    for (var day = 0; day < 6 && home.movements.isNotEmpty; day += 1) {
      home = advanceArmyMovements(home);
    }
    expect(home.movements, isEmpty);
    expect(home.regions['AAA-1']!.troops, 50);
  });

  test('экспедиция через союзника не требует общей границы', () {
    final state = _world(
      alliances: [
        const Alliance(
          id: 'AL-1',
          name: 'Тестовый союз',
          type: AllianceType.military,
          members: ['AAA', 'CCC'],
          founderId: 'AAA',
          createdDay: 0,
        ),
      ],
    );
    final targets = strategicTargets(
      state,
      state.wars.first.id,
      mode: StrategicAttackMode.expedition,
    );

    expect(targets, isNotEmpty);
    expect(targets.first.mode, StrategicAttackMode.expedition);
    expect(targets.first.region.id, 'BBB-1');
    expect(targets.first.hostCountryId, 'CCC');
  });
}
