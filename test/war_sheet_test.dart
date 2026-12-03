import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState country(
  String id, {
  required double gdp,
  double military = 0.02,
}) {
  return sim.CountryState(
    id: id,
    name: id,
    population: 50,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: military,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
  );
}

sim.RegionState region(
  String id, {
  required String countryId,
  required double gdp,
  List<String> neighbors = const [],
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: countryId,
    ownerId: countryId,
    neighbors: neighbors,
    population: 20,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState warState() {
  final war = sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return sim.WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': country('AAA', gdp: 5000, military: 0.10),
      'BBB': country('BBB', gdp: 300, military: 0.01),
    },
    regions: {
      'AAA-1': region(
        'AAA-1',
        countryId: 'AAA',
        gdp: 5000,
        neighbors: ['BBB-1'],
      ),
      'BBB-1': region(
        'BBB-1',
        countryId: 'BBB',
        gdp: 300,
        neighbors: ['AAA-1'],
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
}

void main() {
  testWidgets('штаб войны атакует регион и заключает белый мир', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = warState();
    final controller = GameController(state);
    final warId = state.wars.first.id;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF6C8CFF),
            brightness: Brightness.dark,
          ),
        ),
        home: Scaffold(body: WarSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BBB'), findsWidgets);
    expect(find.text('Фронт'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('attack-$warId-BBB-1')));
    await tester.pumpAndSettle();

    expect(controller.state.regions['BBB-1']!.occupierId, 'AAA');
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Белый мир'));
    await tester.pumpAndSettle();

    expect(controller.state.wars, isEmpty);
    expect(controller.state.regions['BBB-1']!.isOccupied, isFalse);
    expect(tester.takeException(), isNull);
  });
}
