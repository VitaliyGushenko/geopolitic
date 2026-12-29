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
    army: 100,
  );
}

sim.RegionState region(
  String id, {
  required String countryId,
  required double gdp,
  List<String> neighbors = const [],
  double troops = 0,
  String occupierId = '',
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: countryId,
    ownerId: countryId,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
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
        troops: 100,
      ),
      'BBB-1': region(
        'BBB-1',
        countryId: 'BBB',
        gdp: 300,
        neighbors: ['AAA-1'],
        troops: 100,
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
  testWidgets('штаб войны заключает белый мир', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = warState();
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
        home: Scaffold(body: WarSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BBB'), findsWidgets);
    expect(find.text('Фронт'), findsOneWidget);
    expect(controller.state.regions['BBB-1']!.isOccupied, isTrue);

    await tester.tap(find.text('Мир').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('peace-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Белый мир'));
    await tester.pumpAndSettle();

    expect(controller.state.wars, isEmpty);
    expect(controller.state.regions['BBB-1']!.isOccupied, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('штаб войны: требование мира и мобилизация', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(warState());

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

    expect(find.text('Политический торг'), findsOneWidget);

    await tester.ensureVisible(find.text('Политический торг'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Политический торг'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Потребовать мира'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Потребовать мира'));
    await tester.pumpAndSettle();

    // Проигрывающий противник соглашается на мир, но с условием по регионам.
    final pending = controller.state.pendingPeace;
    expect(pending, isNotNull);
    expect(pending!.kind, sim.PeaceProposalKind.ceasefireCounter);
    expect(pending.cededToId, 'AAA');
    expect(pending.cededRegionIds, ['BBB-1']);
    expect(controller.state.influence, 8);

    final armyBefore = controller.state.player.army;
    await tester.ensureVisible(find.textContaining('Всеобщая мобилизация'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Всеобщая мобилизация'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Мобилизовать'));
    await tester.pumpAndSettle();

    expect(controller.state.player.army, greaterThan(armyBefore));
    expect(controller.state.player.mobilization, sim.MobilizationLevel.full);
    expect(controller.state.player.mobilizedDay, controller.state.day);

    await tester.ensureVisible(find.text('Отменить мобилизацию'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отменить мобилизацию'));
    await tester.pumpAndSettle();

    expect(controller.state.player.mobilization, sim.MobilizationLevel.none);
    expect(controller.state.player.army, closeTo(armyBefore, 0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('штаб войны открывается на 640×360 без переполнения', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(warState());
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

    expect(find.text('Обзор мира'), findsOneWidget);
    expect(find.textContaining('Военный счёт'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('штаб войны показывает фронт и меняет приказ', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = warState();
    final state = base.copyWith(
      regions: {
        ...base.regions,
        'BBB-1': base.regions['BBB-1']!.copyWith(occupierId: ''),
      },
      fronts: [
        sim.Front(
          id: 'front-test',
          countryId: 'AAA',
          warId: base.wars.first.id,
          name: 'Тестовый фронт',
          regionIds: const ['AAA-1'],
          createdDay: 0,
        ),
      ],
    );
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
        home: Scaffold(body: WarSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Фронты · 1'), findsOneWidget);
    expect(find.text('Тестовый фронт'), findsOneWidget);

    await tester.tap(find.text('Обороняться'));
    await tester.pumpAndSettle();
    expect(controller.state.fronts.first.stance, sim.FrontStance.defend);

    await tester.tap(find.textContaining('Атаковать'));
    await tester.pumpAndSettle();
    expect(find.text('Атака с фронта'), findsOneWidget);
    expect(find.textContaining('В атаку'), findsOneWidget);

    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
