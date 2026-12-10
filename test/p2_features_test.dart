import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/common/game_hud.dart';
import 'package:geopolitica/features/game/command_center.dart';
import 'package:geopolitica/features/game/inbox_sheet.dart';
import 'package:geopolitica/features/endgame/goal_progress_sheet.dart';
import 'package:geopolitica/features/game/world_ranking_tab.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/news/news_details_dialog.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/features/tutorial/glossary_dialog.dart';
import 'package:geopolitica/features/tutorial/help_reference_sheet.dart';
import 'package:geopolitica/features/tutorial/onboarding_checklist_dialog.dart';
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
    expect(find.text('Страна'), findsOneWidget);
    expect(find.text('Разведка'), findsNothing);
    await tester.tap(find.text('Страна'));
    expect(selected, GameSection.country);
    expect(tester.takeException(), isNull);
  });

  testWidgets('игровая шапка показывает три KPI и меню «Ещё»', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    await tester.pumpWidget(
      scaled(
        GameTopBar(
          controller: controller,
          onBack: () {},
          menuItems: [
            GameTopBarItem(
              label: 'Настройки',
              icon: Icons.tune,
              onSelected: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Казна'), findsOneWidget);
    expect(find.text('Стабильность'), findsOneWidget);
    expect(find.text('Влияние'), findsOneWidget);
    expect(find.textContaining('Цель:'), findsOneWidget);
    expect(find.byTooltip('Ещё'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('новость находит страну и войну', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final countryNews = const sim.NewsItem(
      day: 1,
      title: 'Соседия меняет курс',
      body: 'Соседия объявила о реформах.',
      type: 'politics',
    );
    expect(controller.newsLinkFor(countryNews)?.countryId, 'BBB');

    final war = controller.declareWar('BBB');
    expect(war.ok, isTrue);
    final warNews = const sim.NewsItem(
      day: 1,
      title: 'Война',
      body: 'AAA и BBB начали войну.',
      type: 'war',
    );
    expect(controller.newsLinkFor(warNews)?.warId, isNotNull);
  });

  testWidgets('новость открывает связанную страну', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    String? opened;
    await tester.pumpWidget(
      scaled(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showNewsDetails(
              context,
              controller: controller,
              item: const sim.NewsItem(
                day: 1,
                title: 'Соседия меняет курс',
                body: 'Соседия объявила о реформах.',
                type: 'politics',
              ),
              onOpenCountry: (countryId) => opened = countryId,
            ),
            child: const Text('Открыть новость'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть новость'));
    await tester.pumpAndSettle();
    expect(find.text('Открыть страну'), findsOneWidget);
    await tester.tap(find.text('Открыть страну'));
    expect(opened, 'BBB');
    expect(tester.takeException(), isNull);
  });

  test('реакция фракций на рост военных расходов', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final candidate = controller.country.copyWith(
      militaryShare: controller.country.militaryShare + 0.02,
    );
    final reactions = controller.factionReactionOf(candidate);
    final army = reactions.firstWhere((item) => item.name == 'Армия');
    expect(army.delta, greaterThan(0));
  });

  testWidgets('рейтинг открывает страну по тапу', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    String? opened;
    await tester.pumpWidget(
      scaled(
        WorldRankingTab(
          controller: controller,
          onOpenCountry: (countryId) => opened = countryId,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('AAA').first);
    expect(opened, 'AAA');
    expect(tester.takeException(), isNull);
  });

  testWidgets('экран цели показывает подцели', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    await tester.pumpWidget(
      scaled(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showGoalProgress(context, controller: controller),
            child: const Text('Открыть цель'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть цель'));
    await tester.pumpAndSettle();
    expect(find.text('Цель партии'), findsOneWidget);
    expect(find.text('Подцели'), findsOneWidget);
    expect(find.text('Что делать дальше'), findsOneWidget);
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

  test('чек-лист первой недели отмечает бюджет и день', () async {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    expect(controller.onboardingCompletedCount, 0);

    controller.setTaxRate(0.30);
    expect(controller.hasOnboardingStep('onboarding-budget'), isTrue);

    await controller.advanceDayAsync();
    expect(controller.hasOnboardingStep('onboarding-day'), isTrue);
    expect(controller.onboardingCompletedCount, greaterThanOrEqualTo(2));
    expect(controller.advisorHint, isNotNull);
  });

  testWidgets('диалог чек-листа показывает пять шагов', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    await tester.pumpWidget(
      scaled(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showOnboardingChecklist(context, controller),
            child: const Text('Открыть чек-лист'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть чек-лист'));
    await tester.pumpAndSettle();
    expect(find.text('0/5'), findsOneWidget);
    expect(find.text('Изменить одну статью бюджета'), findsOneWidget);
    expect(find.text('Завершить день и прочитать итоги'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('советник при войне ведёт в штаб', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final outcome = controller.declareWar('BBB');
    expect(outcome.ok, isTrue);
    expect(controller.advisorHint?.action, AdvisorAction.war);
  });

  test('закрытая подсказка советника не возвращается', () {
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    final hint = controller.advisorHint;
    expect(hint, isNotNull);
    controller.markHintSeen('advisor:${hint!.title}');
    expect(controller.advisorHint, isNull);
  });

  test('советник предупреждает о низкой казне', () {
    final base = WorldFactory.create(testMap(), 'AAA');
    final player = base.player.copyWith(treasury: base.player.gdp * 0.001);
    final controller = GameController(
      base.copyWith(countries: {...base.countries, 'AAA': player}),
    );

    final hints = controller.advisorHints;
    final treasuryHint = hints.where((hint) => hint.id == 'treasury_low');
    expect(treasuryHint, isNotEmpty);
    expect(treasuryHint.first.severity, AdvisorSeverity.critical);
    expect(treasuryHint.first.action, AdvisorAction.budget);
  });

  test('советник замечает санкции против страны', () {
    final base = WorldFactory.create(testMap(), 'AAA');
    final controller = GameController(
      base.copyWith(
        sanctions: const [
          sim.Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 365,
            severity: 3,
          ),
        ],
      ),
    );

    final hints = controller.advisorHints;
    final sanctionHint = hints.where((hint) => hint.id == 'sanctions');
    expect(sanctionHint, isNotEmpty);
    expect(sanctionHint.first.action, AdvisorAction.diplomacy);
    expect(sanctionHint.first.details, isNotEmpty);
  });

  test('советник показывает несколько приоритетных рекомендаций', () {
    final base = WorldFactory.create(testMap(), 'AAA');
    final player = base.player.copyWith(
      treasury: base.player.gdp * 0.001,
      stability: 25,
      socialShare: 0.06,
    );
    final controller = GameController(
      base.copyWith(
        countries: {...base.countries, 'AAA': player},
        sanctions: const [
          sim.Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 365,
            severity: 3,
          ),
        ],
      ),
    );

    final hints = controller.advisorHints;
    expect(hints.length, greaterThan(2));
    expect(hints.map((hint) => hint.id), contains('treasury_low'));
    expect(hints.map((hint) => hint.id), contains('sanctions'));
    expect(hints.first.severity, AdvisorSeverity.critical);
  });

  testWidgets('справочник «Как играть» ищет разделы', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = GameController(WorldFactory.create(testMap(), 'AAA'));
    await tester.pumpWidget(
      scaled(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showHelpReference(context, controller: controller),
            child: const Text('Открыть справку'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть справку'));
    await tester.pumpAndSettle();
    expect(find.text('Как играть'), findsOneWidget);
    expect(find.text('С чего начать'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'война');
    await tester.pumpAndSettle();
    expect(find.text('Война'), findsOneWidget);
    expect(find.text('С чего начать'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('глоссарий открывается и фильтрует термины', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      scaled(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showGlossaryDialog(context),
            child: const Text('Открыть глоссарий'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть глоссарий'));
    await tester.pumpAndSettle();
    expect(find.text('Глоссарий'), findsOneWidget);
    expect(find.text('Влияние'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'снабжение');
    await tester.pumpAndSettle();
    expect(find.text('Снабжение'), findsOneWidget);
    expect(find.text('Влияние'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
