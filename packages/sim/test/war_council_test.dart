import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double army = 100,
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
  );
}

RegionState region(
  String id,
  String owner, {
  List<String> neighbors = const [],
  double troops = 10,
}) => RegionState(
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
);

WorldState world({
  List<War> wars = const [],
  Map<String, CountryState>? countries,
  Map<String, int> relations = const {},
}) => WorldState(
  seed: 42,
  day: 50,
  playerCountryId: 'AAA',
  countries: countries ??
      {
        'AAA': country('AAA', gdp: 3000, army: 100),
        'BBB': country('BBB', gdp: 600, army: 80),
        'CCC': country('CCC', gdp: 500, army: 80),
        'DDD': country('DDD', gdp: 500, army: 80),
      },
  regions: {
    'AAA-1': region('AAA-1', 'AAA', neighbors: ['BBB-1']),
    'BBB-1': region('BBB-1', 'BBB', neighbors: ['AAA-1', 'CCC-1']),
    'CCC-1': region('CCC-1', 'CCC', neighbors: ['BBB-1']),
    'DDD-1': region('DDD-1', 'DDD'),
  },
  news: const [],
  config: EconomyConfig.defaults,
  relations: relations,
  wars: wars,
);

void main() {
  test('совет создаётся для войны с союзником', () {
    final war = War.start(
      attackerId: 'BBB',
      defenderId: 'AAA',
      startDay: 0,
    ).copyWith(defenderAllies: ['CCC']);
    final state = ensureWarCouncils(world(wars: [war]));

    expect(state.warCouncils, hasLength(1));
    final council = state.warCouncils.first;
    expect(council.warId, war.id);
    expect(council.members, containsAll(['AAA', 'CCC']));
  });

  test('совет предлагает и утверждает цель войны', () {
    final war = War.start(
      attackerId: 'AAA',
      defenderId: 'BBB',
      startDay: 0,
    ).copyWith(attackerAllies: ['CCC']);
    var state = ensureWarCouncils(
      world(
        wars: [war],
        relations: {relationKey('AAA', 'CCC'): 30},
      ),
    );
    final council = state.warCouncils.first;

    state = proposeWarGoal(
      state,
      council.id,
      WarGoalType.reparations,
    );

    final updated = state.warCouncils.first;
    expect(updated.goalApproved, isTrue);
    expect(warById(state, war.id)!.goal?.type, WarGoalType.reparations);
  });

  test('вклад считается по боям', () {
    final war = War.start(
      attackerId: 'AAA',
      defenderId: 'BBB',
      startDay: 0,
    ).copyWith(
      battles: [
        WarBattle(
          day: 1,
          regionId: 'BBB-1',
          regionName: 'BBB-1',
          attackerId: 'AAA',
          defenderId: 'BBB',
          success: true,
          attackerLoss: 10,
          defenderLoss: 20,
          attackerWasWarAttacker: true,
        ),
      ],
    );
    final state = world(wars: [war]);
    final shares = warContributionShares(state, war);

    expect(warContribution(state, war, 'AAA'), greaterThan(0));
    expect(shares['AAA']!, greaterThan(shares['BBB']!));
  });

  test('сепаратный мир бьёт по отношениям с союзником', () {
    final war = War.start(
      attackerId: 'AAA',
      defenderId: 'BBB',
      startDay: 0,
    ).copyWith(attackerAllies: ['CCC']);
    final state = ensureWarCouncils(
      world(
        wars: [war],
        relations: {relationKey('AAA', 'CCC'): 20},
      ),
    );
    final before = relationBetween(state, 'AAA', 'CCC');

    final next = separatePeacePenalty(state, war, 'AAA');

    expect(relationBetween(next, 'AAA', 'CCC'), lessThan(before));
  });

  test('коалиция может объявить войну игроку', () {
    var state = world(
      countries: {
        'AAA': country('AAA', gdp: 3000, army: 100),
        'BBB': country('BBB', gdp: 600, army: 400),
        'CCC': country('CCC', gdp: 500, army: 400),
        'DDD': country('DDD', gdp: 500, army: 400),
      },
      relations: {
        relationKey('BBB', 'AAA'): -60,
        relationKey('CCC', 'AAA'): -60,
        relationKey('DDD', 'AAA'): -60,
      },
    ).copyWith(
      coalitions: [
        const Coalition(
          id: 'coalition|AAA',
          name: 'Коалиция против AAA',
          leaderId: 'BBB',
          members: ['BBB', 'CCC', 'DDD'],
          targetId: 'AAA',
          createdDay: 10,
        ),
      ],
    );
    for (var day = 50; day < 400; day += 1) {
      state = maybeCoalitionWar(state.copyWith(day: day));
      if (state.wars.isNotEmpty) break;
    }

    expect(state.wars, isNotEmpty);
    final war = state.wars.first;
    expect(war.attackerId, 'BBB');
    expect(war.defenderId, 'AAA');
    expect(war.attackerAllies, containsAll(['CCC', 'DDD']));
  });

  test('военный совет переживает сохранение', () {
    final war = War.start(
      attackerId: 'AAA',
      defenderId: 'BBB',
      startDay: 0,
    );
    final state = ensureWarCouncils(world(wars: [war]));
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.warCouncils, hasLength(1));
    expect(decoded.warCouncils.first.warId, war.id);
  });
}
