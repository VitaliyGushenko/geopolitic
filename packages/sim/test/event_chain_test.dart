import 'dart:convert';

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(String id, {double gdp = 1000, double corruption = 50}) {
  return CountryState(
    id: id,
    name: id,
    continent: 'Europe',
    population: 50,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: 20,
    stability: 60,
    corruption: corruption,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
}

WorldState world() {
  final a = country('AAA');
  final b = country('BBB', gdp: 500);
  return WorldState(
    seed: 42,
    day: 10,
    playerCountryId: 'AAA',
    countries: {'AAA': a, 'BBB': b},
    regions: {
      'AAA-1': RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: 50,
        gdp: 1000,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        population: 50,
        gdp: 500,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
  );
}

void main() {
  test('описания цепочек согласованы', () {
    final ids = <String>{};
    for (final chain in eventChains) {
      expect(ids.add(chain.id), isTrue, reason: 'Дубликат ${chain.id}');
      expect(chain.stages, isNotEmpty);
      for (var index = 0; index < chain.stages.length; index += 1) {
        final stage = chain.stages[index];
        expect(
          stage.nextByChoice,
          hasLength(stage.event.choices.length),
          reason: '${stage.event.id}: ветки не совпадают с выборами',
        );
        for (final next in stage.nextByChoice) {
          if (next != null) {
            expect(next, inInclusiveRange(0, chain.stages.length - 1));
          }
        }
      }
    }
  });

  test('игрок начинает цепочку и получает первый этап', () {
    final chain = chainById('corruption_scandal')!;
    final state = startEventChain(world(), chain, 'AAA');

    expect(state.eventChains, hasLength(1));
    expect(state.eventChains.first.chainId, chain.id);
    expect(state.pendingEvent, isNotNull);
    expect(state.pendingEvent!.chainId, chain.id);
    expect(state.pendingEvent!.stageIndex, 0);
    expect(state.pendingEvent!.eventId, chain.stages.first.event.id);
    expect(state.news.any((item) => item.title.contains(chain.title)), isTrue);
  });

  test('выбор игрока переводит цепочку на следующий этап', () {
    final chain = chainById('corruption_scandal')!;
    var state = startEventChain(world(), chain, 'AAA');
    state = resolveEvent(state, 0);

    expect(state.pendingEvent, isNull);
    expect(state.eventChains, hasLength(1));
    expect(state.eventChains.first.stageIndex, 1);
    expect(state.eventChains.first.flags, contains('investigation'));
    expect(
      state.eventChains.first.nextDay,
      state.day + chain.stages[1].delayDays,
    );
  });

  test('следующий этап приходит после задержки', () {
    final chain = chainById('corruption_scandal')!;
    var state = startEventChain(world(), chain, 'AAA');
    state = resolveEvent(state, 0);
    final due = state.eventChains.first.nextDay;
    state = advanceEventChains(state.copyWith(day: due));

    expect(state.pendingEvent, isNotNull);
    expect(state.pendingEvent!.chainId, chain.id);
    expect(state.pendingEvent!.stageIndex, 1);
  });

  test('финальный выбор завершает цепочку', () {
    final chain = chainById('corruption_scandal')!;
    var state = startEventChain(world(), chain, 'AAA');
    for (var stage = 0; stage < chain.stages.length; stage += 1) {
      state = resolveEvent(state, 0);
      if (state.eventChains.isEmpty) break;
      state = advanceEventChains(
        state.copyWith(day: state.eventChains.first.nextDay),
      );
    }

    expect(state.eventChains, isEmpty);
    expect(state.pendingEvent, isNull);
  });

  test('ИИ проходит цепочку сам и оставляет новость', () {
    final chain = chainById('corruption_scandal')!;
    var state = startEventChain(world(), chain, 'BBB');
    state = advanceEventChains(state.copyWith(day: 10));

    expect(state.pendingEvent, isNull);
    expect(state.eventChains, hasLength(1));
    expect(state.eventChains.first.stageIndex, 1);
    expect(state.news.any((item) => item.title.contains(chain.title)), isTrue);
  });

  test('цепочка и этап переживают сохранение', () {
    final chain = chainById('energy_crisis')!;
    final state = startEventChain(world(), chain, 'AAA');
    final decoded = SaveCodec.decode(
      jsonDecode(jsonEncode(SaveCodec.encode(state))) as Map<String, dynamic>,
    );

    expect(decoded.eventChains, hasLength(1));
    expect(decoded.eventChains.first.chainId, chain.id);
    expect(decoded.pendingEvent!.chainId, chain.id);
    expect(decoded.pendingEvent!.stageIndex, 0);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('365 дней не оставляют битых или зависших цепочек', () {
    var state = world();
    for (var day = 0; day < 365; day += 1) {
      state = advanceDay(state).state;
      expect(state.eventChains.length, lessThanOrEqualTo(8));
      for (final item in state.eventChains) {
        final chain = chainById(item.chainId);
        expect(chain, isNotNull);
        expect(item.stageIndex, inInclusiveRange(0, chain!.stages.length - 1));
        expect(item.countryId, anyOf('AAA', 'BBB'));
      }
      if (state.pendingEvent?.chainId != null) {
        expect(chainById(state.pendingEvent!.chainId!), isNotNull);
      }
    }
  });
}
