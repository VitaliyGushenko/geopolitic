import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_room_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState country(String id, {double gdp = 1000}) {
  return sim.CountryState(
    id: id,
    name: id,
    continent: 'Europe',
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

sim.RegionState region(
  String id, {
  required String owner,
  List<String> neighbors = const [],
  double troops = 0,
  String occupier = '',
  bool isPort = false,
  bool isCoastal = false,
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    occupierId: occupier,
    neighbors: neighbors,
    troops: troops,
    population: 20,
    gdp: 100,
    unrest: 0,
    fortification: 0,
    isPort: isPort,
    isCoastal: isCoastal,
  );
}

sim.WorldState buildState() {
  final war = sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return sim.WorldState(
    seed: 42,
    day: 5,
    playerCountryId: 'AAA',
    countries: {
      'AAA': country('AAA', gdp: 5000),
      'BBB': country('BBB', gdp: 300),
    },
    regions: {
      'AAA-1': region('AAA-1', owner: 'AAA', neighbors: ['BBB-1'], troops: 100),
      'BBB-1': region('BBB-1', owner: 'BBB', neighbors: ['AAA-1'], troops: 10),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
    fronts: [
      sim.Front(
        id: 'front-1',
        countryId: 'AAA',
        warId: war.id,
        name: 'Тестовый фронт',
        regionIds: const ['AAA-1'],
        createdDay: 0,
      ),
    ],
    warCouncils: [
      sim.WarCouncil(
        id: 'council-1',
        warId: war.id,
        leaderId: 'AAA',
        members: const ['AAA'],
        createdDay: 0,
        goalType: sim.WarGoalType.reparations,
        goalText: 'Репарации',
        goalApproved: true,
      ),
    ],
  );
}

void main() {
  testWidgets('War Room открывает четыре вкладки', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = buildState();
    final war = state.wars.single;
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
          body: WarRoomSheet(controller: controller, initialWarId: war.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Штаб войны'), findsOneWidget);
    expect(find.text('Фронты'), findsOneWidget);
    expect(find.text('Переговоры'), findsOneWidget);
    expect(find.text('Союзники'), findsOneWidget);
    expect(find.text('Хроника'), findsOneWidget);
    expect(find.text('Тестовый фронт'), findsOneWidget);

    await tester.tap(find.text('Переговоры'));
    await tester.pumpAndSettle();
    expect(find.text('ОЖИДАЕМЫЙ МИР'), findsOneWidget);
    expect(find.textContaining('Белый мир'), findsWidgets);

    await tester.tap(find.text('Союзники'));
    await tester.pumpAndSettle();
    expect(find.text('ВАША СТОРОНА'), findsOneWidget);
    expect(find.text('ПРОТИВНИК'), findsOneWidget);
    expect(find.text('Военный совет'), findsOneWidget);

    await tester.tap(find.text('Хроника'));
    await tester.pumpAndSettle();
    expect(find.text('ИТОГИ'), findsOneWidget);
    expect(find.text('ПОСЛЕДНИЕ БОИ'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('War Room помещается в узкое окно', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = buildState();
    final war = state.wars.single;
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
          body: WarRoomSheet(controller: controller, initialWarId: war.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Штаб войны'), findsOneWidget);
    expect(find.text('Фронты'), findsOneWidget);
    expect(find.text('Переговоры'), findsOneWidget);
    expect(find.text('Союзники'), findsOneWidget);
    expect(find.text('Хроника'), findsOneWidget);
    expect(find.text('Тестовый фронт'), findsOneWidget);

    await tester.tap(find.text('Переговоры'));
    await tester.pumpAndSettle();
    expect(find.text('ОЖИДАЕМЫЙ МИР'), findsOneWidget);

    await tester.tap(find.text('Союзники'));
    await tester.pumpAndSettle();
    expect(find.text('ВАША СТОРОНА'), findsOneWidget);

    await tester.tap(find.text('Хроника'));
    await tester.pumpAndSettle();
    expect(find.text('ИТОГИ'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('штаб показывает морскую высадку на побережье врага', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = buildState();
    final state = base.copyWith(
      regions: {
        'AAA-1': region(
          'AAA-1',
          owner: 'AAA',
          neighbors: const ['BBB-1'],
          troops: 100,
          isPort: true,
        ),
        'BBB-1': region(
          'BBB-1',
          owner: 'BBB',
          neighbors: const ['AAA-1'],
          troops: 10,
          isCoastal: true,
        ),
      },
    );
    final war = state.wars.single;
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
          body: WarRoomSheet(controller: controller, initialWarId: war.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Высадка'), findsOneWidget);
    await tester.tap(find.textContaining('Высадка'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Морская высадка'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
