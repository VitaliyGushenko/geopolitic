import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/war/peace_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id, {required double gdp, double army = 100}) {
  return sim.CountryState(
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
    treasury: 50,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 1,
    army: army,
  );
}

sim.RegionState _region(
  String id, {
  required String country,
  required List<String> neighbors,
  double troops = 0,
  String occupierId = '',
}) {
  return sim.RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: 100,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState _world({sim.PendingPeace? pendingPeace}) {
  final war = sim.War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return sim.WorldState(
    seed: 9,
    day: 20,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', gdp: 1000, army: 200),
      'BBB': _country('BBB', gdp: 500, army: 100),
      'DDD': _country('DDD', gdp: 800, army: 120),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        country: 'AAA',
        neighbors: ['BBB-1'],
        troops: 100,
      ),
      'BBB-1': _region(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'BBB-2'],
        troops: 20,
        occupierId: 'AAA',
      ),
      'BBB-2': _region('BBB-2', country: 'BBB', neighbors: ['BBB-1']),
      'DDD-1': _region('DDD-1', country: 'DDD', neighbors: const []),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
    pendingPeace: pendingPeace,
  );
}

Future<void> _pump(WidgetTester tester, GameController controller) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1000));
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
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showPendingPeaceDialog(context, controller),
              child: const Text('Открыть предложение'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('предложение обмена пленными принимается без мира', (
    tester,
  ) async {
    final pending = const sim.PendingPeace(
      warId: 'AAA|BBB|0',
      fromCountryId: 'BBB',
      day: 20,
      offer: sim.PeaceOffer.prisonerExchange,
      powFromEnemy: 10,
      powFromUs: 8,
      text: 'Предлагаем обменять пленных.',
    );
    final base = _world(pendingPeace: pending);
    final state = base.copyWith(
      pows: const [
        sim.PowCohort(
          id: 'pow|AAA|BBB',
          holderId: 'AAA',
          originId: 'BBB',
          count: 8,
          officers: 1,
          sinceDay: 0,
        ),
        sim.PowCohort(
          id: 'pow|BBB|AAA',
          holderId: 'BBB',
          originId: 'AAA',
          count: 10,
          officers: 2,
          sinceDay: 0,
        ),
      ],
    );
    final controller = GameController(state);
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть предложение'));
    await tester.pumpAndSettle();

    expect(find.text('Обмен пленными'), findsWidgets);
    expect(find.text('Обменять'), findsOneWidget);
    expect(find.text('Вернут наших'), findsOneWidget);

    await tester.tap(find.text('Обменять'));
    await tester.pumpAndSettle();

    expect(controller.state.wars, hasLength(1));
    expect(controller.state.pendingPeace, isNull);
    expect(controller.state.pows, isEmpty);
    expect(controller.state.powReturns, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('предложение мира с территориями передаёт регионы игроку', (
    tester,
  ) async {
    final state = _world(
      pendingPeace: const sim.PendingPeace(
        warId: 'AAA|BBB|0',
        fromCountryId: 'BBB',
        day: 20,
        offer: sim.PeaceOffer.whitePeace,
        kind: sim.PeaceProposalKind.ceasefireCounter,
        cededRegionIds: ['BBB-1'],
        cededToId: 'AAA',
        text: 'Мы согласны прекратить огонь и признать ваши права на регион.',
      ),
    );
    final controller = GameController(state);
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть предложение'));
    await tester.pumpAndSettle();

    expect(controller.state.pendingPeace, isNull);
    expect(controller.state.negotiations.single.aiInitiated, isTrue);
    expect(find.textContaining('Переговоры: BBB'), findsOneWidget);
    expect(find.text('ПРЕДЛОЖЕНИЕ ПРОТИВНИКА'), findsOneWidget);
    expect(find.textContaining('Вам переходит BBB-1'), findsOneWidget);
    expect(find.text('Принять условия'), findsOneWidget);

    await tester.tap(find.text('Принять условия'));
    await tester.pumpAndSettle();

    expect(controller.state.wars, isEmpty);
    expect(controller.state.regions['BBB-1']!.ownerId, 'AAA');
    expect(tester.takeException(), isNull);
  });

  testWidgets('мирный план посредника показывает бонус и принимается', (
    tester,
  ) async {
    final state = _world(
      pendingPeace: const sim.PendingPeace(
        warId: 'AAA|BBB|0',
        fromCountryId: 'BBB',
        day: 20,
        offer: sim.PeaceOffer.whitePeace,
        kind: sim.PeaceProposalKind.mediatorPlan,
        mediatorId: 'DDD',
        sweetener: 'trade',
        text: 'Посредник DDD предлагает план.',
      ),
    );
    final controller = GameController(state);
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть предложение'));
    await tester.pumpAndSettle();

    expect(find.text('Мирный план посредника'), findsOneWidget);
    expect(find.text('Бонус посредника'), findsOneWidget);
    expect(find.text('Торговое соглашение'), findsOneWidget);
    expect(find.text('посредник: DDD'), findsOneWidget);

    await tester.tap(find.text('Принять план'));
    await tester.pumpAndSettle();

    expect(controller.state.wars, isEmpty);
    expect(
      sim.hasTreaty(
        controller.state,
        'AAA',
        'DDD',
        sim.TreatyType.tradeAgreement,
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('отказ от плана посредника оставляет войну', (tester) async {
    final state = _world(
      pendingPeace: const sim.PendingPeace(
        warId: 'AAA|BBB|0',
        fromCountryId: 'BBB',
        day: 20,
        offer: sim.PeaceOffer.whitePeace,
        kind: sim.PeaceProposalKind.mediatorPlan,
        mediatorId: 'DDD',
        sweetener: 'aid',
        text: 'Посредник DDD предлагает план.',
      ),
    );
    final controller = GameController(state);
    await _pump(tester, controller);

    await tester.tap(find.text('Открыть предложение'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отклонить'));
    await tester.pumpAndSettle();

    expect(controller.state.pendingPeace, isNull);
    expect(controller.state.wars, hasLength(1));
    expect(sim.relationBetween(controller.state, 'AAA', 'DDD'), -5);
    expect(tester.takeException(), isNull);
  });
}
