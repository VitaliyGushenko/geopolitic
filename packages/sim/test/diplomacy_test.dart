import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double population = 50,
  double treasury = 20,
  double stability = 60,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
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
    manpower: population * 0.005,
  );
}

WorldState world({Map<String, CountryState> extra = const {}}) {
  final countries = <String, CountryState>{
    'AAA': country('AAA', gdp: 1200, population: 60),
    'BBB': country('BBB', gdp: 300, population: 20),
    ...extra,
  };
  final regions = <String, RegionState>{};
  for (final entry in countries.entries) {
    regions['${entry.key}-1'] = RegionState(
      id: '${entry.key}-1',
      name: '${entry.key}-1',
      countryId: entry.key,
      ownerId: entry.key,
      population: entry.value.population,
      gdp: entry.value.gdp,
      unrest: 0,
      fortification: 0,
    );
  }
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: countries,
    regions: regions,
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

WorldState withRelation(WorldState state, int value) {
  return state.copyWith(
    relations: {relationKey(state.playerCountryId, 'BBB'): value},
  );
}

void main() {
  group('базовые действия', () {
    test('улучшение отношений тратит влияние и деньги', () {
      final before = world();
      final result = improveRelations(before, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.influence, 9);
      expect(relationBetween(result.state, 'AAA', 'BBB'), 8);
      expect(result.state.player.treasury, lessThan(before.player.treasury));
      expect(result.message, contains('Делегация стоила'));
      expect(result.state.news.first.type, 'diplomacy');
    });

    test('помощь даёт +15 и стоит дороже', () {
      final result = sendAid(world(), 'BBB');
      expect(result.ok, isTrue);
      expect(relationBetween(result.state, 'AAA', 'BBB'), 15);
      expect(result.state.player.treasury, lessThan(20));
      expect(result.message, contains('Из казны ушло'));
    });

    test('осуждение ухудшает отношения и добавляет легитимность', () {
      final before = world();
      final result = condemn(before, 'BBB');

      expect(result.ok, isTrue);
      expect(relationBetween(result.state, 'AAA', 'BBB'), -15);
      expect(result.state.player.stability, closeTo(60, 1e-9));
      expect(result.state.player.legitimacy, closeTo(62, 1e-9));
      expect(result.state.influence, 9);
      expect(result.message, contains('Легитимность +2'));

      final repeated = condemn(result.state, 'BBB');
      expect(repeated.ok, isFalse);
      expect(repeated.message, contains('подождите'));
    });

    test('без влияния действие не проходит', () {
      final result = improveRelations(world().copyWith(influence: 0), 'BBB');
      expect(result.ok, isFalse);
      expect(result.state.influence, 0);
      expect(relationBetween(result.state, 'AAA', 'BBB'), 0);
    });
  });

  group('договоры', () {
    test('страны ИИ могут заключать торговые соглашения между собой', () {
      final base = world(extra: {'CCC': country('CCC', gdp: 500)});
      final state = base.copyWith(relations: {relationKey('BBB', 'CCC'): 60});

      final result = proposeTreatyBetween(
        state,
        'BBB',
        'CCC',
        TreatyType.tradeAgreement,
      );

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(
        hasTreaty(result.state, 'BBB', 'CCC', TreatyType.tradeAgreement),
        isTrue,
      );
    });

    test('игрок принимает входящее предложение договора', () {
      final state = world().copyWith(
        pendingNote: const PendingNote(
          id: 'treaty|BBB|1',
          kind: NoteKind.treatyOffer,
          fromCountryId: 'BBB',
          day: 1,
          treatyCode: 'trade',
        ),
      );

      final result = acceptTreatyOffer(state);

      expect(result.ok, isTrue);
      expect(result.state.pendingNote, isNull);
      expect(
        hasTreaty(result.state, 'BBB', 'AAA', TreatyType.tradeAgreement),
        isTrue,
      );
    });

    test('игрок отклоняет входящее предложение договора', () {
      final state = world().copyWith(
        pendingNote: const PendingNote(
          id: 'treaty|BBB|1',
          kind: NoteKind.treatyOffer,
          fromCountryId: 'BBB',
          day: 1,
          treatyCode: 'trade',
        ),
      );

      final result = declineTreatyOffer(state);

      expect(result.ok, isTrue);
      expect(result.accepted, isFalse);
      expect(result.state.pendingNote, isNull);
      expect(result.state.treaties, isEmpty);
    });

    test('предложение ниже порога отклоняется без траты влияния', () {
      final result = proposeTreaty(
        withRelation(world(), 9),
        'BBB',
        TreatyType.tradeAgreement,
      );

      expect(result.ok, isFalse);
      expect(result.state.influence, 10);
      expect(result.state.treaties, isEmpty);
    });

    test('при высоких отношениях торговое соглашение принимают', () {
      final result = proposeTreaty(
        withRelation(world(), 50),
        'BBB',
        TreatyType.tradeAgreement,
      );

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.state.treaties, hasLength(1));
      expect(result.state.treaties.first.type, TreatyType.tradeAgreement);
      expect(result.state.influence, 9);
      expect(result.decision, isNotNull);
      expect(result.decision!.accepted, isTrue);
      expect(result.decision!.factors, isNotEmpty);
    });

    test('старые военные договоры больше не предлагаются', () {
      final state = withRelation(world(), 40);

      final result = proposeTreaty(state, 'BBB', TreatyType.militaryAlliance);

      expect(result.ok, isFalse);
      expect(result.message, contains('Союзы'));
      expect(result.state.treaties, isEmpty);
      expect(result.state.influence, 10);
    });

    test(
      'торговое соглашение приносит ежедневный доход, санкции его обрывают',
      () {
        final base = world();
        final withTrade = base.copyWith(
          treaties: [
            Treaty.between(
              TreatyType.tradeAgreement,
              'AAA',
              'BBB',
              startDay: 0,
            ),
          ],
        );

        expect(tradeIncome(withTrade, 'AAA'), greaterThan(0));

        final sanctioned = withTrade.copyWith(
          sanctions: [
            Sanction(
              senderId: 'AAA',
              targetId: 'BBB',
              startDay: 0,
              expiresDay: 180,
              severity: 1,
            ),
          ],
        );
        expect(tradeIncome(sanctioned, 'AAA'), 0);
      },
    );

    test('торговое соглашение ускоряет рост обеих стран', () {
      final base = advanceDay(world()).state;
      final withTrade = advanceDay(
        world().copyWith(
          treaties: [
            Treaty.between(
              TreatyType.tradeAgreement,
              'AAA',
              'BBB',
              startDay: 0,
            ),
          ],
        ),
      ).state;

      expect(
        withTrade.countries['AAA']!.gdp,
        greaterThan(base.countries['AAA']!.gdp),
      );
      expect(
        withTrade.countries['BBB']!.gdp,
        greaterThan(base.countries['BBB']!.gdp),
      );
    });

    test('экономический союз добавляет технологии', () {
      final state = world().copyWith(
        treaties: [
          Treaty.between(TreatyType.economicUnion, 'AAA', 'BBB', startDay: 0),
        ],
      );
      final result = advanceDay(state).state;

      expect(result.countries['AAA']!.tech, greaterThan(5));
      expect(diplomacyTechBonus(state, 'AAA'), greaterThan(0));
    });

    test('договор истекает и исчезает из состояния', () {
      var state = world().copyWith(
        treaties: [
          Treaty.between(TreatyType.tradeAgreement, 'AAA', 'BBB', startDay: 0),
        ],
      );
      expect(state.treaties, hasLength(1));

      for (var day = 0; day < 181; day += 1) {
        state = advanceDay(state).state;
      }

      expect(state.treaties, isEmpty);
      expect(state.news.any((item) => item.title == 'Договор истёк'), isTrue);
    });
  });

  group('санкции', () {
    test('санкции рвут торговлю и бьют по росту обеих сторон', () {
      final state = withRelation(world(), 50).copyWith(
        treaties: [
          Treaty.between(TreatyType.tradeAgreement, 'AAA', 'BBB', startDay: 0),
        ],
      );

      final result = imposeSanctions(state, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.sanctions, hasLength(1));
      expect(result.state.sanctions.first.severity, 3);
      expect(result.state.treaties, isEmpty);
      expect(relationBetween(result.state, 'AAA', 'BBB'), 30);
      expect(diplomacyGrowthBonus(result.state, 'BBB'), lessThan(0));
      expect(diplomacyGrowthBonus(result.state, 'AAA'), lessThan(0));
    });

    test('санкции можно снять за влияние', () {
      final imposed = imposeSanctions(world(), 'BBB').state;
      final result = liftSanctions(imposed, 'BBB');

      expect(result.ok, isTrue);
      expect(result.state.sanctions, isEmpty);
      expect(relationBetween(result.state, 'AAA', 'BBB'), -10);
    });

    test('санкции истекают по сроку', () {
      var state = world().copyWith(
        sanctions: [
          const Sanction(
            senderId: 'AAA',
            targetId: 'BBB',
            startDay: 0,
            expiresDay: 1,
            severity: 2,
          ),
        ],
      );

      state = advanceDay(state).state;

      expect(state.sanctions, isEmpty);
      expect(state.news.any((item) => item.title == 'Санкции истекли'), isTrue);
    });

    test('можно попросить страну снять санкции против игрока', () {
      var state = withRelation(world().copyWith(influence: 100), 80).copyWith(
        countries: {
          ...world().countries,
          'AAA': world().player.copyWith(reputation: 80),
        },
        sanctions: const [
          Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 100,
            severity: 2,
          ),
        ],
      );
      DiplomacyOutcome? result;
      for (var day = 0; day < 30; day += 1) {
        state = state.copyWith(day: day);
        result = requestLiftSanctions(state, 'BBB');
        state = result.state;
        if (result.accepted) break;
      }

      expect(result, isNotNull);
      expect(result!.accepted, isTrue);
      expect(state.sanctions, isEmpty);
      expect(state.news.any((item) => item.title == 'Санкции сняты'), isTrue);
    });

    test('можно попросить страну снять эмбарго против игрока', () {
      var state = withRelation(world().copyWith(influence: 100), 80).copyWith(
        countries: {
          ...world().countries,
          'AAA': world().player.copyWith(reputation: 80),
        },
        embargoes: const [
          Embargo(
            senderId: 'BBB',
            targetId: 'AAA',
            resourceCodes: ['energy'],
            startDay: 0,
            expiresDay: 100,
          ),
        ],
      );
      DiplomacyOutcome? result;
      for (var day = 0; day < 30; day += 1) {
        state = state.copyWith(day: day);
        result = requestLiftEmbargo(state, 'BBB');
        state = result.state;
        if (result.accepted) break;
      }

      expect(result, isNotNull);
      expect(result!.accepted, isTrue);
      expect(state.embargoes, isEmpty);
    });

    test('во время войны нельзя просить снять санкции', () {
      final base = world().copyWith(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
        sanctions: const [
          Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 100,
            severity: 2,
          ),
        ],
      );
      final result = requestLiftSanctions(base, 'BBB');
      expect(result.ok, isFalse);
      expect(result.state.influence, base.influence);
    });

    test('регионы можно обменивать и без войны', () {
      final state = world();
      final gain = exchangeableRegionsWith(state, 'BBB');
      final give = exchangeableOwnRegionsWith(state, 'BBB');

      expect(gain, isNotEmpty);
      expect(gain.every((region) => region.ownerId == 'BBB'), isTrue);
      expect(give, isNotEmpty);
      expect(give.every((region) => region.ownerId == 'AAA'), isTrue);
    });
  });

  group('встречные условия', () {
    test('помощь из встречного предложения применяется при согласии', () {
      final state = withRelation(world(), 60).copyWith(
        pendingNote: const PendingNote(
          id: 'aid|BBB|0',
          kind: NoteKind.treatyOffer,
          fromCountryId: 'BBB',
          day: 0,
          treatyCode: 'trade',
          aidShare: 0.01,
          text: 'Помощь как условие сделки',
        ),
      );
      final before = state.player.treasury;
      final result = acceptTreatyOffer(state);

      expect(result.ok, isTrue);
      expect(result.state.player.treasury, lessThan(before));
      expect(result.state.treaties, isNotEmpty);
      expect(result.state.pendingNote, isNull);
    });

    test('снятие санкций входит в встречное условие', () {
      final state = withRelation(world(), 60).copyWith(
        pendingNote: const PendingNote(
          id: 'lift|BBB|0',
          kind: NoteKind.treatyOffer,
          fromCountryId: 'BBB',
          day: 0,
          treatyCode: 'trade',
          liftSanctions: true,
          text: 'Снимите санкции',
        ),
        sanctions: [
          const Sanction(
            senderId: 'AAA',
            targetId: 'BBB',
            startDay: 0,
            expiresDay: 10,
            severity: 1,
          ),
        ],
      );
      final result = acceptTreatyOffer(state);

      expect(result.ok, isTrue);
      expect(result.state.sanctions, isEmpty);
      expect(result.state.treaties, isNotEmpty);
    });
  });

  group('сохранения', () {
    test('договоры и санкции переживают сохранение и загрузку', () {
      final state = world().copyWith(
        treaties: [
          Treaty.between(TreatyType.economicUnion, 'AAA', 'BBB', startDay: 0),
        ],
        sanctions: [
          const Sanction(
            senderId: 'BBB',
            targetId: 'AAA',
            startDay: 0,
            expiresDay: 180,
            severity: 1,
          ),
        ],
        influence: 7,
      );

      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.treaties, hasLength(1));
      expect(decoded.treaties.first.type, TreatyType.economicUnion);
      expect(decoded.sanctions, hasLength(1));
      expect(decoded.sanctions.first.severity, 1);
      expect(decoded.influence, 7);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });

    test('сохранение v1 мигрирует до текущей схемы', () {
      final json = SaveCodec.encode(world());
      json['schemaVersion'] = 1;
      json.remove('treaties');
      json.remove('sanctions');

      final decoded = SaveCodec.decode(json);

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(decoded.treaties, isEmpty);
      expect(decoded.sanctions, isEmpty);
    });
  });
}
