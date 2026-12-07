import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/services/game/game_controller.dart';

sim.CountryState country(String id) {
  return sim.CountryState(
    id: id,
    name: id,
    population: 10,
    gdp: 100,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 40,
    treasury: 2,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.05,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('дипломатия тратит влияние и не уходит в минус', () {
    final state = sim.WorldState(
      seed: 1,
      day: 0,
      playerCountryId: 'AAA',
      countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
      regions: const {},
      news: const [],
      config: sim.EconomyConfig.defaults,
      influence: 1,
    );
    final controller = GameController(state);

    final first = controller.improveRelations('BBB');
    expect(first.ok, isTrue);
    expect(controller.influence, 0);
    expect(controller.relationWith('BBB'), 8);

    final second = controller.improveRelations('BBB');
    expect(second.ok, isFalse);
    expect(controller.relationWith('BBB'), 8);
    expect(controller.influence, 0);
  });

  test('пресеты бюджета меняют военный и социальный курс', () {
    final state = sim.WorldState(
      seed: 1,
      day: 0,
      playerCountryId: 'AAA',
      countries: {'AAA': country('AAA')},
      regions: const {},
      news: const [],
      config: sim.EconomyConfig.defaults,
    );
    final controller = GameController(state);

    controller.applyBudgetPreset(BudgetPreset.war);
    expect(controller.country.militaryShare, greaterThan(0.03));
    expect(controller.country.socialShare, lessThan(0.12));

    controller.applyBudgetPreset(BudgetPreset.social);
    expect(controller.country.socialShare, greaterThan(0.15));
    expect(controller.country.militaryShare, lessThan(0.03));
  });

  test('асинхронный ход обновляет день и снимает флаг расчёта', () async {
    final state = sim.WorldState(
      seed: 1,
      day: 0,
      playerCountryId: 'AAA',
      countries: {'AAA': country('AAA'), 'BBB': country('BBB')},
      regions: const {},
      news: const [],
      config: sim.EconomyConfig.defaults,
    );
    final controller = GameController(state);

    await controller.advanceDayAsync();

    expect(controller.state.day, 1);
    expect(controller.isAdvancing, isFalse);
  });

  test('большой мир считается через isolate и возвращает сводку', () async {
    final map = WorldMapData.fromJson(
      jsonDecode(File('assets/map/world.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final state = WorldFactory.create(map, 'DEU', seed: 20271231);
    final controller = GameController(state);

    await controller.advanceDayAsync();

    expect(controller.state.day, 1);
    expect(controller.lastSummary, isNotNull);
    expect(controller.isAdvancing, isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
