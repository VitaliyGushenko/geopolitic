import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/game/diplomacy_desk_sheet.dart';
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

sim.RegionState region(String id, String owner) => sim.RegionState(
  id: id,
  name: id,
  countryId: owner,
  ownerId: owner,
  troops: 10,
  population: 10,
  gdp: 100,
  unrest: 0,
  fortification: 0,
);

void main() {
  testWidgets('дипломатический стол ищет и открывает страну', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = sim.WorldState(
      seed: 42,
      day: 1,
      playerCountryId: 'AAA',
      countries: {
        'AAA': country('AAA'),
        'BBB': country('BBB'),
        'CCC': country('CCC'),
      },
      regions: {
        'AAA-1': region('AAA-1', 'AAA'),
        'BBB-1': region('BBB-1', 'BBB'),
        'CCC-1': region('CCC-1', 'CCC'),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      relations: {
        sim.relationKey('AAA', 'BBB'): 40,
        sim.relationKey('AAA', 'CCC'): -40,
      },
    );
    final controller = GameController(state);
    String? opened;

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
          body: DiplomacyDeskSheet(
            controller: controller,
            onOpenCountry: (id) => opened = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Дипломатический стол'), findsOneWidget);
    expect(find.text('BBB'), findsWidgets);
    expect(find.text('CCC'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'CCC');
    await tester.pumpAndSettle();
    expect(find.text('CCC'), findsWidgets);
    expect(find.text('BBB'), findsNothing);

    await tester.tap(find.text('CCC').last);
    await tester.pumpAndSettle();
    expect(opened, 'CCC');
    expect(tester.takeException(), isNull);
  });

  testWidgets('дипломатический стол показывает санкции против игрока', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = sim.WorldState(
      seed: 42,
      day: 1,
      playerCountryId: 'AAA',
      countries: {
        'AAA': country('AAA'),
        'BBB': country('BBB'),
        'CCC': country('CCC'),
        'DDD': country('DDD'),
      },
      regions: {
        'AAA-1': region('AAA-1', 'AAA'),
        'BBB-1': region('BBB-1', 'BBB'),
        'CCC-1': region('CCC-1', 'CCC'),
        'DDD-1': region('DDD-1', 'DDD'),
      },
      news: const [],
      config: sim.EconomyConfig.defaults,
      sanctions: const [
        sim.Sanction(
          senderId: 'BBB',
          targetId: 'AAA',
          startDay: 0,
          expiresDay: 100,
          severity: 2,
        ),
        sim.Sanction(
          senderId: 'CCC',
          targetId: 'AAA',
          startDay: 0,
          expiresDay: 100,
          severity: 1,
        ),
      ],
    );
    final controller = GameController(state);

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
        home: Scaffold(body: DiplomacyDeskSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Против меня: 2'), findsOneWidget);
    await tester.tap(find.text('Против меня: 2'));
    await tester.pumpAndSettle();

    expect(find.text('BBB'), findsWidgets);
    expect(find.text('CCC'), findsWidgets);
    expect(find.text('DDD'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
