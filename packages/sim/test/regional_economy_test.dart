import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 1000,
  double population = 100,
  double army = 100,
  bool sovereign = true,
  String continent = 'Europe',
}) {
  return CountryState(
    id: id,
    name: id,
    continent: continent,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: gdp * 0.05,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.02,
    army: army,
    sovereign: sovereign,
  );
}

RegionState _region(
  String id, {
  required String country,
  required double gdp,
  required double population,
  List<String> neighbors = const [],
  bool isCoastal = false,
  bool isPort = false,
  double mapX = 0.5,
  double mapY = 0.5,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: 0,
    population: population,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
    isCoastal: isCoastal,
    isPort: isPort,
    mapX: mapX,
    mapY: mapY,
  );
}

WorldState _world() {
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {'AAA': _country('AAA'), 'BBB': _country('BBB', gdp: 500)},
    regions: {
      'AAA-1': _region('AAA-1', country: 'AAA', gdp: 1000, population: 100),
      'BBB-1': _region('BBB-1', country: 'BBB', gdp: 500, population: 50),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

void main() {
  test('ВВП регионов растёт вместе с ВВП страны', () {
    final state = _world();
    final next = advanceDay(state).state;
    final player = next.player;
    final region = next.regions['AAA-1']!;

    expect(region.gdp, closeTo(player.gdp, 0.001));
    expect(region.gdp, greaterThan(state.regions['AAA-1']!.gdp));
    expect(player.gdp, greaterThan(state.player.gdp));
  });

  test('событие с изменением ВВП масштабирует регионы', () {
    final state = _world();
    final event = eventById('oil_price_jump')!;
    final choice = event.choices[1];
    final next = applyEventChoice(state, 'AAA', choice, '');
    final region = next.regions['AAA-1']!;

    expect(region.gdp, closeTo(next.player.gdp, 0.001));
    expect(region.gdp, lessThan(state.regions['AAA-1']!.gdp));
  });

  test('потерявшая все регионы страна помечается и выпадает из войн', () {
    final state = _world();
    final war = War.start(attackerId: 'BBB', defenderId: 'AAA', startDay: 0);
    final withoutB = state.copyWith(
      regions: {'AAA-1': state.regions['AAA-1']!},
      wars: [war],
    );

    final next = markCollapsedCountries(withoutB);

    expect(next.countries['BBB']!.collapsed, isTrue);
    expect(next.wars, isEmpty);
    expect(buildWorldRanking(next).scoreOf('BBB'), isNull);
  });

  test('ИИ может провести морскую высадку в войне с игроком', () {
    final state = _world().copyWith(
      countries: {
        'AAA': _country('AAA', continent: 'Europe'),
        'BBB': _country('BBB', gdp: 500, continent: 'Europe'),
      },
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          gdp: 1000,
          population: 100,
          isCoastal: true,
          isPort: true,
          mapX: 0.10,
          mapY: 0.40,
        ).copyWith(troops: 1),
        'BBB-1': _region(
          'BBB-1',
          country: 'BBB',
          gdp: 500,
          population: 50,
          isCoastal: true,
          isPort: true,
          mapX: 0.12,
          mapY: 0.41,
        ).copyWith(troops: 50),
      },
      wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
    );

    final next = advanceAi(state);
    expect(
      next.movements.where((movement) => movement.attackOnArrival),
      isNotEmpty,
    );

    var resolved = next;
    for (var day = 0; day < 10 && resolved.movements.isNotEmpty; day += 1) {
      resolved = advanceArmyMovements(resolved);
      resolved = resolveNavalLandings(resolved);
    }
    expect(resolved.wars.first.battles, isNotEmpty);
  });

  test('5 лет сохраняют инварианты экономики и армии', () {
    var state = _world();
    for (var day = 0; day < 1825; day += 1) {
      state = advanceDay(state).state;
    }

    final active = activeCountryIds(state);
    for (final id in active) {
      final country = state.countries[id]!;
      var regionGdp = 0.0;
      var deployed = 0.0;
      for (final region in state.regions.values) {
        if (region.ownerId == id) regionGdp += region.gdp;
        if (region.controllerId == id) deployed += region.troops;
      }
      expect(country.gdp.isFinite, isTrue);
      expect(regionGdp, closeTo(country.gdp, country.gdp * 0.01 + 0.01));
      expect(deployed, lessThanOrEqualTo(country.army + 0.001));
      expect(country.collapsed, isFalse);
    }
  });

  test('несуверенная территория не может объявить войну', () {
    final state = _world();
    final withTerritory = state.copyWith(
      countries: {
        ...state.countries,
        'GIB': _country('GIB', gdp: 10, population: 1, sovereign: false),
      },
      regions: {
        ...state.regions,
        'GIB-1': _region('GIB-1', country: 'GIB', gdp: 10, population: 1),
      },
    );

    expect(
      warDeclarationBlockBetween(withTerritory, 'GIB', 'AAA'),
      contains('Несуверенная'),
    );
  });

  test('укрепления строятся за казну и ограничены максимумом', () {
    final state = _world();
    final first = buildFortification(state, 'AAA-1');
    expect(first.ok, isTrue);
    expect(first.state.regions['AAA-1']!.fortification, 2);
    expect(first.state.player.treasury, lessThan(state.player.treasury));

    final maxed = buildFortification(
      first.state.copyWith(
        regions: {
          ...first.state.regions,
          'AAA-1': first.state.regions['AAA-1']!.copyWith(
            fortification: maxFortification,
          ),
        },
      ),
      'AAA-1',
    );
    expect(maxed.ok, isFalse);
  });

  test('гарнизоны не превышают общую армию страны', () {
    final state = _world();
    final overdeployed = state.copyWith(
      countries: {
        ...state.countries,
        'AAA': state.countries['AAA']!.copyWith(army: 10),
      },
      regions: {
        ...state.regions,
        'AAA-1': state.regions['AAA-1']!.copyWith(troops: 50),
      },
    );

    final next = normalizeArmyDeployment(overdeployed, 'AAA');

    expect(next.regions['AAA-1']!.troops, closeTo(10, 0.001));
    expect(armyReserve(next, 'AAA'), closeTo(0, 0.001));
  });

  test('население страны и регионов растёт вместе', () {
    final state = _world();
    final next = advanceDay(state).state;

    expect(next.player.population, greaterThan(state.player.population));
    expect(
      next.regions['AAA-1']!.population,
      closeTo(next.player.population, 0.001),
    );
  });

  test('недовольство зависит от социальной политики и стабильности', () {
    final calm = _world().copyWith(
      countries: {
        'AAA': _country('AAA').copyWith(socialShare: 0.15, stability: 70),
        'BBB': _country('BBB', gdp: 500),
      },
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          gdp: 1000,
          population: 100,
        ).copyWith(unrest: 20),
        'BBB-1': _region('BBB-1', country: 'BBB', gdp: 500, population: 50),
      },
    );
    final tense = calm.copyWith(
      countries: {
        ...calm.countries,
        'AAA': calm.countries['AAA']!.copyWith(
          socialShare: 0.05,
          stability: 30,
        ),
      },
    );

    expect(advanceRegionalUnrest(calm).regions['AAA-1']!.unrest, lessThan(20));
    expect(
      advanceRegionalUnrest(tense).regions['AAA-1']!.unrest,
      greaterThan(20),
    );
    expect(regionalUnrestPenalty(calm, 'AAA'), lessThan(0));
  });

  test('инвестиции повышают развитие региона', () {
    final state = _world();
    final next = investInRegion(state, 'AAA-1');

    expect(next.ok, isTrue);
    expect(next.state.regions['AAA-1']!.development, 55);
    expect(next.state.player.treasury, lessThan(state.player.treasury));
  });

  test('развитый регион получает большую долю ВВП', () {
    final base = _world();
    final state = base.copyWith(
      countries: {
        'AAA': _country('AAA', gdp: 1000, army: 100),
        'BBB': _country('BBB', gdp: 500),
      },
      regions: {
        'AAA-1': _region(
          'AAA-1',
          country: 'AAA',
          gdp: 500,
          population: 50,
        ).copyWith(development: 10),
        'AAA-2': _region(
          'AAA-2',
          country: 'AAA',
          gdp: 500,
          population: 50,
        ).copyWith(development: 90),
        'BBB-1': _region('BBB-1', country: 'BBB', gdp: 500, population: 50),
      },
    );

    final next = advanceDay(state).state;

    expect(next.regions['AAA-2']!.gdp, greaterThan(next.regions['AAA-1']!.gdp));
    expect(
      next.regions['AAA-1']!.gdp + next.regions['AAA-2']!.gdp,
      closeTo(next.countries['AAA']!.gdp, 0.001),
    );
  });

  test('политика влияет на легитимность и доходы', () {
    final stable = _country(
      'AAA',
    ).copyWith(stability: 75, taxRate: 0.35, socialShare: 0.15, legitimacy: 70);
    final tense = _country(
      'AAA',
    ).copyWith(stability: 30, taxRate: 0.40, socialShare: 0.05, legitimacy: 40);

    final stableResult = applyCountryDay(
      stable,
      EconomyConfig.defaults,
      day: 1,
    );
    final tenseResult = applyCountryDay(tense, EconomyConfig.defaults, day: 1);

    expect(
      stableResult.country.legitimacy,
      greaterThan(tenseResult.country.legitimacy),
    );
    expect(
      stableResult.summary.revenue,
      greaterThan(tenseResult.summary.revenue),
    );
  });

  test('политические действия меняют элиты и коррупцию', () {
    final state = _world();
    final bribe = performPoliticalAction(state, PoliticalAction.elitePatronage);
    expect(bribe.ok, isTrue);
    expect(
      bribe.state.player.eliteSupport,
      greaterThan(state.player.eliteSupport),
    );
    expect(bribe.state.player.corruption, greaterThan(state.player.corruption));

    final purge = performPoliticalAction(state, PoliticalAction.antiCorruption);
    expect(purge.state.player.corruption, lessThan(state.player.corruption));
    expect(
      purge.state.player.eliteSupport,
      lessThan(state.player.eliteSupport),
    );
  });

  test('демократия проводит выборы раз в 365 дней', () {
    final state = _world().copyWith(
      day: 365,
      countries: {
        'AAA': _country('AAA').copyWith(
          government: GovernmentType.democracy,
          lastElectionDay: 0,
          legitimacy: 70,
          eliteSupport: 70,
        ),
        'BBB': _country('BBB', gdp: 500),
      },
    );
    final next = advanceInternalPolitics(state);

    expect(next.countries['AAA']!.lastElectionDay, 365);
    expect(
      next.news.any(
        (item) => item.title == 'Выборы' || item.title == 'Смена власти',
      ),
      isTrue,
    );
  });

  test('ресурсы повышают выгоду торговли и усиливают санкции', () {
    expect(resourceExports('SAU'), contains(ResourceKind.energy));
    expect(resourceImports('DEU'), contains(ResourceKind.energy));
    expect(
      resourceComplementarity('SAU', 'DEU'),
      greaterThan(resourceComplementarity('DEU', 'FRA')),
    );
    expect(resourceSanctionMultiplier(_world(), 'SAU', 'DEU'), greaterThan(1));
  });

  test('коррупция снижает доходы', () {
    final clean = _country('AAA').copyWith(corruption: 5);
    final corrupt = _country('AAA').copyWith(corruption: 80);

    final cleanResult = applyCountryDay(clean, EconomyConfig.defaults, day: 1);
    final corruptResult = applyCountryDay(
      corrupt,
      EconomyConfig.defaults,
      day: 1,
    );

    expect(
      cleanResult.summary.revenue,
      greaterThan(corruptResult.summary.revenue),
    );
    expect(
      corruptResult.country.corruption,
      greaterThan(cleanResult.country.corruption),
    );
  });

  test('расходы на науку ускоряют технологии', () {
    final low = _country('AAA').copyWith(researchShare: 0.002);
    final high = _country('BBB').copyWith(researchShare: 0.03);

    final lowResult = applyCountryDay(low, EconomyConfig.defaults, day: 1);
    final highResult = applyCountryDay(high, EconomyConfig.defaults, day: 1);

    expect(highResult.country.tech, greaterThan(lowResult.country.tech));
    expect(
      highResult.summary.spending,
      greaterThan(lowResult.summary.spending),
    );
  });

  test('накопленная инфраструктура ускоряет рост', () {
    final low = _country('AAA').copyWith(infrastructure: 20);
    final high = _country('BBB').copyWith(infrastructure: 80);

    final lowResult = applyCountryDay(low, EconomyConfig.defaults, day: 1);
    final highResult = applyCountryDay(high, EconomyConfig.defaults, day: 1);

    expect(
      highResult.summary.growthAnnual,
      greaterThan(lowResult.summary.growthAnnual),
    );
  });

  test('армия не растёт автоматически выше мирного лимита', () {
    final country = _country('AAA', gdp: 1000, population: 1000, army: 2190);
    final result = applyCountryDay(country, EconomyConfig.defaults, day: 1);

    expect(
      result.country.army,
      lessThanOrEqualTo(country.population * peacetimeArmyShare * 1000 + 0.01),
    );
  });
}
