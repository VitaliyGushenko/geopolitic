import 'dart:convert';

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(String id, {double gdp = 1000, double population = 50}) {
  return CountryState(
    id: id,
    name: id,
    continent: 'Europe',
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: 20,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
    army: 100,
  );
}

WorldState world() {
  final a = country('AAA', gdp: 1200, population: 60);
  final b = country('BBB', gdp: 300, population: 20);
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {'AAA': a, 'BBB': b},
    regions: {
      'AAA-1': RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: a.population,
        gdp: a.gdp,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        population: b.population,
        gdp: b.gdp,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

WorldState run(WorldState state, int days) {
  var next = state;
  for (var day = 0; day < days; day += 1) {
    next = advanceDay(next).state;
  }
  return next;
}

void main() {
  test('день записывает точку истории мира', () {
    final state = run(world(), 30);

    expect(state.worldHistory, hasLength(30));
    final last = state.worldHistory.last;
    expect(last.day, 30);
    expect(last.worldGdp, greaterThan(0));
    expect(last.averageStability, inInclusiveRange(0, 100));
    expect(last.wars, greaterThanOrEqualTo(0));
    expect(last.alliances, greaterThanOrEqualTo(0));
    expect(last.sanctions, greaterThanOrEqualTo(0));
    expect(last.crises, greaterThanOrEqualTo(0));
    expect(last.embargoes, greaterThanOrEqualTo(0));
    expect(last.playerShare, inInclusiveRange(0, 1));
    expect(
      last.playerShare,
      closeTo(last.playerGdp / last.worldGdp, 1e-9),
    );
  });

  test('старая история прореживается до недель, свежая остаётся дневной', () {
    final state = run(world(), 1830);

    expect(state.worldHistory.length, lessThan(800));
    expect(state.worldHistory.length, greaterThan(365));
    expect(state.worldHistory.last.day, 1830);
    expect(state.worldHistory.first.day % 7, 0);
    expect(
      state.worldHistory.where((point) => point.day > 1830 - 365).length,
      greaterThanOrEqualTo(360),
    );
  });

  test('история мира переживает сохранение', () {
    final state = run(world(), 12);
    final decoded = SaveCodec.decode(
      jsonDecode(jsonEncode(SaveCodec.encode(state))) as Map<String, dynamic>,
    );

    expect(decoded.worldHistory, hasLength(12));
    expect(decoded.worldHistory.last.day, 12);
    expect(decoded.worldHistory.last.playerShare, closeTo(
      state.worldHistory.last.playerShare,
      1e-9,
    ));
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('старый сейв без истории мира загружается с пустым списком', () {
    final json = SaveCodec.encode(run(world(), 3));
    json['schemaVersion'] = 17;
    json.remove('worldHistory');

    final decoded = SaveCodec.decode(json);

    expect(decoded.worldHistory, isEmpty);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });
}
