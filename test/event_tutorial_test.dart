import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/events/event_dialog.dart';
import 'package:geopolitica/features/tutorial/tutorial_dialog.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

sim.CountryState eventCountry() {
  return const sim.CountryState(
    id: 'AAA',
    name: 'Тестландия',
    population: 40,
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
    manpower: 0.2,
    army: 100,
  );
}

void main() {
  testWidgets('событие показывает варианты и применяет выбор', (tester) async {
    final controller = GameController(
      sim.WorldState(
        seed: 42,
        day: 0,
        playerCountryId: 'AAA',
        countries: {'AAA': eventCountry()},
        regions: const {},
        news: const [],
        config: sim.EconomyConfig.defaults,
        pendingEvent: const sim.PendingEvent(eventId: 'oil_price_jump', day: 0),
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
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPendingEventDialog(context, controller),
              child: const Text('Открыть событие'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть событие'));
    await tester.pumpAndSettle();
    expect(find.text('Скачок цен на нефть'), findsOneWidget);

    await tester.tap(find.text('Субсидировать топливо'));
    await tester.pumpAndSettle();

    expect(controller.state.pendingEvent, isNull);
    expect(controller.state.news.first.title, 'Скачок цен на нефть');
    expect(tester.takeException(), isNull);
  });

  testWidgets('туториал проходится до конца', (tester) async {
    var finished = false;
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
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (context) =>
                    TutorialDialog(onFinish: () => finished = true),
              ),
              child: const Text('Открыть туториал'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть туториал'));
    await tester.pumpAndSettle();
    expect(find.text('1. Карта и шапка'), findsOneWidget);

    for (var step = 0; step < 5; step += 1) {
      await tester.tap(find.text('Далее'));
      await tester.pumpAndSettle();
    }
    expect(find.text('6. Цель и финал'), findsOneWidget);
    expect(find.text('Начать'), findsOneWidget);

    await tester.tap(find.text('Начать'));
    await tester.pumpAndSettle();

    expect(finished, isTrue);
    expect(find.text('6. Цель и финал'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
