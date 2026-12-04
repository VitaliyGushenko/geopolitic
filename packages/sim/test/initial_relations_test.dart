import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(String id, String continent) {
  return CountryState(
    id: id,
    name: id,
    continent: continent,
    population: 50,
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
    manpower: 0.5,
    army: 100,
  );
}

WorldState _world() {
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'USA',
    countries: {
      'USA': _country('USA', 'North America'),
      'GBR': _country('GBR', 'Europe'),
      'RUS': _country('RUS', 'Europe'),
      'BRA': _country('BRA', 'South America'),
      'CHL': _country('CHL', 'South America'),
    },
    regions: const {},
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

void main() {
  test('стартовые отношения отражают союзы и соперничества', () {
    expect(initialRelationFor('USA', 'GBR', 'North America', 'Europe'), 75);
    expect(initialRelationFor('USA', 'RUS', 'North America', 'Europe'), -65);
    expect(initialRelationFor('DEU', 'FRA', 'Europe', 'Europe'), 62);
    expect(
      initialRelationFor('BRA', 'CHL', 'South America', 'South America'),
      greaterThan(0),
    );
  });

  test('базовые отношения не равны нулю у реальных стран', () {
    final state = _world();

    expect(relationBetween(state, 'USA', 'GBR'), 75);
    expect(relationBetween(state, 'USA', 'RUS'), -65);
    expect(relationBetween(state, 'BRA', 'CHL'), greaterThan(0));
  });

  test('изменение отношений сохраняется поверх базового значения', () {
    final state = _world();
    final result = improveRelations(state, 'GBR');

    expect(result.ok, isTrue);
    expect(result.state.relations[relationKey('USA', 'GBR')], 83);
    expect(relationBetween(result.state, 'USA', 'GBR'), 83);
  });

  test('для стран без континента сохраняется старое поведение', () {
    final state = WorldState(
      seed: 1,
      day: 0,
      playerCountryId: 'AAA',
      countries: {'AAA': _country('AAA', ''), 'BBB': _country('BBB', '')},
      regions: const {},
      news: const [],
      config: EconomyConfig.defaults,
      influence: 10,
    );

    expect(relationBetween(state, 'AAA', 'BBB'), 0);
  });
}
