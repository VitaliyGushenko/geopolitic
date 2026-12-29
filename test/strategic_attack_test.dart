import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/features/war/strategic_attack_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id) {
  return sim.CountryState(
    id: id,
    name: id,
    continent: 'Europe',
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
}

sim.WorldState _world() {
  return sim.WorldState(
    seed: 42,
    day: 30,
    playerCountryId: 'AAA',
    countries: {'AAA': _country('AAA'), 'BBB': _country('BBB')},
    regions: {
      'AAA-1': const sim.RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        troops: 50,
        population: 20,
        gdp: 100,
        unrest: 0,
        fortification: 0,
        isCoastal: true,
        isPort: true,
        mapX: 0.10,
        mapY: 0.40,
      ),
      'BBB-1': const sim.RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        troops: 10,
        population: 20,
        gdp: 100,
        unrest: 0,
        fortification: 0,
        isCoastal: true,
        mapX: 0.12,
        mapY: 0.41,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
  );
}

void main() {
  testWidgets('в войне доступна морская высадка', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(_world());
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
          body: WarSheet(controller: controller, mapEnabled: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Дальний театр'), findsOneWidget);
    await tester.tap(find.text('Дальний театр'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('far-actions')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Высадка'), findsOneWidget);
    await tester.tap(find.textContaining('Высадка'));
    await tester.pumpAndSettle();

    expect(find.text('Морская высадка'), findsOneWidget);
    expect(find.text('Отправить конвой'), findsOneWidget);
    expect(find.textContaining('BBB-1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('высадка открывается из шторки мировой политики', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(_world());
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
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) =>
                      WarSheet(controller: controller, mapEnabled: true),
                ),
                child: const Text('open sheet'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Дальний театр'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Дальний театр'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Высадка'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Высадка'));
    await tester.pumpAndSettle();

    expect(find.text('Морская высадка'), findsOneWidget);
    expect(find.text('Отправить конвой'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('высадка не падает при резерве меньше 1 тыс.', (tester) async {
    final base = _world();
    final small = base.copyWith(
      countries: {
        ...base.countries,
        'AAA': base.countries['AAA']!.copyWith(army: 0.5),
      },
      regions: {
        ...base.regions,
        'AAA-1': base.regions['AAA-1']!.copyWith(troops: 0),
      },
    );
    final controller = GameController(small);
    final war = controller.state.wars.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showDialog<sim.StrategicAttackOutcome>(
                  context: context,
                  builder: (_) => StrategicAttackDialog(
                    controller: controller,
                    war: war,
                    mode: sim.StrategicAttackMode.naval,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Морская высадка'), findsOneWidget);
    expect(find.text('Ошибка высадки'), findsNothing);
    expect(find.text('Отправить конвой'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('диалог высадки помещается на телефоне', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(_world());
    final war = controller.state.wars.first;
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
                onPressed: () => showDialog<sim.StrategicAttackOutcome>(
                  context: context,
                  builder: (_) => StrategicAttackDialog(
                    controller: controller,
                    war: war,
                    mode: sim.StrategicAttackMode.naval,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Морская высадка'), findsOneWidget);
    expect(find.text('Отправить конвой'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
