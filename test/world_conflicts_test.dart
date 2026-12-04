import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id, {required String name}) {
  return sim.CountryState(
    id: id,
    name: name,
    population: 50,
    gdp: id == 'AAA' ? 5000 : 300,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 1000,
    treasury: 100,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
}

sim.RegionState _region(
  String id, {
  required String countryId,
  required String name,
  List<String> neighbors = const [],
  double troops = 0,
  String occupierId = '',
}) {
  return sim.RegionState(
    id: id,
    name: name,
    countryId: countryId,
    ownerId: countryId,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
    population: 20,
    gdp: 500,
    unrest: 0,
    fortification: 0,
  );
}

sim.WorldState _world() {
  final war = sim.War(
    id: 'AAA|BBB|2',
    attackerId: 'AAA',
    defenderId: 'BBB',
    startDay: 2,
    attackerVictories: 1,
    defenderVictories: 1,
    attackerLosses: 12.5,
    defenderLosses: 30,
    attackerCaptures: 1,
    defenderCaptures: 0,
    battles: const [
      sim.WarBattle(
        day: 7,
        regionId: 'BBB-1',
        regionName: 'Штат Б',
        attackerId: 'AAA',
        defenderId: 'BBB',
        success: true,
        attackerLoss: 2.5,
        defenderLoss: 10,
        attackerWasWarAttacker: true,
      ),
    ],
  );

  return sim.WorldState(
    seed: 42,
    day: 12,
    playerCountryId: 'CCC',
    countries: {
      'AAA': _country('AAA', name: 'Атлантия'),
      'BBB': _country('BBB', name: 'Бореалия'),
      'CCC': _country('CCC', name: 'Центрия'),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        countryId: 'AAA',
        name: 'Запад Атлантии',
        neighbors: ['BBB-1'],
        troops: 50,
      ),
      'BBB-1': _region(
        'BBB-1',
        countryId: 'BBB',
        name: 'Штат Б',
        neighbors: ['AAA-1'],
        troops: 10,
        occupierId: 'AAA',
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
}

void main() {
  testWidgets('вкладка конфликтов показывает детали войны', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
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
          body: WarSheet(controller: controller, mapEnabled: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Мировые конфликты'));
    await tester.pumpAndSettle();

    expect(find.text('Атлантия'), findsWidgets);
    expect(find.text('Бореалия'), findsWidgets);
    expect(find.textContaining('Нападавший'), findsOneWidget);

    await tester.tap(find.text('Подробнее'));
    await tester.pumpAndSettle();

    expect(find.text('Детали конфликта'), findsOneWidget);
    expect(find.text('Нападавшая сторона'), findsOneWidget);
    expect(find.text('Обороняющаяся сторона'), findsOneWidget);
    expect(find.text('Захваченные территории'), findsOneWidget);
    expect(find.text('Последние бои'), findsOneWidget);
    expect(find.textContaining('заняла Штат Б'), findsOneWidget);
    expect(find.text('Вступить в войну'), findsOneWidget);
    expect(find.text('Показать на карте'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Вступить в войну'));
    await tester.pumpAndSettle();
    expect(find.text('За Атлантия'), findsOneWidget);
    expect(find.text('За Бореалия'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Детали конфликта'), findsNothing);
  });
}
