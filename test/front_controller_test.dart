import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

sim.CountryState _country(
  String id, {
  required double army,
  required String capital,
}) {
  return sim.CountryState(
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

sim.RegionState _region(
  String id, {
  required String owner,
  required List<String> neighbors,
  double troops = 0,
}) {
  return sim.RegionState(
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
}

void main() {
  test('формирование фронта у границы привязывает его к войне', () {
    final war = sim.War.start(
      attackerId: 'AAA',
      defenderId: 'BBB',
      startDay: 0,
    );
    final state = sim.WorldState(
      seed: 42,
      day: 5,
      playerCountryId: 'AAA',
      countries: {
        'AAA': _country('AAA', army: 100, capital: 'A3'),
        'BBB': _country('BBB', army: 50, capital: 'B1'),
      },
      regions: {
        'A1': _region('A1', owner: 'AAA', neighbors: ['A2', 'B1']),
        'A2': _region('A2', owner: 'AAA', neighbors: ['A1', 'A3']),
        'A3': _region('A3', owner: 'AAA', neighbors: ['A2'], troops: 100),
        'B1': _region('B1', owner: 'BBB', neighbors: ['A1'], troops: 10),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      wars: [war],
    );

    final controller = GameController(state);
    final outcome = controller.formFront(const ['A1', 'A2'], share: 0.5);

    expect(outcome.ok, isTrue);
    final front = controller.playerFronts.single;
    expect(front.warId, war.id);
    expect(front.share, 0.5);
    expect(
      controller.frontAttackTargets(front).map((r) => r.id),
      contains('B1'),
    );
  });
}
