import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 500,
  double army = 100,
  double treasury = 50,
  AiProfile profile = AiProfile.opportunist,
  bool sovereign = true,
}) {
  return CountryState(
    id: id,
    name: id,
    population: 30,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: 60,
    government: GovernmentType.hybrid,
    infrastructure: 50,
    tech: 5,
    manpower: 1,
    army: army,
    sovereign: sovereign,
    aiProfile: profile,
  );
}

RegionState _region(
  String id, {
  required String country,
  List<String> neighbors = const [],
  double troops = 10,
  double gdp = 100,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

WorldState _world({
  required Map<String, CountryState> countries,
  required Map<String, RegionState> regions,
  String player = 'AAA',
  int day = 0,
  List<War> wars = const [],
  int influence = 5,
  PendingNote? pendingNote,
}) {
  return WorldState(
    seed: 42,
    day: day,
    playerCountryId: player,
    countries: countries,
    regions: regions,
    news: const [],
    config: EconomyConfig.defaults,
    wars: wars,
    influence: influence,
    pendingNote: pendingNote,
  );
}

void main() {
  test('ИИ не управляет страной игрока', () {
    var state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB', profile: AiProfile.aggressor),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
        'BBB-1': _region('BBB-1', country: 'BBB', neighbors: ['AAA-1']),
      },
    );
    final taxBefore = state.countries['AAA']!.taxRate;
    for (var day = 1; day <= 30; day += 1) {
      state = advanceAi(state.copyWith(day: day));
    }
    expect(state.countries['AAA']!.taxRate, taxBefore);
    expect(state.wars.any((war) => war.attackerId == 'AAA'), isFalse);
  });

  test('оценка знаний ИИ ошибается без разведки и точна с ней', () {
    var state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA'),
        'BBB-1': _region('BBB-1', country: 'BBB'),
      },
    );
    final estimated = aiGdpEstimate(state, 'AAA', 'BBB', 1000);
    expect(estimated, isNot(equals(1000)));
    state = state.copyWith(
      intelReveals: [
        IntelReveal(
          actorId: 'AAA',
          targetId: 'BBB',
          startDay: 0,
          expiresDay: 30,
        ),
      ],
    );
    expect(aiGdpEstimate(state, 'AAA', 'BBB', 1000), 1000);
  });

  test('разведка ИИ стоит денег и соблюдает кулдаун', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA', treasury: 100),
        'BBB': _country('BBB', treasury: 100),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA'),
        'BBB-1': _region('BBB-1', country: 'BBB'),
      },
    );
    final once = runAiIntelOperation(
      state,
      'AAA',
      'BBB',
      IntelOperationType.reconnaissance,
    );
    expect(once.countries['AAA']!.treasury, lessThan(100));
    expect(once.intelMissions, hasLength(1));

    final twice = runAiIntelOperation(
      once,
      'AAA',
      'BBB',
      IntelOperationType.reconnaissance,
    );
    expect(twice.intelMissions, hasLength(1));
  });

  test('ИИ укрепляет границу при угрозе', () {
    final state = _world(
      day: 10,
      countries: {
        'AAA': _country('AAA', army: 200),
        'BBB': _country('BBB', army: 100, profile: AiProfile.defender),
      },
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          neighbors: ['BBB-1'],
          troops: 150,
          gdp: 1000,
        ),
        'AAA-2': _region(
          'AAA-2',
          country: 'AAA',
          neighbors: ['AAA-1'],
          troops: 0,
          gdp: 10,
        ),
        'BBB-1': _region(
          'BBB-1',
          country: 'BBB',
          neighbors: ['AAA-1'],
          troops: 5,
          gdp: 500,
        ),
      },
    );
    expect(borderTension(state, 'AAA', 'BBB').isThreat, isTrue);
    expect(threatsTo(state, 'BBB'), isNotEmpty);
    final next = aiFortify(state, 'BBB');
    expect(next.regions['BBB-1']!.fortification, greaterThan(0));
  });

  test('проигрывающий игрок не получает белый мир автоматически', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA', army: 10),
        'BBB': _country('BBB', army: 300),
      },
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          neighbors: ['BBB-1'],
          troops: 10,
        ).copyWith(occupierId: 'BBB'),
        'BBB-1': _region(
          'BBB-1',
          country: 'BBB',
          neighbors: ['AAA-1'],
          troops: 300,
        ),
      },
      wars: [War.start(attackerId: 'BBB', defenderId: 'AAA', startDay: 0)],
    );
    final war = state.wars.first;
    final score = warScoreFor(state, war, 'AAA');
    expect(score, lessThan(-15));
    expect(
      peaceAcceptanceChance(state, war, PeaceOffer.whitePeace),
      lessThan(100),
    );
  });

  test('санкции разрывают новый союз', () {
    var state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
        'BBB-1': _region('BBB-1', country: 'BBB', neighbors: ['AAA-1']),
      },
    );
    state = state.copyWith(
      relations: {relationKey('AAA', 'BBB'): 90},
      influence: 10,
    );
    final created = createAlliance(
      state,
      'AAA',
      'BBB',
      AllianceType.military,
      'Тестовый союз',
    );
    expect(created.ok, isTrue);
    expect(created.state.alliances, isNotEmpty);

    final sanctioned = imposeSanctions(created.state, 'BBB');
    expect(
      sanctioned.state.alliances.any(
        (alliance) => alliance.involves('AAA') && alliance.involves('BBB'),
      ),
      isFalse,
    );
  });

  test('несуверенную территорию можно занять', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA'),
        'GIB': _country('GIB', gdp: 20, army: 2, sovereign: false),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['GIB-1']),
        'GIB-1': _region('GIB-1', country: 'GIB', neighbors: ['AAA-1']),
      },
    );
    final result = declareWar(state, 'GIB');
    expect(result.ok, isTrue);
    expect(result.state.wars.single.defenderId, 'GIB');
  });

  test('игрок выбирает цель войны', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
        'BBB-1': _region(
          'BBB-1',
          country: 'BBB',
          neighbors: ['AAA-1'],
          gdp: 500,
        ),
      },
      influence: 10,
    );
    final result = declareWar(
      state,
      'BBB',
      goalType: WarGoalType.reparations,
    );
    expect(result.ok, isTrue);
    expect(result.state.wars.single.goal?.type, WarGoalType.reparations);
  });

  test('зависимую территорию защищает страна-опекун', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB', army: 200),
        'GIB': _country(
          'GIB',
          gdp: 20,
          army: 2,
          sovereign: false,
        ).copyWith(parentId: 'BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['GIB-1']),
        'BBB-1': _region('BBB-1', country: 'BBB'),
        'GIB-1': _region('GIB-1', country: 'GIB', neighbors: ['AAA-1']),
      },
      influence: 10,
    );
    final result = declareWar(state, 'GIB');
    expect(result.ok, isTrue);
    expect(result.state.wars.single.defenderAllies, contains('BBB'));
    expect(warDeclarationBlockBetween(result.state, 'BBB', 'GIB'), isNotNull);
  });

  test('игрок принимает предложение союза от ИИ', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA'),
        'BBB-1': _region('BBB-1', country: 'BBB'),
      },
      pendingNote: const PendingNote(
        id: 'alliance|BBB|0',
        kind: NoteKind.allianceOffer,
        fromCountryId: 'BBB',
        day: 0,
        treatyCode: 'military',
      ),
    ).copyWith(relations: {relationKey('AAA', 'BBB'): 80});
    final result = acceptAllianceOffer(state);
    expect(result.ok, isTrue);
    expect(result.state.pendingNote, isNull);
    expect(
      result.state.alliances.any(
        (alliance) => alliance.involves('AAA') && alliance.involves('BBB'),
      ),
      isTrue,
    );
  });
}
