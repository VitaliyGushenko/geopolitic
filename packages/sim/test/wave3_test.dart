import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(String id, {double gdp = 1000}) => CountryState(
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
  treasury: 100,
  stability: 60,
  infrastructure: 50,
  tech: 5,
  manpower: 0.5,
  army: 100,
);

RegionState _region(
  String id, {
  required String owner,
  ResourceKind? resource,
  String occupier = '',
}) => RegionState(
  id: id,
  name: id,
  countryId: owner,
  ownerId: owner,
  occupierId: occupier,
  troops: 10,
  population: 10,
  gdp: 100,
  unrest: 0,
  fortification: 0,
  resource: resource,
  mapX: 0.5,
  mapY: 0.5,
);

void main() {
  test('Laffer: после 38% отдача налогов падает', () {
    expect(taxCollectionEfficiency(0.28), 1.0);
    expect(taxCollectionEfficiency(0.38), 1.0);
    expect(taxCollectionEfficiency(0.45), lessThan(1.0));
    expect(taxCollectionEfficiency(0.45), greaterThanOrEqualTo(0.55));
  });

  test('производственная доля ресурса учитывает оккупацию регионов', () {
    final state = WorldState(
      seed: 1,
      day: 0,
      playerCountryId: 'AAA',
      countries: {
        'AAA': _country('AAA'),
        'BBB': _country('BBB'),
      },
      regions: {
        'AAA-1': _region('AAA-1', owner: 'AAA', resource: ResourceKind.energy),
        'AAA-2': _region('AAA-2', owner: 'AAA', resource: ResourceKind.energy),
        'BBB-1': _region('BBB-1', owner: 'BBB', resource: ResourceKind.food),
      },
      news: const [],
      config: EconomyConfig.defaults,
    );
    expect(resourceProductionShare(state, 'AAA', ResourceKind.energy), 1.0);
    final occupied = state.copyWith(
      regions: {
        ...state.regions,
        'AAA-2': state.regions['AAA-2']!.copyWith(occupierId: 'BBB'),
      },
    );
    expect(
      resourceProductionShare(occupied, 'AAA', ResourceKind.energy),
      closeTo(0.5, 0.001),
    );
    expect(resourceExports('BBB', state: occupied), contains(ResourceKind.energy));
  });

  test('региональные и страновые события отфильтрованы по стране', () {
    expect(
      gameEvents.where((event) => event.countryIds.contains('JPN')),
      isNotEmpty,
    );
    final state = WorldState(
      seed: 1,
      day: 40,
      playerCountryId: 'AAA',
      countries: {
        'AAA': _country('AAA'),
        'JPN': _country('JPN'),
      },
      regions: {
        'AAA-1': _region('AAA-1', owner: 'AAA'),
        'JPN-1': _region('JPN-1', owner: 'JPN'),
      },
      news: const [],
      config: EconomyConfig.defaults,
    );
    final forOther = eligibleEvents(state, 'AAA').map((e) => e.id);
    final forJapan = eligibleEvents(state, 'JPN').map((e) => e.id);
    expect(forOther, isNot(contains('japan_aging')));
    expect(forJapan, contains('japan_aging'));
  });
}
