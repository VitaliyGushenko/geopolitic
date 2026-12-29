import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id, {required String capital}) {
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
    capitalRegionId: capital,
  );
}

sim.RegionState _region(
  String id, {
  required String owner,
  required List<String> neighbors,
  double troops = 0,
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: 100,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState _world() {
  return sim.WorldState(
    seed: 7,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', capital: 'A1'),
      'BBB': _country('BBB', capital: 'B1'),
    },
    regions: {
      'A1': _region('A1', owner: 'AAA', neighbors: ['A2'], troops: 40),
      'A2': _region('A2', owner: 'AAA', neighbors: ['A1', 'A3'], troops: 0),
      'A3': _region('A3', owner: 'AAA', neighbors: ['A2'], troops: 0),
      'B1': _region('B1', owner: 'BBB', neighbors: ['A3'], troops: 10),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    wars: [sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
    pows: const [
      sim.PowCohort(
        id: 'p1',
        holderId: 'AAA',
        originId: 'BBB',
        count: 10,
        officers: 2,
        sinceDay: 0,
      ),
      sim.PowCohort(
        id: 'p2',
        holderId: 'BBB',
        originId: 'AAA',
        count: 4,
        officers: 1,
        sinceDay: 0,
      ),
    ],
  );
}

GameController _controllerWithMarch() {
  var moved = sim
      .orderArmyMove(
        _world(),
        countryId: 'AAA',
        sourceRegionId: 'A1',
        targetRegionId: 'A3',
        troops: 10,
      )
      .state;
  moved = sim.advanceArmyMovements(moved);
  return GameController(moved);
}

Widget _app(Widget child, {bool scaled = false}) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C8CFF),
        brightness: Brightness.dark,
      ),
    ),
    builder: scaled
        ? (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          )
        : null,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('в панели войны есть список маршей и отмена', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(_app(WarSheet(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Марши · 1 в пути'), findsOneWidget);
    await tester.tap(find.text('Марши · 1 в пути'));
    await tester.pumpAndSettle();
    expect(find.text('A1 → A3'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Марш A1 в A3')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('movements-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Отменить: A1 → A3'));
    await tester.pumpAndSettle();
    expect(find.text('Отменить марш?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Отменить марш'));
    await tester.pumpAndSettle();

    expect(controller.state.movements, hasLength(1));
    final retreat = controller.state.movements.single;
    expect(retreat.retreating, isTrue);
    expect(retreat.path, ['A2', 'A1']);
    expect(find.textContaining('повернула назад'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('штаб войны показывает пленных обеих сторон', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    await tester.pumpWidget(_app(WarSheet(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Пленные'), findsOneWidget);
    await tester.tap(find.text('Пленные'));
    await tester.pumpAndSettle();
    expect(find.text('Взяли мы'), findsOneWidget);
    expect(find.text('Взяли у нас'), findsOneWidget);
    expect(find.text('10,0 тыс.'), findsOneWidget);
    expect(find.text('4,0 тыс.'), findsOneWidget);
    expect(find.text('Их офицеры у нас'), findsOneWidget);
    expect(find.text('Наши офицеры у них'), findsOneWidget);
    expect(find.text('Давление плена'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('пленные: освобождение из штаба', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    await tester.pumpWidget(_app(WarSheet(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Пленные'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pow-actions')));
    await tester.pumpAndSettle();
    expect(find.text('Освободить'), findsWidgets);

    await tester.tap(find.text('Освободить').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Освободить'));
    await tester.pumpAndSettle();

    expect(
      controller.state.pows.where(
        (cohort) => cohort.holderId == 'AAA' && cohort.originId == 'BBB',
      ),
      isEmpty,
    );
    expect(find.textContaining('Освобождено'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('пленные: выкуп переводит деньги', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    final beforeHolder = controller.state.countries['AAA']!.treasury;
    final beforeOrigin = controller.state.countries['BBB']!.treasury;
    await tester.pumpWidget(_app(WarSheet(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Пленные'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pow-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выкуп за 5,0 млрд'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Взять выкуп'));
    await tester.pumpAndSettle();

    expect(
      controller.state.countries['AAA']!.treasury,
      greaterThan(beforeHolder),
    );
    expect(controller.state.countries['BBB']!.treasury, lessThan(beforeOrigin));
    expect(find.textContaining('Выкуп:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('обмен пленными открывается из штаба войны', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    await tester.pumpWidget(_app(WarSheet(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Пленные'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pow-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Обмен пленными'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Наши у них'), findsOneWidget);
    expect(find.text('Все на всех'), findsOneWidget);
    expect(find.text('Предложить обмен'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('список маршей помещается на телефоне', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _controllerWithMarch();
    await tester.pumpWidget(
      _app(WarSheet(controller: controller), scaled: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Марши · 1 в пути'), findsOneWidget);
    await tester.tap(find.text('Марши · 1 в пути'));
    await tester.pumpAndSettle();
    expect(find.text('A1 → A3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
