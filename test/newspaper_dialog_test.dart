import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/news/newspaper_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.WorldState _world() {
  return sim.WorldState(
    seed: 1,
    day: 12,
    playerCountryId: 'AAA',
    countries: {
      'AAA': const sim.CountryState(
        id: 'AAA',
        name: 'Атлантия',
        population: 10,
        gdp: 100,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        debt: 40,
        treasury: 3,
        stability: 60,
        infrastructure: 50,
        tech: 5,
        manpower: 0.1,
      ),
    },
    regions: const {},
    news: const [
      sim.NewsItem(
        day: 12,
        title: 'Война объявлена',
        body: 'Атлантия объявила войну Бореалии.',
        type: 'war',
        importance: sim.NewsImportance.breaking,
      ),
      sim.NewsItem(
        day: 12,
        title: 'Новый союз',
        body: 'Две страны создали оборонительный союз.',
        type: 'alliance',
        importance: sim.NewsImportance.major,
      ),
    ],
    config: sim.EconomyConfig.defaults,
  );
}

void main() {
  testWidgets('газета показывает главную и второстепенную новость', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 700));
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
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showNewspaperDialog(context, controller),
                child: const Text('Открыть газету'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть газету'));
    await tester.pumpAndSettle();

    expect(find.text('МИРОВЫЕ ВЕСТИ'), findsOneWidget);
    expect(find.text('Война объявлена'), findsOneWidget);
    expect(find.text('Новый союз'), findsOneWidget);
    expect(find.text('СПЕЦИАЛЬНЫЙ ВЫПУСК'), findsOneWidget);
    expect(find.text('АНАЛИТИКА'), findsOneWidget);
    expect(find.text('СЛУХИ'), findsOneWidget);

    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();

    expect(controller.state.newspaperReadDay, 12);
    expect(tester.takeException(), isNull);
  });
}
