import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/world_dashboard_tab.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState country(String id, {required double gdp}) {
  return sim.CountryState(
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
}

sim.WorldState dashboardState({bool withHistory = true}) {
  final a = country('AAA', gdp: 1200);
  final b = country('BBB', gdp: 800);
  return sim.WorldState(
    seed: 42,
    day: 40,
    playerCountryId: 'AAA',
    countries: {'AAA': a, 'BBB': b},
    regions: {
      'AAA-1': sim.RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: a.population,
        gdp: a.gdp,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': sim.RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        population: b.population,
        gdp: b.gdp,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    worldHistory: withHistory
        ? [
            for (var day = 1; day <= 40; day += 1)
              sim.WorldHistoryPoint(
                day: day,
                worldGdp: 1900 + day * 2.0,
                averageStability: 55 + day * 0.1,
                wars: day ~/ 20,
                alliances: 3,
                sanctions: day ~/ 10,
                crises: day ~/ 15,
                embargoes: day ~/ 25,
                playerGdp: 1200.0 + day,
                playerShare: (1200 + day) / (1900 + day * 2.0),
              ),
          ]
        : const [],
  );
}

void main() {
  testWidgets('дашборд показывает длинные графики и переключает диапазон', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(dashboardState());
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
        home: Scaffold(body: WorldDashboardTab(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Динамика мира'), findsOneWidget);
    expect(find.text('Мировой ВВП'), findsWidgets);
    expect(find.text('Средняя стабильность'), findsWidgets);
    expect(find.text('Войны и кризисы'), findsOneWidget);
    expect(find.text('Союзы, санкции и эмбарго'), findsOneWidget);
    expect(find.text('Доля игрока в мировом ВВП'), findsOneWidget);
    expect(find.text('1 год'), findsOneWidget);

    await tester.tap(find.text('5 лет'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('без истории дашборд показывает подсказку', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(dashboardState(withHistory: false));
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
        home: Scaffold(body: WorldDashboardTab(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('История мира начнёт накапливаться после первого дня.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
