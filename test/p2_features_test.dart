import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/command_center.dart';
import 'package:geopolitica/features/game/inbox_sheet.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:material_ui/material_ui.dart';

WorldMapData testMap() => WorldMapData.fromJson({
  'version': 1,
  'bounds': [0, 0, 1, 1],
  'countries': {
    'AAA': {
      'nameRu': 'Тестландия',
      'nameEn': 'Testland',
      'continent': 'Test',
      'population': 10000000,
      'gdp': 100000,
      'sovereign': true,
      'label': [0.25, 0.25],
      'regions': 1,
      'rings': [],
      'bbox': [0, 0, 0.5, 0.5],
      'centroid': [0.25, 0.25],
    },
    'BBB': {
      'nameRu': 'Соседия',
      'nameEn': 'Neighbor',
      'continent': 'Test',
      'population': 5000000,
      'gdp': 30000,
      'sovereign': true,
      'label': [0.75, 0.75],
      'regions': 1,
      'rings': [],
      'bbox': [0.5, 0.5, 1, 1],
      'centroid': [0.75, 0.75],
    },
  },
  'regions': [
    {
      'id': 'AAA-1',
      'country': 'AAA',
      'name': 'Север',
      'rings': [
        [0, 0, 0.5, 0, 0.5, 0.5, 0, 0.5, 0, 0],
      ],
      'bbox': [0, 0, 0.5, 0.5],
      'centroid': [0.25, 0.25],
      'neighbors': [1],
    },
    {
      'id': 'BBB-1',
      'country': 'BBB',
      'name': 'Юг',
      'rings': [
        [0.5, 0.5, 1, 0.5, 1, 1, 0.5, 1, 0.5, 0.5],
      ],
      'bbox': [0.5, 0.5, 1, 1],
      'centroid': [0.75, 0.75],
      'neighbors': [0],
    },
  ],
});

Widget scaled(Widget child) => MaterialApp(
  theme: ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF6C8CFF),
      brightness: Brightness.dark,
    ),
  ),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(1.3)),
    child: child!,
  ),
  home: Scaffold(body: child),
);

void main() {
  test('прогноз бюджета строится на 1–5 лет', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final forecast = controller.forecast;
    expect(forecast, hasLength(5));
    expect(forecast.last.gdp, greaterThan(0));
    expect(forecast.last.debtRatio.isFinite, isTrue);
    expect(forecast.first.balance.isFinite, isTrue);
  });

  test('маржинальный эффект налогов виден до применения', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final country = controller.country;
    final impact = controller.budgetImpactOf(
      country.copyWith(taxRate: country.taxRate + 0.02),
    );
    expect(impact.revenueDelta, greaterThan(0));
    expect(impact.isNeutral, isFalse);
  });

  test('инбокс содержит чек-лист первой недели', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final items = controller.inboxItems;
    expect(items.any((item) => item.id == 'onboarding'), isTrue);
    expect(
      controller.inboxActionCount,
      items.where((item) => item.requiresAction).length,
    );
  });

  test('агрегаты по регионам совпадают с ручным подсчётом', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final owned = controller.regionsOwnedBy('AAA');
    expect(owned, isNotEmpty);
    final manual =
        owned.fold<double>(0, (sum, r) => sum + r.unrest) / owned.length;
    expect(controller.averageUnrestOf('AAA'), closeTo(manual, 1e-9));
  });

  testWidgets('командный центр переключает разделы', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    GameSection? selected;
    await tester.pumpWidget(
      scaled(
        CommandCenterBar(
          active: GameSection.map,
          onSelect: (section) => selected = section,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Карта'), findsOneWidget);
    expect(find.text('Экономика'), findsOneWidget);
    await tester.tap(find.text('Экономика'));
    expect(selected, GameSection.economy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('инбокс показывает важные записи без переполнения', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    await tester.pumpWidget(scaled(InboxSheet(controller: controller)));
    await tester.pumpAndSettle();
    expect(find.text('Входящие'), findsOneWidget);
    expect(find.text('Чек-лист первой недели'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
