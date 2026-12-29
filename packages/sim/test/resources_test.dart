import 'dart:convert';

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double population = 50,
  double army = 50,
  String continent = 'Europe',
  double treasury = 20,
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
    treasury: treasury,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
    army: army,
  );
}

WorldState world({Map<String, CountryState>? countries}) {
  final all = <String, CountryState>{
    'DEU': country('DEU', gdp: 1000),
    'SAU': country('SAU', gdp: 800, army: 70),
    'NOR': country('NOR', gdp: 500, army: 30),
    'USA': country('USA', gdp: 2000, army: 200),
    'AUT': country('AUT', gdp: 400, army: 20),
    ...?countries,
  };
  return WorldState(
    seed: 7,
    day: 0,
    playerCountryId: 'DEU',
    countries: all,
    regions: {
      for (final entry in all.entries)
        '${entry.key}-1': RegionState(
          id: '${entry.key}-1',
          name: '${entry.key}-1',
          countryId: entry.key,
          ownerId: entry.key,
          population: entry.value.population,
          gdp: entry.value.gdp,
          unrest: 0,
          fortification: 0,
        ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

void main() {
  group('ресурсные потоки', () {
    test('экспортёр закрывает потребность сам, импортёр зависит от рынка', () {
      final state = world();

      expect(resourceExports('SAU'), contains(ResourceKind.energy));
      expect(resourceSupply(state, 'SAU', ResourceKind.energy), 1);
      expect(
        resourceSupply(state, 'DEU', ResourceKind.energy),
        greaterThan(resourceMarketSupply),
      );
      expect(resourceSupply(state, 'DEU', ResourceKind.energy), lessThan(1));
      expect(resourceSecurity(state, 'DEU'), lessThan(1));
    });

    test('торговое соглашение повышает снабжение импортёра', () {
      final base = world();
      final withTrade = base.copyWith(
        treaties: [
          Treaty.between(
            TreatyType.tradeAgreement,
            'DEU',
            'NOR',
            startDay: 0,
          ),
        ],
      );

      expect(
        resourceSupply(withTrade, 'DEU', ResourceKind.energy),
        greaterThan(resourceSupply(base, 'DEU', ResourceKind.energy)),
      );
      expect(
        resourceGrowthBonus(withTrade, 'DEU'),
        greaterThan(resourceGrowthBonus(base, 'DEU')),
      );
    });

    test('военный противник-экспортёр сокращает поставки', () {
      final base = world();
      final atWar = base.copyWith(
        wars: [
          War.start(attackerId: 'USA', defenderId: 'DEU', startDay: 0),
        ],
      );

      expect(
        resourceSupply(atWar, 'DEU', ResourceKind.energy),
        lessThan(resourceSupply(base, 'DEU', ResourceKind.energy)),
      );
    });
  });

  group('эмбарго', () {
    test('эмбарго снижает снабжение цели и её рост', () {
      final before = world();
      final supplyBefore = resourceSupply(before, 'DEU', ResourceKind.energy);
      final growthBefore = resourceGrowthBonus(before, 'DEU');

      final result = imposeEmbargoBetween(before, 'SAU', 'DEU');

      expect(result.ok, isTrue);
      expect(hasEmbargoBy(result.state, 'SAU', 'DEU'), isTrue);
      expect(result.state.news.first.title, 'Эмбарго');
      expect(
        resourceSupply(result.state, 'DEU', ResourceKind.energy),
        lessThan(supplyBefore),
      );
      expect(
        resourceGrowthBonus(result.state, 'DEU'),
        lessThan(growthBefore),
      );
    });

    test('эмбарго рвёт торговое соглашение и торговый доход', () {
      final base = world().copyWith(
        treaties: [
          Treaty.between(
            TreatyType.tradeAgreement,
            'DEU',
            'SAU',
            startDay: 0,
          ),
        ],
      );

      expect(tradeIncome(base, 'DEU'), greaterThan(0));
      final result = imposeEmbargoBetween(base, 'SAU', 'DEU');

      expect(
        hasTreaty(
          result.state,
          'DEU',
          'SAU',
          TreatyType.tradeAgreement,
        ),
        isFalse,
      );
      expect(tradeIncome(result.state, 'DEU'), 0);
    });

    test('игрок тратит влияние и может снять эмбарго', () {
      final result = imposeEmbargo(world(), 'SAU');

      expect(result.ok, isTrue);
      expect(result.state.influence, 9);
      expect(result.state.embargoes, hasLength(1));
      expect(hasEmbargoBy(result.state, 'DEU', 'SAU'), isTrue);

      final lifted = liftEmbargo(result.state, 'SAU');
      expect(lifted.ok, isTrue);
      expect(lifted.state.embargoes, isEmpty);
      expect(lifted.state.influence, 8);
      expect(relationBetween(lifted.state, 'DEU', 'SAU'), greaterThan(-12));
    });

    test('нельзя ввести эмбарго без влияния', () {
      final result = imposeEmbargo(world().copyWith(influence: 0), 'SAU');
      expect(result.ok, isFalse);
      expect(result.state.embargoes, isEmpty);
    });

    test('эмбарго сохраняется в сейве', () {
      final result = imposeEmbargo(world(), 'SAU');
      final encoded = SaveCodec.encode(result.state);
      final decoded = SaveCodec.decode(
        jsonDecode(jsonEncode(encoded)) as Map<String, dynamic>,
      );

      expect(decoded.embargoes, hasLength(1));
      expect(decoded.embargoes.first.senderId, 'DEU');
      expect(decoded.embargoes.first.targetId, 'SAU');
      expect(decoded.embargoes.first.resources, contains(ResourceKind.technology));
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });
  });

  group('морская блокада', () {
    test('сильный противник блокирует морские поставки', () {
      final base = world();
      final atWar = base.copyWith(
        wars: [
          War.start(attackerId: 'USA', defenderId: 'DEU', startDay: 0),
        ],
      );

      final blockade = blockadeAgainst(atWar, 'DEU');
      expect(blockade, isNotNull);
      expect(blockade!.enemyId, 'USA');
      expect(blockade.supplyLossPercent, greaterThan(0));
      expect(
        resourceSupply(atWar, 'DEU', ResourceKind.energy),
        lessThan(resourceSupply(base, 'DEU', ResourceKind.energy)),
      );
    });

    test('за год снабжение остаётся в границах, эмбарго истекает', () {
      var state = imposeEmbargoBetween(world(), 'SAU', 'DEU').state;
      for (var day = 0; day < 365; day += 1) {
        state = advanceDay(state).state;
      }

      for (final countryId in state.countries.keys) {
        for (final kind in ResourceKind.values) {
          expect(
            resourceSupply(state, countryId, kind),
            inInclusiveRange(0.0, 1.0),
          );
        }
        expect(resourceSecurity(state, countryId), inInclusiveRange(0.0, 1.0));
      }
      expect(
        state.embargoes.any(
          (embargo) =>
              embargo.startDay == 0 &&
              embargo.senderId == 'SAU' &&
              embargo.targetId == 'DEU',
        ),
        isFalse,
      );
    });

    test('страна без выхода к морю не блокируется', () {
      final atWar = world(
        countries: {
          'AUT': country('AUT', gdp: 400, army: 20),
        },
      ).copyWith(
        wars: [
          War.start(attackerId: 'USA', defenderId: 'AUT', startDay: 0),
        ],
      );

      expect(isLandlockedCountry(atWar, 'AUT'), isTrue);
      expect(blockadeAgainst(atWar, 'AUT'), isNull);
    });
  });
}
