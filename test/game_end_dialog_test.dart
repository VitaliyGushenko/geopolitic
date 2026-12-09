import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/endgame/game_end_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.WorldState _finishedWorld() {
  final state = sim.WorldState(
    seed: 777,
    day: 365,
    playerCountryId: 'AAA',
    countries: {
      'AAA': sim.CountryState(
        id: 'AAA',
        name: 'Атлантия',
        population: 20,
        gdp: 200,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        debt: 40,
        treasury: 25,
        stability: 75,
        infrastructure: 55,
        tech: 6,
        manpower: 0.2,
        army: 20,
      ),
      'BBB': sim.CountryState(
        id: 'BBB',
        name: 'Бореалия',
        population: 30,
        gdp: 400,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        debt: 60,
        treasury: 30,
        stability: 70,
        infrastructure: 60,
        tech: 7,
        manpower: 0.3,
        army: 30,
      ),
    },
    regions: {
      'AAA-1': sim.RegionState(
        id: 'AAA-1',
        name: 'Север',
        countryId: 'AAA',
        ownerId: 'AAA',
        neighbors: const ['BBB-1'],
        troops: 20,
        population: 20,
        gdp: 200,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': sim.RegionState(
        id: 'BBB-1',
        name: 'Юг',
        countryId: 'BBB',
        ownerId: 'BBB',
        neighbors: const ['AAA-1'],
        troops: 30,
        population: 30,
        gdp: 400,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    horizonDays: 365,
  );
  return sim.endGame(state, sim.GameEndReason.timeLimit);
}

void main() {
  testWidgets('первый финал показывает итоги и следующий шаг', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(_finishedWorld());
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
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showGameEndDialog(context, controller),
                child: const Text('Финал'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Финал'));
    await tester.pumpAndSettle();

    expect(find.text('Новая партия'), findsOneWidget);
    expect(find.text('Продолжить в sandbox'), findsOneWidget);
    expect(find.textContaining('Цель:'), findsOneWidget);
    expect(find.textContaining('Дней у власти'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
