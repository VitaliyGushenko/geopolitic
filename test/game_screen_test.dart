import 'package:geopolitica_sim/geopolitica_sim.dart' show WorldState;
import 'package:geopolitica/features/game/game_screen.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/save_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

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
  testWidgets('игровой экран запускается и завершает день', (tester) async {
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
        home: GameScreen(
          mapData: testMap(),
          countryId: 'AAA',
          repository: _MemorySaveRepository(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Тестландия'), findsWidgets);
    expect(find.text('День'), findsOneWidget);
    expect(find.text('Сводка'), findsOneWidget);
    expect(find.text('Бюджет'), findsOneWidget);
    expect(find.text('Отрасли'), findsOneWidget);

    await tester.tap(find.text('Бюджет'));
    await tester.pumpAndSettle();
    expect(find.text('Налоги'), findsOneWidget);

    await tester.tap(find.text('День'));
    await tester.pumpAndSettle();

    if (find.text('МИРОВЫЕ ВЕСТИ').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('день 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
