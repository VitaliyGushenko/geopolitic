import 'package:geopolitica/features/game/day_summary_sheet.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_layers.dart';
import 'package:geopolitica/features/map/region_inspector_sheet.dart';
import 'package:geopolitica/features/news/world_chronicle_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

WorldMapData p2Map() {
  return WorldMapData.fromJson({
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
        'bbox': [0, 0, 1, 1],
        'centroid': [0.25, 0.25],
      },
    },
    'regions': [
      {
        'id': 'AAA-1',
        'country': 'AAA',
        'name': 'Север',
        'rings': [
          [0, 0, 1, 0, 1, 1, 0, 1, 0, 0],
        ],
        'bbox': [0, 0, 1, 1],
        'centroid': [0.25, 0.25],
        'neighbors': [],
      },
    ],
  });
}

Future<void> pumpHarness(
  WidgetTester tester,
  Widget child,
) async {
  await tester.binding.setSurfaceSize(const Size(1000, 600));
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('инспектор региона показывает действия', (tester) async {
    final map = p2Map();
    final state = WorldFactory.create(map, 'AAA');
    final controller = GameController(state);
    await pumpHarness(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showRegionInspector(
            context,
            controller: controller,
            data: map,
            regionId: 'AAA-1',
          ),
          child: const Text('Открыть регион'),
        ),
      ),
    );
    await tester.tap(find.text('Открыть регион'));
    await tester.pumpAndSettle();

    expect(find.text('Север'), findsOneWidget);
    expect(find.textContaining('Инвестировать'), findsOneWidget);
    expect(find.textContaining('Укрепить'), findsOneWidget);

    await tester.tap(find.textContaining('Гарнизон ·'));
    await tester.pumpAndSettle();
    expect(find.text('Пополнить гарнизон'), findsOneWidget);
    expect(find.text('Забрать из гарнизона'), findsOneWidget);
  });

  testWidgets('итоги дня и хроника открываются', (tester) async {
    final map = p2Map();
    final state = WorldFactory.create(map, 'AAA');
    final controller = GameController(state);

    await pumpHarness(
      tester,
      Builder(
        builder: (context) => Column(
          children: [
            TextButton(
              onPressed: () => showDaySummary(
                context,
                controller: controller,
                before: state,
              ),
              child: const Text('Итоги'),
            ),
            TextButton(
              onPressed: () => showWorldChronicle(
                context,
                controller: controller,
              ),
              child: const Text('Хроника'),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Итоги'));
    await tester.pumpAndSettle();
    expect(find.text('Итоги дня'), findsOneWidget);
    await tester.tap(find.text('Продолжить'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Хроника'));
    await tester.pumpAndSettle();
    expect(find.text('Хроника мира'), findsOneWidget);
  });

  test('слой напряжённости имеет легенду', () {
    final items = mapLegendFor(MapLayer.tension);
    expect(items, isNotEmpty);
    expect(items.first.label, 'Спокойно');
  });
}
