import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 1000,
  double population = 100,
  double treasury = 100,
}) {
  return CountryState(
    id: id,
    name: id,
    continent: 'Europe',
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    researchShare: 0.01,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.02,
    army: 100,
    sectorShares: const {
      'agriculture': 0.1,
      'energy': 0.08,
      'industry': 0.22,
      'services': 0.48,
      'technology': 0.12,
    },
    partySupport: const {
      'order': 25,
      'business': 25,
      'social': 25,
      'regional': 15,
      'green': 10,
    },
    armyComposition: const {
      'infantry': 0.55,
      'armor': 0.2,
      'artillery': 0.15,
      'air': 0.07,
      'navy': 0.03,
    },
  );
}

RegionState _region(
  String id, {
  required String country,
  String occupier = '',
  double destruction = 0,
  double refugees = 0,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    occupierId: occupier,
    troops: 10,
    population: 50,
    gdp: 500,
    unrest: 20,
    fortification: 0,
    destruction: destruction,
    refugees: refugees,
  );
}

WorldState _world({String? occupier}) {
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA'),
      'BBB': _country('BBB'),
    },
    regions: {
      'AAA-1': _region('AAA-1', country: 'AAA'),
      'BBB-1': _region('BBB-1', country: 'BBB', occupier: occupier ?? ''),
    },
    news: const [],
    config: EconomyConfig.defaults,
  );
}

void main() {
  test('экономика ведёт сектора, инфляцию и науку', () {
    var country = _country('AAA');
    for (var day = 0; day < 60; day += 1) {
      country = applyCountryDay(
        country,
        EconomyConfig.defaults,
        day: day,
      ).country;
    }
    final sectorTotal = country.sectorShares.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    expect(sectorTotal, closeTo(1.0, 0.05));
    expect(country.inflation.isFinite, isTrue);
    expect(country.unemployment.isFinite, isTrue);
    expect(country.inequality, inInclusiveRange(0, 1));
    expect(country.researchPoints, greaterThanOrEqualTo(0));
  });

  test('партии и коалиция обновляются и суммируются', () {
    final country = _country('AAA');
    final support = nextPartySupport(country, atWar: false);
    final total = support.values.fold<double>(0, (sum, value) => sum + value);
    expect(total, closeTo(100, 1));
    final coalition = coalitionForSupport(support);
    expect(coalition, isNotEmpty);
  });

  test('восстановление региона снижает разрушения и тратит казну', () {
    final state = _world().copyWith(
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          destruction: 60,
          refugees: 2,
        ),
      },
    );
    final outcome = reconstructRegion(state, 'AAA-1');
    expect(outcome.ok, isTrue);
    expect(outcome.state.regions['AAA-1']!.destruction, lessThan(60));
    expect(outcome.state.player.treasury, lessThan(state.player.treasury));
  });

  test('оккупация создаёт разрушения и беженцев', () {
    final state = _world(occupier: 'AAA');
    final next = advanceWarDay(state, 1);
    final region = next.regions['BBB-1']!;
    expect(region.destruction, greaterThan(0));
    expect(region.refugees, greaterThan(0));
  });

  test('репутация меняется и ограничена', () {
    final state = _world();
    final up = adjustReputation(state, 'AAA', 10);
    expect(up.player.reputation, 60);
    final down = adjustReputation(up, 'AAA', -100);
    expect(down.player.reputation, 0);
  });
}
