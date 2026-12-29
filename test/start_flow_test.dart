import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/start/load_game_screen.dart';
import 'package:geopolitica/features/start/new_game_screen.dart';
import 'package:geopolitica/features/start/start_screen.dart';
import 'package:geopolitica/services/game/save_repository.dart';
import 'package:geopolitica/services/localization/app_strings.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

class _MemorySaves extends SaveRepository {
  _MemorySaves(this.states);

  final Map<int, sim.WorldState> states;

  @override
  Future<void> save(int slot, sim.WorldState state) async {
    states[slot] = state;
  }

  @override
  Future<sim.WorldState?> load(int slot) async => states[slot];

  @override
  Future<bool> hasAutosave() async =>
      states.containsKey(SaveRepository.autosaveSlot);

  @override
  Future<void> delete(int slot) async {
    states.remove(slot);
  }

  @override
  Future<SaveSlotInfo?> info(int slot) async {
    final state = states[slot];
    if (state == null) return null;
    return SaveSlotInfo(
      slot: slot,
      countryName: state.player.name,
      day: state.day,
      date: state.date,
      isAutosave: slot == SaveRepository.autosaveSlot,
      difficulty: state.aiDifficulty.code,
      scenario: state.scenarioCode,
      challenge: state.challenge.code,
      savedAt: DateTime(2026, 12, 29, 12),
    );
  }
}

sim.WorldState _state({
  required String name,
  sim.AiDifficulty difficulty = sim.AiDifficulty.normal,
  int day = 4,
}) {
  final country = sim.CountryState(
    id: 'AAA',
    name: name,
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 20,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
  return sim.WorldState(
    seed: 42,
    day: day,
    playerCountryId: 'AAA',
    countries: {'AAA': country},
    regions: {
      'AAA-1': sim.RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: 50,
        gdp: 1000,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    aiDifficulty: difficulty,
  );
}

void main() {
  setUp(() {
    AppStrings.language = AppLanguage.ru;
  });

  testWidgets('стартовая страница без сохранений: Продолжить недоступна', (
    tester,
  ) async {
    final saves = _MemorySaves({});
    await tester.pumpWidget(
      MaterialApp(home: StartScreen(repository: saves)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Продолжить'), findsOneWidget);
    expect(find.text('Новая игра'), findsOneWidget);
    expect(find.text('Загрузить'), findsOneWidget);
    expect(find.text('Сохранений пока нет'), findsOneWidget);
    expect(find.text('Выбери сложность'), findsNothing);

    final continueButton = tester.widget<ButtonStyleButton>(
      find
          .ancestor(
            of: find.text('Продолжить'),
            matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
          )
          .first,
    );
    expect(continueButton.onPressed, isNull);
  });

  testWidgets('стартовая страница показывает сводку последнего сейва', (
    tester,
  ) async {
    final saves = _MemorySaves({
      SaveRepository.autosaveSlot: _state(
        name: 'Германия',
        difficulty: sim.AiDifficulty.hard,
      ),
    });
    await tester.pumpWidget(
      MaterialApp(home: StartScreen(repository: saves)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Продолжить'), findsOneWidget);
    expect(find.textContaining('Германия'), findsOneWidget);
    expect(find.textContaining('Сложная'), findsOneWidget);
    expect(find.text('Сохранений пока нет'), findsNothing);
  });

  testWidgets('новая игра требует выбрать сложность до перехода к стране', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: NewGameScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Выбери сложность'), findsOneWidget);
    expect(find.text('Лёгкая'), findsOneWidget);
    expect(find.text('Обычная'), findsOneWidget);
    expect(find.text('Сложная'), findsOneWidget);

    ButtonStyleButton chooseButton() => tester.widget<ButtonStyleButton>(
      find
          .ancestor(
            of: find.text('Выбрать страну'),
            matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
          )
          .first,
    );
    expect(chooseButton().onPressed, isNull);

    await tester.tap(find.text('Обычная'));
    await tester.pumpAndSettle();
    expect(chooseButton().onPressed, isNotNull);
  });

  testWidgets('список сохранений показывает сложность и сценарий слота', (
    tester,
  ) async {
    final saves = _MemorySaves({
      SaveRepository.autosaveSlot: _state(
        name: 'Франция',
        difficulty: sim.AiDifficulty.easy,
      ),
      1: _state(name: 'Япония', difficulty: sim.AiDifficulty.hard, day: 12),
    });
    await tester.pumpWidget(
      MaterialApp(home: LoadGameScreen(repository: saves)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Франция'), findsOneWidget);
    expect(find.textContaining('Япония'), findsOneWidget);
    expect(find.textContaining('Лёгкая'), findsOneWidget);
    expect(find.textContaining('Сложная'), findsOneWidget);
  });
}
