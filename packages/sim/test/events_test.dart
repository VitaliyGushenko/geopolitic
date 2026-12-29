import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState eventCountry(
  String id, {
  double gdp = 1000,
  double treasury = 20,
  double stability = 60,
}) {
  return CountryState(
    id: id,
    name: id,
    population: 40,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: stability,
    infrastructure: 50,
    tech: 5,
    manpower: 0.2,
    army: 100,
  );
}

WorldState eventWorld({
  int seed = 42,
  int day = 0,
  double stability = 60,
  double treasury = 20,
  PendingEvent? pendingEvent,
  List<String> recentEvents = const [],
  bool tutorialDone = true,
}) {
  return WorldState(
    seed: seed,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': eventCountry('AAA', stability: stability, treasury: treasury),
      'BBB': eventCountry('BBB', gdp: 500, stability: stability),
    },
    regions: {
      'AAA-1': RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        neighbors: ['BBB-1'],
        troops: 50,
        population: 40,
        gdp: 1000,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        neighbors: ['AAA-1'],
        troops: 50,
        population: 40,
        gdp: 500,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    pendingEvent: pendingEvent,
    recentEvents: recentEvents,
    tutorialDone: tutorialDone,
  );
}

void main() {
  test('в наборе 80+ событий с 2–3 выборами и уникальными id', () {
    final allEvents = [
      ...gameEvents,
      for (final chain in eventChains)
        for (final stage in chain.stages) stage.event,
    ];
    expect(allEvents.length, greaterThanOrEqualTo(80));
    final ids = allEvents.map((event) => event.id).toSet();
    expect(ids, hasLength(allEvents.length));
    for (final event in allEvents) {
      expect(event.choices.length, inInclusiveRange(2, 3));
      for (final choice in event.choices) {
        expect(choice.label, isNotEmpty);
        expect(choice.description, isNotEmpty);
      }
    }
  });

  test('контекстные события уважают цель и форму правления', () {
    final trade = eventWorld(day: 60)
        .copyWith(ambition: NationalAmbition.tradePower);
    expect(
      eligibleEvents(trade, 'AAA').map((event) => event.id),
      contains('ambition_trade_route'),
    );

    final monarchy = eventWorld(day: 130);
    final democracy = monarchy.copyWith(
      countries: {
        ...monarchy.countries,
        'AAA': monarchy.player.copyWith(government: GovernmentType.democracy),
      },
    );
    expect(
      eligibleEvents(democracy, 'AAA').map((event) => event.id),
      contains('election_campaign'),
    );
    expect(
      eligibleEvents(monarchy, 'AAA').map((event) => event.id),
      isNot(contains('election_campaign')),
    );
  });

  test('условные события не выпадают, когда условия не выполнены', () {
    final peace = eventWorld();
    final eligible = eligibleEvents(peace, 'AAA');

    expect(eligible.any((event) => event.requiresWar), isFalse);
    expect(eligible.any((event) => event.id == 'protests'), isFalse);
  });

  test('событие для игрока появляется и сохраняется в ожидании', () {
    var state = eventWorld(day: 2);
    for (var step = 0; step < 300 && state.pendingEvent == null; step += 1) {
      state = advanceDay(state).state;
    }

    expect(state.pendingEvent, isNotNull);
    expect(
      state.news.any(
        (item) =>
            item.title.startsWith('Событие:') ||
            item.title.startsWith('Цепочка:'),
      ),
      isTrue,
    );
  });

  test('выбор события применяет эффекты и закрывает событие', () {
    final state = eventWorld(
      pendingEvent: const PendingEvent(eventId: 'oil_price_jump', day: 0),
    );
    final event = eventById('oil_price_jump')!;
    final result = resolveEvent(state, 0);
    final player = result.player;

    expect(result.pendingEvent, isNull);
    expect(result.recentEvents, contains('AAA|oil_price_jump'));
    expect(result.news.first.title, event.title);
    expect(player.treasury, lessThan(state.player.treasury));
    expect(player.stability, greaterThan(state.player.stability));
  });

  test('автоматическое разрешение выбирает первый вариант', () {
    final state = eventWorld(
      pendingEvent: const PendingEvent(eventId: 'protests', day: 0),
    );
    final result = autoResolvePendingEvent(state);

    expect(result.pendingEvent, isNull);
    expect(result.news.first.title, 'Протесты');
  });

  test('варианты события дают разные суммы казны', () {
    final state = eventWorld(treasury: 100);
    final country = state.player;
    final flood = eventById('flood')!;
    final emergency = eventTreasuryDelta(country, flood.choices[0].effects);
    final gradual = eventTreasuryDelta(country, flood.choices[1].effects);

    expect(emergency, lessThan(gradual));
    expect(emergency, isNot(equals(gradual)));
  });

  test('крупный эффект события ограничен пятью днями доходов', () {
    final state = eventWorld(treasury: 100);
    final country = state.player;
    final delta = eventTreasuryDelta(
      country,
      const EventEffects(treasuryShare: -0.5),
    );
    final dailyRevenue =
        country.gdp *
        country.taxRate /
        365 *
        (0.7 + 0.3 * country.stability / 100);
    final cap = dailyRevenue * 5 > country.gdp * 0.0025
        ? dailyRevenue * 5
        : country.gdp * 0.0025;

    expect(delta, lessThan(0));
    expect(delta, closeTo(-cap, 0.0001));
  });

  test('эффекты не уводят экономику в минус и NaN', () {
    final state = eventWorld(treasury: 0);
    final choice = gameEvents.first.choices.first;
    final result = applyEventChoice(state, 'AAA', choice, 'BBB');

    expect(result.player.treasury, greaterThanOrEqualTo(0));
    expect(result.player.gdp, greaterThan(0));
    expect(result.player.gdp.isFinite, isTrue);
    expect(result.player.debt, greaterThanOrEqualTo(0));
    expect(result.player.stability, inInclusiveRange(0, 100));
  });

  test('пять лет с событиями и ИИ без NaN и снежного кома', () {
    var state = eventWorld(day: 0);
    for (var day = 0; day < 1825; day += 1) {
      state = advanceDay(state).state;
    }

    expect(state.wars.length, lessThan(20));
    for (final country in state.countries.values) {
      expect(country.gdp.isFinite, isTrue);
      expect(country.gdp, greaterThan(0));
      expect(country.stability, inInclusiveRange(0, 100));
      expect(country.army.isFinite, isTrue);
    }
  });

  test('ожидающее событие, история и туториал сохраняются', () {
    final state = eventWorld(
      pendingEvent: const PendingEvent(
        eventId: 'cyberattack',
        day: 4,
        targetCountryId: 'BBB',
      ),
      recentEvents: const ['protests', 'flood'],
      tutorialDone: false,
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.pendingEvent?.eventId, 'cyberattack');
    expect(decoded.pendingEvent?.targetCountryId, 'BBB');
    expect(decoded.recentEvents, containsAll(['protests', 'flood']));
    expect(decoded.tutorialDone, isFalse);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('сохранение v6 мигрирует до текущей схемы', () {
    final json = SaveCodec.encode(eventWorld());
    json['schemaVersion'] = 6;
    json.remove('pendingEvent');
    json.remove('recentEvents');
    json.remove('tutorialDone');

    final decoded = SaveCodec.decode(json);

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.pendingEvent, isNull);
    expect(decoded.recentEvents, isEmpty);
    expect(decoded.tutorialDone, isTrue);
  });
}
