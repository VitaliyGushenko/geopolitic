import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/diplomacy_sheet.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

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
        'regions': 0,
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
        'regions': 0,
        'rings': [],
        'bbox': [0.5, 0.5, 1, 1],
        'centroid': [0.75, 0.75],
      },
    },
    'regions': [],
  });
}

sim.CountryState country(String id, {double gdp = 1000}) {
  return sim.CountryState(
    id: id,
    name: id == 'AAA' ? 'Тестландия' : 'Соседия',
    population: 10,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: gdp * 0.02,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.05,
  );
}

sim.WorldState world() {
  return sim.WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {'AAA': country('AAA'), 'BBB': country('BBB', gdp: 300)},
    regions: const {},
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    relations: {sim.relationKey('AAA', 'BBB'): 50},
    pows: const [
      sim.PowCohort(
        id: 'pow|BBB|AAA',
        holderId: 'BBB',
        originId: 'AAA',
        count: 10,
        officers: 1,
        sinceDay: 0,
      ),
    ],
  );
}

void main() {
  testWidgets('карточка страны заключает договор и вводит санкции', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final game = GameController(world());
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
          body: ForeignCountrySheet(
            game: game,
            data: testMap(),
            countryId: 'BBB',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Торговое соглашение'), findsOneWidget);
    expect(find.text('Договоры'), findsOneWidget);
    expect(find.text('Пленные'), findsWidgets);

    await tester.tap(find.textContaining('Предложить').first);
    await tester.pumpAndSettle();

    expect(game.state.treaties, hasLength(1));
    expect(find.textContaining('Официальный ответ'), findsOneWidget);
    expect(find.textContaining('Решение: предложение принято'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Подписан договор'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final sanctions = find.text('Ввести · 1 влияние');
    await tester.scrollUntilVisible(sanctions, 200);
    await tester.tap(sanctions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Подтвердить'));
    await tester.pumpAndSettle();

    expect(game.state.sanctions, hasLength(1));
    expect(game.state.treaties, isEmpty);
    await tester.scrollUntilVisible(find.text('Ваши санкции действуют'), 200);
    expect(find.text('Ваши санкции действуют'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('карточка страны предлагает мирный обмен пленными', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final game = GameController(world());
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
          body: ForeignCountrySheet(
            game: game,
            data: testMap(),
            countryId: 'BBB',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Обменять пленных'), 300);
    expect(find.text('Обменять пленных'), findsOneWidget);
    await tester.tap(find.text('Обменять пленных'));
    await tester.pumpAndSettle();

    expect(find.text('Обмен пленными'), findsOneWidget);
    expect(find.textContaining('Наши у них'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('карточка страны скрывает данные и запускает разведку', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final game = GameController(world());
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
          body: ForeignCountrySheet(
            game: game,
            data: testMap(),
            countryId: 'BBB',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('—'), findsWidgets);
    expect(find.byKey(const ValueKey('intel-recon')), findsOneWidget);
    expect(find.byKey(const ValueKey('intel-tech')), findsOneWidget);
    expect(find.byKey(const ValueKey('intel-sabotage')), findsOneWidget);
    expect(find.byKey(const ValueKey('intel-destabilize')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('intel-recon')),
      300,
    );
    await tester.tap(find.byKey(const ValueKey('intel-recon')));
    await tester.pumpAndSettle();

    expect(game.state.intelMissions, hasLength(1));
    expect(
      game.state.intelMissions.first.type,
      sim.IntelOperationType.reconnaissance,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('карточка страны показывает просьбу снять санкции и эмбарго', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = world();
    final game = GameController(
      base.copyWith(
        sanctions: const [
          sim.Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 100,
            severity: 2,
          ),
        ],
        embargoes: const [
          sim.Embargo(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 100,
            resourceCodes: ['energy'],
          ),
        ],
      ),
    );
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
          body: ForeignCountrySheet(
            game: game,
            data: testMap(),
            countryId: 'BBB',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Санкции против вас'), findsOneWidget);
    expect(find.text('Эмбарго против вас'), findsOneWidget);
    expect(find.text('Попросить снять · 1 влияние'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('карточка страны работает в узком окне', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final game = GameController(world());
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
          body: ForeignCountrySheet(
            game: game,
            data: testMap(),
            countryId: 'BBB',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Соседия'), findsOneWidget);
    await tester.tap(find.text('Действия'));
    await tester.pumpAndSettle();
    expect(find.text('Торговое соглашение'), findsOneWidget);
    expect(find.text('Договоры'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('intel-recon')),
      300,
    );
    expect(find.byKey(const ValueKey('intel-recon')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
