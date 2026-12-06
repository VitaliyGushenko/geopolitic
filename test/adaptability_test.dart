import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/game_screen.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_screen.dart';
import 'package:geopolitica/features/settings/settings_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica/services/game/save_repository.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' show WorldState;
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

Widget scaled(Widget child) {
  return MaterialApp(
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
    home: child,
  );
}

void main() {
  testWidgets('карта не переполняется на 640×360 при text scale 1.3', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final map = testMap();
    final state = WorldFactory.create(map, 'AAA');
    final controller = GameController(state);

    await tester.pumpWidget(
      scaled(
        MapScreen(
          initialData: map,
          initialGame: controller,
          repository: _MemorySaveRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('настройки не переполняются на 640×360 при text scale 1.3', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(scaled(const SettingsDialog()));
    await tester.pumpAndSettle();

    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Вибрация'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('экономика не переполняется на 640×360 при text scale 1.3', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final map = testMap();
    final state = WorldFactory.create(map, 'AAA');
    final controller = GameController(state);

    await tester.pumpWidget(
      scaled(
        GameScreen(
          mapData: map,
          controller: controller,
          repository: _MemorySaveRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
