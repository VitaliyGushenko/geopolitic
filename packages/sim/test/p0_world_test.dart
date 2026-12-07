import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState p0Country(
  String id, {
  double gdp = 500,
  double army = 100,
  double treasury = 50,
  AiProfile profile = AiProfile.opportunist,
  GovernmentType government = GovernmentType.hybrid,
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
    government: government,
    infrastructure: 50,
    tech: 5,
    manpower: 1,
    army: army,
    aiProfile: profile,
  );
}

RegionState p0Region(
  String id, {
  required String country,
  required List<String> neighbors,
  double troops = 10,
  double gdp = 100,
  String occupier = '',
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    occupierId: occupier,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

WorldState p0World({
  required Map<String, CountryState> countries,
  required Map<String, RegionState> regions,
  required String player,
  List<War> wars = const [],
  int day = 0,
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
  );
}

void main() {
  test('ИИ перебрасывает резерв на фронт и не превышает общую армию', () {
    final state = p0World(
      player: 'AAA',
      countries: {
        'AAA': p0Country('AAA', army: 100).copyWith(capitalRegionId: 'AAA-2'),
        'BBB': p0Country('BBB', army: 20),
      },
      regions: {
        'AAA-1': p0Region(
          'AAA-1',
          country: 'AAA',
          neighbors: ['BBB-1'],
          troops: 10,
        ),
        'AAA-2': p0Region(
          'AAA-2',
          country: 'AAA',
          neighbors: ['AAA-1'],
          troops: 20,
        ),
        'BBB-1': p0Region('BBB-1', country: 'BBB', neighbors: ['AAA-1']),
      },
      wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
    );

    final next = deployArmyToWarFronts(state, 'AAA');
    expect(next.movements, isNotEmpty);
    expect(next.regions['AAA-1']!.troops, 10);
    expect(next.countries['AAA']!.armyMovementUsed, greaterThan(0));

    final arrived = advanceArmyMovements(next);
    final front = arrived.regions['AAA-1']!.troops;
    final deployed = arrived.regions.values
        .where((region) => region.controllerId == 'AAA')
        .fold<double>(0, (sum, region) => sum + region.troops);

    expect(front, greaterThan(10));
    expect(deployed, lessThanOrEqualTo(arrived.countries['AAA']!.army + 0.001));
    expect(arrived.movements, isEmpty);
  });

  test('ИИ не объявляет войну без корпуса на границе', () {
    var state = p0World(
      player: 'AAA',
      countries: {
        'AAA': p0Country('AAA', gdp: 1000, army: 50),
        'BBB': p0Country(
          'BBB',
          gdp: 500,
          army: 300,
          profile: AiProfile.aggressor,
        ),
      },
      regions: {
        'AAA-1': p0Region(
          'AAA-1',
          country: 'AAA',
          neighbors: ['BBB-1'],
          troops: 50,
          gdp: 1000,
        ),
        'BBB-1': p0Region(
          'BBB-1',
          country: 'BBB',
          neighbors: ['AAA-1', 'BBB-2'],
          troops: 0,
          gdp: 300,
        ),
        'BBB-2': p0Region(
          'BBB-2',
          country: 'BBB',
          neighbors: ['BBB-1'],
          troops: 300,
          gdp: 200,
        ),
      },
      day: 10,
    );
    state = state.copyWith(
      relations: {relationKey('AAA', 'BBB'): -100},
      aiDifficulty: AiDifficulty.hard,
    );

    for (var i = 0; i < 120; i += 1) {
      state = advanceAi(state.copyWith(day: state.day + 1));
    }

    expect(state.wars.any((war) => war.attackerId == 'BBB'), isFalse);
  });

  test('ИИ-мир учитывает цель войны, а не аннексирует всё подряд', () {
    final war = War.start(
      attackerId: 'BBB',
      defenderId: 'CCC',
      startDay: 0,
      goal: const WarGoal(type: WarGoalType.reparations, text: 'Репарации'),
    ).copyWith(fullOccupationSince: 0);
    final state = p0World(
      player: 'AAA',
      day: 40,
      countries: {
        'AAA': p0Country('AAA'),
        'BBB': p0Country('BBB', gdp: 500, army: 300, treasury: 20),
        'CCC': p0Country('CCC', gdp: 100, army: 10, treasury: 50),
      },
      regions: {
        'AAA-1': p0Region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
        'BBB-1': p0Region('BBB-1', country: 'BBB', neighbors: ['CCC-1']),
        'CCC-1': p0Region(
          'CCC-1',
          country: 'CCC',
          neighbors: ['BBB-1'],
          occupier: 'BBB',
          troops: 50,
        ),
      },
      wars: [war],
    );

    final next = advanceAi(state);
    final ccc = next.countries['CCC']!;
    final bbb = next.countries['BBB']!;

    expect(next.wars, isEmpty);
    expect(ccc.gdp, 100);
    expect(ccc.treasury, lessThan(50));
    expect(bbb.treasury, greaterThan(20));
    expect(next.news.any((item) => item.body.contains('репараций')), isTrue);
  });

  test('Планировщик боёв не голодает поздние войны', () {
    final countries = <String, CountryState>{
      'AAA': p0Country('AAA'),
      'BBB': p0Country('BBB'),
    };
    final regions = <String, RegionState>{
      'AAA-1': p0Region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
      'BBB-1': p0Region('BBB-1', country: 'BBB', neighbors: ['AAA-1']),
    };
    final wars = <War>[];
    for (var i = 0; i < 5; i += 1) {
      final attacker = 'A$i';
      final defender = 'B$i';
      countries[attacker] = p0Country(attacker, army: 100);
      countries[defender] = p0Country(defender, army: 10);
      regions['$attacker-1'] = p0Region(
        '$attacker-1',
        country: attacker,
        neighbors: ['$defender-1'],
        troops: 100,
      );
      regions['$defender-1'] = p0Region(
        '$defender-1',
        country: defender,
        neighbors: ['$attacker-1'],
        troops: 5,
      );
      wars.add(
        War.start(attackerId: attacker, defenderId: defender, startDay: 0),
      );
    }
    final state = p0World(
      player: 'AAA',
      countries: countries,
      regions: regions,
      wars: wars,
    );

    final next = advanceAi(state);
    final withBattles = next.wars.where((war) => war.battles.isNotEmpty).length;

    expect(withBattles, greaterThanOrEqualTo(3));
  });

  test(
    'индекс влияния учитывает абсолютную экономику, а не только доход на душу',
    () {
      final smallRich = p0Country('BBB', gdp: 100).copyWith(population: 1);
      final bigPoor = p0Country('AAA', gdp: 1000).copyWith(population: 1000);
      final state = p0World(
        player: 'AAA',
        countries: {'AAA': bigPoor, 'BBB': smallRich},
        regions: {
          'AAA-1': p0Region('AAA-1', country: 'AAA', neighbors: [], gdp: 1000),
          'BBB-1': p0Region('BBB-1', country: 'BBB', neighbors: [], gdp: 100),
        },
      );

      final ranking = buildWorldRanking(state);
      expect(ranking.scoreOf('AAA')!.rank, 1);
      expect(
        ranking.scoreOf('AAA')!.economy,
        greaterThan(ranking.scoreOf('BBB')!.economy),
      );
    },
  );

  test('журнал решений ИИ переживает сохранение', () {
    final state =
        p0World(
          player: 'AAA',
          countries: {'AAA': p0Country('AAA')},
          regions: {'AAA-1': p0Region('AAA-1', country: 'AAA', neighbors: [])},
        ).copyWith(
          aiDecisions: const [
            AiDecisionRecord(
              day: 3,
              countryId: 'AAA',
              action: 'war',
              targetId: 'BBB',
              summary: 'Тестовое решение',
              factors: [AiDecisionFactor('Перевес', 5)],
            ),
          ],
        );

    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.aiDecisions, hasLength(1));
    expect(decoded.aiDecisions.first.summary, 'Тестовое решение');
    expect(decoded.aiDecisions.first.factors.first.label, 'Перевес');
  });
}
