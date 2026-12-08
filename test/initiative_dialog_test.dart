import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/diplomacy/initiative_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState country(
  String id, {
  double gdp = 1000,
  double army = 100,
  sim.AiProfile profile = sim.AiProfile.opportunist,
  sim.AiPlan? plan,
}) => sim.CountryState(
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
  aiProfile: profile,
  aiPlan: plan,
);

sim.RegionState region(String id, String owner) => sim.RegionState(
  id: id,
  name: id,
  countryId: owner,
  ownerId: owner,
  troops: 10,
  population: 10,
  gdp: 100,
  unrest: 0,
  fortification: 0,
);

void main() {
  testWidgets('диалог инициативы принимает требование', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = sim.WorldState(
      seed: 42,
      day: 99,
      playerCountryId: 'AAA',
      countries: {
        'AAA': country('AAA', gdp: 9000),
        'BBB': country(
          'BBB',
          gdp: 900,
          army: 500,
          profile: sim.AiProfile.aggressor,
          plan: const sim.AiPlan(
            goal: sim.AiGoal.secureResources,
            targetId: 'AAA',
            reason: 'Ресурсы',
          ),
        ),
      },
      regions: {
        'AAA-1': region('AAA-1', 'AAA'),
        'BBB-1': region('BBB-1', 'BBB'),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      relations: {sim.relationKey('BBB', 'AAA'): -60},
    );
    final state = sim.advancePostures(base);
    final initiative = state.initiatives.first;
    final controller = GameController(state);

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
            builder: (context) => TextButton(
              onPressed: () => showInitiativeDialog(
                context,
                controller: controller,
                initiativeId: initiative.id,
              ),
              child: const Text('Открыть'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();

    expect(find.textContaining('BBB'), findsWidgets);
    expect(find.text('Принять'), findsOneWidget);
    expect(find.text('Отказать'), findsOneWidget);
    expect(find.text('Торговаться'), findsOneWidget);

    await tester.tap(find.text('Принять'));
    await tester.pumpAndSettle();

    expect(
      controller.state.initiatives.first.status,
      sim.InitiativeStatus.accepted,
    );
  });
}
