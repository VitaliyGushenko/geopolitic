import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/features/game/world_conflicts_tab.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id, {required String name}) {
  return sim.CountryState(
    id: id,
    name: name,
    population: 50,
    gdp: id == 'AAA' ? 5000 : 300,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 1000,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
}

sim.RegionState _region(
  String id, {
  required String countryId,
  required String name,
  List<String> neighbors = const [],
  double troops = 0,
  String occupierId = '',
}) {
  return sim.RegionState(
    id: id,
    name: name,
    countryId: countryId,
    ownerId: countryId,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
    population: 20,
    gdp: 500,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState _world() {
  final war = sim.War(
    id: 'AAA|BBB|2',
    attackerId: 'AAA',
    defenderId: 'BBB',
    startDay: 2,
    attackerVictories: 1,
    defenderVictories: 1,
    attackerLosses: 12.5,
    defenderLosses: 30,
    attackerCaptures: 1,
    defenderCaptures: 0,
    battles: const [
      sim.WarBattle(
        day: 7,
        regionId: 'BBB-1',
        regionName: 'Штат Б',
        attackerId: 'AAA',
        defenderId: 'BBB',
        success: true,
        attackerLoss: 2.5,
        defenderLoss: 10,
        attackerWasWarAttacker: true,
      ),
    ],
  );

  return sim.WorldState(
    seed: 42,
    day: 12,
    playerCountryId: 'CCC',
    countries: {
      'AAA': _country('AAA', name: 'Атлантия'),
      'BBB': _country('BBB', name: 'Бореалия'),
      'CCC': _country('CCC', name: 'Центрия'),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        countryId: 'AAA',
        name: 'Запад Атлантии',
        neighbors: ['BBB-1'],
        troops: 50,
      ),
      'BBB-1': _region(
        'BBB-1',
        countryId: 'BBB',
        name: 'Штат Б',
        neighbors: ['AAA-1'],
        troops: 10,
        occupierId: 'AAA',
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
}

void main() {
  testWidgets('вкладка конфликтов показывает детали войны', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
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

    await tester.tap(find.text('Мировые конфликты'));
    await tester.pumpAndSettle();

    expect(find.text('Атлантия'), findsWidgets);
    expect(find.text('Бореалия'), findsWidgets);
    expect(find.textContaining('Нападавший'), findsOneWidget);

    await tester.tap(find.text('Подробнее'));
    await tester.pumpAndSettle();

    expect(find.text('Детали конфликта'), findsOneWidget);
    expect(find.text('Нападавшая сторона'), findsOneWidget);
    expect(find.text('Обороняющаяся сторона'), findsOneWidget);
    expect(find.text('Захваченные территории'), findsOneWidget);
    expect(find.text('Последние бои'), findsOneWidget);
    expect(find.textContaining('заняла Штат Б'), findsOneWidget);
    expect(find.text('Международная реакция'), findsOneWidget);
    expect(find.text('Осудить нападение · 1 влияние'), findsOneWidget);
    expect(find.textContaining('Потребовать мира'), findsOneWidget);
    expect(find.text('Вступить в войну'), findsOneWidget);
    expect(find.text('Показать на карте'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Вступить в войну'));
    await tester.pumpAndSettle();
    expect(find.text('За Атлантия'), findsOneWidget);
    expect(find.text('За Бореалия'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Детали конфликта'), findsNothing);
  });

  testWidgets('кнопка «Показать на карте» возвращает войну на карту', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(_world());
    sim.War? shown;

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
          body: WorldConflictsTab(
            controller: controller,
            mapEnabled: true,
            onShowOnMap: (war) => shown = war,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Подробнее'));
    await tester.pumpAndSettle();
    expect(find.text('Нападавшая сторона'), findsOneWidget);
    expect(find.text('Захваченные территории'), findsOneWidget);
    await tester.ensureVisible(find.text('Последние бои'));
    await tester.pumpAndSettle();
    expect(find.text('Последние бои'), findsOneWidget);

    await tester.tap(find.text('Показать на карте'));
    await tester.pumpAndSettle();

    expect(shown?.id, 'AAA|BBB|2');
    expect(find.text('Детали конфликта'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('игрок осуждает нападение и требует мира в чужой войне', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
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

    await tester.tap(find.text('Мировые конфликты'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Подробнее'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Осудить нападение · 1 влияние'));
    await tester.pumpAndSettle();

    final war = controller.state.wars.first;
    expect(war.condemnedBy, contains('CCC'));
    expect(sim.relationBetween(controller.state, 'CCC', 'AAA'), -15);
    expect(sim.relationBetween(controller.state, 'CCC', 'BBB'), 8);
    expect(find.text('Осудить нападение · 1 влияние'), findsNothing);
    expect(find.textContaining('Нападение осудили'), findsOneWidget);

    await tester.tap(find.textContaining('Потребовать мира'));
    await tester.pumpAndSettle();

    // Побеждающая сторона отказывается прекращать войну и объясняет почему.
    expect(controller.state.wars, hasLength(1));
    expect(controller.state.influence, 7);
    expect(find.text('Решение: требование отклонено.'), findsOneWidget);
    expect(find.text('Почему принято такое решение'), findsOneWidget);
    expect(find.textContaining('вынуждены отказать'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
