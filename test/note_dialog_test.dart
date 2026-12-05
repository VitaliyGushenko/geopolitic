import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/diplomacy/note_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(
  String id, {
  required double gdp,
  double army = 100,
  double manpower = 1,
}) {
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
    treasury: 50,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: manpower,
    army: army,
  );
}

sim.RegionState _region(
  String id, {
  required String country,
  required List<String> neighbors,
  double troops = 0,
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: 100,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState _warnedWorld() {
  final base = sim.WorldState(
    seed: 3,
    day: 10,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', gdp: 1000, army: 200),
      'BBB': _country('BBB', gdp: 500, army: 100),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        country: 'AAA',
        neighbors: ['AAA-2', 'BBB-1'],
        troops: 180,
      ),
      'AAA-2': _region(
        'AAA-2',
        country: 'AAA',
        neighbors: ['AAA-1'],
        troops: 20,
      ),
      'BBB-1': _region(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'BBB-2'],
        troops: 10,
      ),
      'BBB-2': _region(
        'BBB-2',
        country: 'BBB',
        neighbors: ['BBB-1'],
        troops: 90,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
  );
  return sim.maybeWarnPlayer(
    base,
    'BBB',
    sim.borderTension(base, 'AAA', 'BBB'),
  );
}

Future<void> _pump(WidgetTester tester, GameController controller) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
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
              onPressed: () => showPendingNoteDialog(context, controller),
              child: const Text('Открыть письмо'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('письмо с требованием отвести войска показывает факторы', (
    tester,
  ) async {
    final controller = GameController(_warnedWorld());
    await _pump(tester, controller);

    expect(controller.pendingNote, isNotNull);
    await tester.tap(find.text('Открыть письмо'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Предупреждение о войсках у границы'),
      findsOneWidget,
    );
    expect(find.textContaining('не хотим войны'), findsOneWidget);
    expect(find.text('Почему мы обеспокоены'), findsOneWidget);
    expect(find.text('Отвести войска'), findsOneWidget);
    expect(find.text('Оставить войска'), findsOneWidget);

    await tester.tap(find.text('Оставить войска'));
    await tester.pumpAndSettle();
    expect(controller.pendingNote, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('отвод войск по письму снимает напряжённость', (tester) async {
    final controller = GameController(_warnedWorld());
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть письмо'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отвести войска'));
    await tester.pumpAndSettle();

    expect(controller.pendingNote, isNull);
    expect(sim.relationBetween(controller.state, 'AAA', 'BBB'), 10);
    expect(sim.borderTension(controller.state, 'AAA', 'BBB').isThreat, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('игнорирование письма портит отношения', (tester) async {
    final controller = GameController(_warnedWorld());
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть письмо'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Оставить войска'));
    await tester.pumpAndSettle();

    expect(controller.pendingNote, isNull);
    expect(sim.relationBetween(controller.state, 'AAA', 'BBB'), -8);
    expect(tester.takeException(), isNull);
  });
}
