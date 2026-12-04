import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/war_sheet.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState _country(String id, {String? name}) {
  return sim.CountryState(
    id: id,
    name: name ?? id,
    continent: 'Europe',
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 30,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
}

sim.WorldState _world() {
  return sim.WorldState(
    seed: 42,
    day: 10,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', name: 'Атлантия'),
      'BBB': _country('BBB', name: 'Бореалия'),
      'CCC': _country('CCC', name: 'Центрия'),
    },
    regions: const {},
    news: const [],
    config: sim.EconomyConfig.defaults,
    influence: 10,
    alliances: const [
      sim.Alliance(
        id: 'AL-1',
        name: 'Тестовый союз',
        type: sim.AllianceType.military,
        members: ['BBB', 'CCC'],
        founderId: 'BBB',
        createdDay: 0,
      ),
    ],
  );
}

void main() {
  testWidgets('вкладка союзов открывает карточку и детали', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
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

    await tester.tap(find.text('Союзы'));
    await tester.pumpAndSettle();

    expect(find.text('Тестовый союз'), findsOneWidget);
    expect(find.textContaining('Военный союз'), findsOneWidget);

    await tester.tap(find.text('Тестовый союз'));
    await tester.pumpAndSettle();

    expect(find.text('Участники'), findsWidgets);
    expect(find.text('Подать заявку'), findsOneWidget);
    expect(find.text('На карте'), findsOneWidget);

    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();

    expect(find.text('Создать союз'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
