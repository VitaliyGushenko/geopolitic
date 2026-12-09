import 'package:geopolitica_sim/geopolitica_sim.dart' show WorldState;
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_painter.dart';
import 'package:geopolitica/features/map/map_screen.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica/services/game/save_repository.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _MemorySaveRepository extends SaveRepository {
  final Map<int, WorldState> _states = {};

  @override
  Future<void> save(int slot, WorldState state) async {
    _states[slot] = state;
  }

  @override
  Future<void> autosave(WorldState state) =>
      save(SaveRepository.autosaveSlot, state);

  @override
  Future<WorldState?> load(int slot) async => _states[slot];

  @override
  Future<WorldState?> loadAutosave() => load(SaveRepository.autosaveSlot);

  @override
  Future<bool> hasAutosave() async =>
      _states.containsKey(SaveRepository.autosaveSlot);

  @override
  Future<SaveSlotInfo?> info(int slot) async {
    final state = _states[slot];
    if (state == null) return null;
    return SaveSlotInfo(
      slot: slot,
      countryName: state.player.name,
      day: state.day,
      date: state.date,
      isAutosave: slot == SaveRepository.autosaveSlot,
    );
  }
}

WorldMapData testMap() {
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
}

void main() {
  testWidgets('карта работает как основной игровой экран', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final map = testMap();
    final state = WorldFactory.create(map, 'AAA');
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
        home: MapScreen(
          initialData: map,
          initialGame: controller,
          repository: _MemorySaveRepository(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('День'), findsOneWidget);
    expect(find.text('Тестландия'), findsWidgets);
    final mapPaint = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is WorldMapPainter,
    );
    expect(mapPaint, findsOneWidget);
    expect(tester.getSize(mapPaint).width, greaterThan(100));

    await tester.tap(find.text('День'));
    await tester.pumpAndSettle();

    if (find.text('Итоги дня').evaluate().isNotEmpty) {
      await tester.tap(find.text('Продолжить'));
      await tester.pumpAndSettle();
    }
    if (find.text('МИРОВЫЕ ВЕСТИ').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
    }
    if (find.text('Отклонить').evaluate().isNotEmpty) {
      await tester.tap(find.text('Отклонить'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('день 2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Война'));
    await tester.pumpAndSettle();
    expect(find.text('Штаб войны'), findsNothing);
    expect(find.text('Режим войны'), findsOneWidget);
    await tester.tap(find.text('Штаб'));
    await tester.pumpAndSettle();
    expect(find.text('Штаб войны'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Режим войны'), findsOneWidget);
    expect(find.text('Карта'), findsOneWidget);

    await tester.tap(find.byTooltip('Скрыть подсказку'));
    await tester.pumpAndSettle();
    expect(find.text('Режим войны'), findsNothing);
    expect(find.byTooltip('Показать подсказку режима войны'), findsOneWidget);

    await tester.tap(find.byTooltip('Показать подсказку режима войны'));
    await tester.pumpAndSettle();
    expect(find.text('Режим войны'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('слои карты переключаются и показывают легенду', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final map = testMap();
    final state = WorldFactory.create(map, 'AAA');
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
        home: MapScreen(
          initialData: map,
          initialGame: controller,
          repository: _MemorySaveRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ещё'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Слои карты').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отношения'));
    await tester.pumpAndSettle();

    expect(find.text('Дружелюбные'), findsOneWidget);
    expect(find.text('Враждебные'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
