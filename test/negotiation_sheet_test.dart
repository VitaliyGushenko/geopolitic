import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/diplomacy/negotiation_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState country(String id, {double gdp = 1000}) => sim.CountryState(
  id: id,
  name: id,
  population: 50,
  gdp: gdp,
  taxRate: 0.28,
  militaryShare: 0.02,
  socialShare: 0.12,
  intelShare: 0.005,
  infraShare: 0.03,
  debt: gdp * 0.4,
  treasury: gdp * 0.2,
  stability: 60,
  infrastructure: 50,
  tech: 5,
  manpower: 0.5,
  army: 100,
);

sim.RegionState region(
  String id, {
  required String owner,
  bool capital = false,
  String occupier = '',
  List<String> neighbors = const [],
}) => sim.RegionState(
  id: id,
  name: id,
  countryId: owner,
  ownerId: owner,
  occupierId: occupier,
  neighbors: neighbors,
  troops: 10,
  population: 10,
  gdp: 100,
  unrest: 0,
  fortification: 0,
  control: 100,
  isCapital: capital,
);

sim.WorldState buildNegotiationState() {
  final war = sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  final base = sim.WorldState(
    seed: 42,
    day: 3,
    playerCountryId: 'AAA',
    countries: {
      'AAA': country('AAA', gdp: 5000),
      'BBB': country('BBB', gdp: 500),
    },
    regions: {
      'AAA-1': region('AAA-1', owner: 'AAA', capital: true),
      'BBB-1': region(
        'BBB-1',
        owner: 'BBB',
        occupier: 'AAA',
        neighbors: ['AAA-1'],
      ),
      'BBB-2': region('BBB-2', owner: 'BBB', capital: true),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
  return sim.openPeaceNegotiation(base, war.id);
}

Future<void> pumpNegotiation(
  WidgetTester tester,
  GameController controller,
  sim.NegotiationSession session,
) async {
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
        body: NegotiationSheet(controller: controller, sessionId: session.id),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('экран переговоров показывает условия и реакцию', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = buildNegotiationState();
    final session = state.negotiations.single;
    final controller = GameController(state);
    await pumpNegotiation(tester, controller, session);

    expect(find.textContaining('Переговоры: BBB'), findsOneWidget);
    expect(find.text('НАШИ УСЛОВИЯ'), findsOneWidget);
    expect(find.textContaining('порог согласия'), findsOneWidget);
    expect(find.text('Отправить'), findsOneWidget);

    await tester.tap(find.text('Отправить'));
    await tester.pumpAndSettle();

    // Белый мир больше не принимается автоматически: страна присылает
    // встречные условия, а война продолжается до сделки.
    expect(controller.state.wars, isNotEmpty);
    expect(controller.state.negotiations.single.round, 2);
    expect(controller.state.negotiations.single.deal.items, isNotEmpty);
  });

  testWidgets('встречное предложение группирует условия без дублей', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = buildNegotiationState();
    final session = base.negotiations.single;
    final counter = sim.Deal(
      id: 'counter',
      context: sim.NegotiationContext.peace,
      warId: session.warId,
      createdDay: base.day,
      items: [
        sim.DealItem(
          type: sim.DealItemType.whitePeace,
          fromId: 'BBB',
          toId: 'AAA',
        ),
        sim.DealItem(
          type: sim.DealItemType.regionTransfer,
          fromId: 'BBB',
          toId: 'AAA',
          regionId: 'BBB-1',
        ),
        sim.DealItem(
          type: sim.DealItemType.regionTransfer,
          fromId: 'AAA',
          toId: 'BBB',
          regionId: 'BBB-1',
        ),
        sim.DealItem(
          type: sim.DealItemType.cash,
          fromId: 'AAA',
          toId: 'BBB',
          amount: 10,
        ),
      ],
    );
    final state = base.copyWith(
      negotiations: [session.copyWith(deal: counter)],
    );
    final controller = GameController(state);
    await pumpNegotiation(tester, controller, state.negotiations.single);

    expect(find.text('ПОЛУЧАЕМ'), findsOneWidget);
    expect(find.text('ОТДАЁМ'), findsOneWidget);
    expect(find.text('УСЛОВИЯ'), findsOneWidget);
    expect(find.textContaining('Вам переходит BBB-1'), findsOneWidget);
    expect(find.textContaining('Вы передаёте BBB-1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('реакция и кнопки остаются на экране в узком окне', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = buildNegotiationState();
    final session = state.negotiations.single;
    final controller = GameController(state);
    await pumpNegotiation(tester, controller, session);

    expect(find.textContaining('Переговоры: BBB'), findsOneWidget);
    expect(find.textContaining('порог согласия'), findsOneWidget);
    expect(find.text('Отправить'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('переговоры без войны не показывают мир и лишние пленные', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = sim.WorldState(
      seed: 42,
      day: 3,
      playerCountryId: 'AAA',
      countries: {
        'AAA': country('AAA', gdp: 5000),
        'BBB': country('BBB', gdp: 500),
        'CCC': country('CCC', gdp: 300),
      },
      regions: {
        'AAA-1': region('AAA-1', owner: 'AAA', capital: true),
        'AAA-2': region('AAA-2', owner: 'AAA'),
        'BBB-1': region('BBB-1', owner: 'BBB', capital: true),
        'BBB-2': region('BBB-2', owner: 'BBB'),
        'CCC-1': region('CCC-1', owner: 'CCC'),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      influence: 10,
      sanctions: const [
        sim.Sanction(
          senderId: 'BBB',
          targetId: 'AAA',
          startDay: 0,
          expiresDay: 100,
          severity: 2,
        ),
      ],
    );
    final state = sim.openTreatyNegotiation(
      base,
      'BBB',
      sim.TreatyType.tradeAgreement,
    );
    final session = state.negotiations.single;
    final controller = GameController(state);
    await pumpNegotiation(tester, controller, session);

    expect(find.text('Договоры'), findsWidgets);
    expect(find.text('Мир'), findsNothing);
    expect(find.text('Белый мир / прекращение огня'), findsNothing);
    expect(find.text('Обмен пленными'), findsNothing);

    await tester.tap(find.text('Территории'));
    await tester.pumpAndSettle();
    expect(find.text('Выбрать территории на карте'), findsOneWidget);
    expect(find.textContaining('Выбрано: требуем'), findsOneWidget);
    expect(find.text('Демилитаризация противника'), findsOneWidget);
    expect(find.text('Белый мир / прекращение огня'), findsNothing);

    await tester.tap(find.text('Санкции'));
    await tester.pumpAndSettle();
    expect(find.text('Потребовать снять их санкции'), findsOneWidget);
    expect(find.text('Белый мир / прекращение огня'), findsNothing);

    await tester.tap(find.text('Третьи страны'));
    await tester.pumpAndSettle();
    expect(find.text('Санкции против страны'), findsOneWidget);
    expect(find.text('Эмбарго против страны'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('в мирных переговорах есть вкладка пленных и деньги', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final base = sim.WorldState(
      seed: 42,
      day: 3,
      playerCountryId: 'AAA',
      countries: {
        'AAA': country('AAA', gdp: 5000),
        'BBB': country('BBB', gdp: 500),
      },
      regions: {
        'AAA-1': region('AAA-1', owner: 'AAA', capital: true),
        'BBB-1': region('BBB-1', owner: 'BBB', capital: true),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      influence: 10,
      pows: const [
        sim.PowCohort(
          id: 'pow|BBB|AAA',
          holderId: 'BBB',
          originId: 'AAA',
          count: 8,
          officers: 1,
          sinceDay: 0,
        ),
        sim.PowCohort(
          id: 'pow|AAA|BBB',
          holderId: 'AAA',
          originId: 'BBB',
          count: 4,
          officers: 1,
          sinceDay: 0,
        ),
      ],
    );
    final state = sim.openTreatyNegotiation(
      base,
      'BBB',
      sim.TreatyType.tradeAgreement,
    );
    final session = state.negotiations.single;
    final controller = GameController(state);
    await pumpNegotiation(tester, controller, session);

    await tester.tap(find.text('Пленные'));
    await tester.pumpAndSettle();

    expect(find.text('Вернуть наших'), findsOneWidget);
    expect(find.text('Передать их'), findsOneWidget);
    expect(find.text('Все на всех'), findsOneWidget);
    expect(find.text('Деньги'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
