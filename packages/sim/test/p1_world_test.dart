import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState p1Country(
  String id, {
  double gdp = 500,
  double army = 100,
  double treasury = 50,
  double stability = 60,
  double legitimacy = 60,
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
    stability: stability,
    legitimacy: legitimacy,
    government: government,
    infrastructure: 50,
    tech: 6,
    manpower: 1,
    army: army,
    leader: leaderFor(id, government),
    factions: {
      'army': 50,
      'business': 50,
      'society': 50,
      'regions': 50,
    },
  );
}

RegionState p1Region(
  String id, {
  required String country,
  List<String> neighbors = const [],
  double troops = 10,
  double gdp = 100,
  ResourceKind? resource,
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
    resource: resource,
  );
}

WorldState p1World({
  required Map<String, CountryState> countries,
  required Map<String, RegionState> regions,
  String player = 'AAA',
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
  test('лидер, память и фракции переживают сохранение', () {
    final state = p1World(
      countries: {
        'AAA': p1Country('AAA').copyWith(
          memory: const CountryMemory(
            trust: {'BBB': -30},
            grudges: {'BBB': 44},
            warWins: 2,
          ),
        ),
      },
      regions: {'AAA-1': p1Region('AAA-1', country: 'AAA')},
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.countries['AAA']!.leader.name, isNotEmpty);
    expect(decoded.countries['AAA']!.memory.grudgeOf('BBB'), 44);
    expect(decoded.countries['AAA']!.factions['army'], 50);
  });

  test('ресурс переходит вместе с регионом', () {
    final state = p1World(
      countries: {
        'AAA': p1Country('AAA'),
        'BBB': p1Country('BBB'),
      },
      regions: {
        'AAA-1': p1Region('AAA-1', country: 'AAA'),
        'BBB-1': p1Region(
          'BBB-1',
          country: 'BBB',
          resource: ResourceKind.energy,
        ),
      },
    );

    expect(
      resourceExports('BBB', state: state),
      contains(ResourceKind.energy),
    );
    final next = transferRegion(state, 'BBB-1', 'AAA', withdrawGarrison: true);
    expect(
      resourceExports('AAA', state: next),
      contains(ResourceKind.energy),
    );
    expect(
      resourceExports('BBB', state: next),
      isNot(contains(ResourceKind.energy)),
    );
  });

  test('ИИ может инвестировать в развитие региона', () {
    final state = p1World(
      countries: {'AAA': p1Country('AAA')},
      regions: {'AAA-1': p1Region('AAA-1', country: 'AAA')},
    );
    final before = state.regions['AAA-1']!.development;
    final outcome = investInRegionFor(state, 'AAA', 'AAA-1', amount: 5);

    expect(outcome.ok, isTrue);
    expect(outcome.state.regions['AAA-1']!.development, before + 5);
    expect(outcome.state.countries['AAA']!.treasury, lessThan(50));
  });

  test('снабжение и мораль падают по ходу войны', () {
    final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
    final state = p1World(
      day: 120,
      countries: {
        'AAA': p1Country('AAA', army: 200, stability: 30),
        'BBB': p1Country('BBB', army: 200, stability: 30),
      },
      regions: {
        'AAA-1': p1Region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
        'BBB-1': p1Region('BBB-1', country: 'BBB', neighbors: ['AAA-1']),
      },
      wars: [war],
    );

    final supply = warSupplyFor(state, war, 'AAA');
    final morale = warMoraleFor(state, war, 'AAA');
    expect(supply, lessThan(88));
    expect(morale, lessThan(80));
  });

  test('игрок может ответить на собственный кризис', () {
    final state = beginPoliticalCrisis(
      p1World(
        countries: {
          'AAA': p1Country(
            'AAA',
            stability: 25,
            legitimacy: 25,
          ),
        },
        regions: {'AAA-1': p1Region('AAA-1', country: 'AAA')},
      ),
      'AAA',
    );
    expect(state.crises, hasLength(1));

    final next = resolvePlayerCrisis(
      state,
      PoliticalCrisisResponse.reforms,
    );
    expect(next.crises, isEmpty);
    expect(next.countries['AAA']!.legitimacy, greaterThan(25));
  });

  test('недельная сводка появляется в новостях', () {
    final state = p1World(
      day: 6,
      countries: {'AAA': p1Country('AAA')},
      regions: {'AAA-1': p1Region('AAA-1', country: 'AAA')},
    );
    final next = advanceDay(state).state;
    expect(
      next.news.any((item) => item.title == 'Неделя в мире'),
      isTrue,
    );
  });
}
