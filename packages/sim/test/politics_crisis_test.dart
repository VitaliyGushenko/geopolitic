import 'dart:convert';

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 1000,
  double population = 100,
  double stability = 60,
  double legitimacy = 60,
  double corruption = 25,
  double eliteSupport = 50,
  GovernmentType government = GovernmentType.hybrid,
}) {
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
    treasury: gdp * 0.05,
    stability: stability,
    legitimacy: legitimacy,
    corruption: corruption,
    eliteSupport: eliteSupport,
    government: government,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.02,
    army: 100,
  );
}

RegionState _region(String id, String country, double gdp, double population) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    population: population,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

WorldState _world({
  CountryState? player,
  CountryState? ai,
}) {
  final a = player ?? _country('AAA');
  final b = ai ?? _country('BBB', gdp: 500);
  return WorldState(
    seed: 42,
    day: 0,
    playerCountryId: 'AAA',
    countries: {'AAA': a, 'BBB': b},
    regions: {
      'AAA-1': _region('AAA-1', 'AAA', a.gdp, a.population),
      'BBB-1': _region('BBB-1', 'BBB', b.gdp, b.population),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
  );
}

WorldState _crisisWorld({
  GovernmentType government = GovernmentType.hybrid,
}) {
  return _world(
    ai: _country(
      'BBB',
      gdp: 500,
      stability: 22,
      legitimacy: 18,
      corruption: 82,
      eliteSupport: 12,
      government: government,
    ),
  );
}

WorldState _advance(WorldState state, int days) {
  var next = state;
  for (var day = 1; day <= days; day += 1) {
    next = advanceInternalPolitics(next.copyWith(day: day));
  }
  return next;
}

void main() {
  group('давление кризиса', () {
    test('плохие показатели дают высокое давление, хорошие — низкое', () {
      final bad = _crisisWorld();
      final good = _world();

      expect(
        politicalCrisisPressure(bad, bad.countries['BBB']!),
        greaterThan(60),
      );
      expect(
        politicalCrisisPressure(good, good.countries['BBB']!),
        lessThan(20),
      );
    });

    test('причина выбирается по главному фактору', () {
      final state = _crisisWorld();
      expect(
        politicalCrisisCauseFor(state, state.countries['BBB']!),
        PoliticalCrisisCause.corruption,
      );
    });
  });

  group('жизненный цикл кризиса', () {
    test('кризис начинается с протестов и попадает в новости', () {
      final state = beginPoliticalCrisis(_crisisWorld(), 'BBB');

      expect(state.crises, hasLength(1));
      expect(state.crises.first.stage, PoliticalCrisisStage.protests);
      expect(state.crises.first.countryId, 'BBB');
      expect(state.countries['BBB']!.lastCrisisDay, 0);
      expect(state.news.first.title, 'Протесты');
      expect(state.news.first.importance, NewsImportance.major);
    });

    test('через неделю протесты становятся политическим кризисом', () {
      final started = beginPoliticalCrisis(_crisisWorld(), 'BBB');
      final state = _advance(started, 7);

      expect(state.crises, hasLength(1));
      expect(state.crises.first.stage, PoliticalCrisisStage.crisis);
      expect(
        state.news.any((item) => item.title == 'Политический кризис'),
        isTrue,
      );
      expect(
        state.countries['BBB']!.stability,
        lessThan(started.countries['BBB']!.stability),
      );
    });

    test('кризис разрешается через три недели реформами', () {
      final started = beginPoliticalCrisis(_crisisWorld(), 'BBB');
      final state = _advance(started, 21);

      expect(state.crises, isEmpty);
      expect(state.countries['BBB']!.lastCrisisDay, 21);
      expect(
        state.news.any((item) => item.title == 'Реформы'),
        isTrue,
      );
    });

    test('демократия отвечает на кризис досрочными выборами', () {
      final started = beginPoliticalCrisis(
        _crisisWorld(government: GovernmentType.democracy),
        'BBB',
      );
      final state = _advance(started, 21);

      expect(state.crises, isEmpty);
      expect(state.countries['BBB']!.lastElectionDay, 21);
      expect(
        state.news.any((item) => item.title == 'Досрочные выборы'),
        isTrue,
      );
    });

    test('авторитарный режим разгоняет протесты или переживает переворот', () {
      final started = beginPoliticalCrisis(
        _crisisWorld(government: GovernmentType.authoritarian),
        'BBB',
      );
      final state = _advance(started, 21);

      expect(state.crises, isEmpty);
      expect(
        state.news.any(
          (item) =>
              item.title == 'Разгон протестов' || item.title == 'Переворот',
        ),
        isTrue,
      );
    });

    test('игрок не становится участником кризиса ИИ', () {
      final state = _world(
        player: _country(
          'AAA',
          stability: 20,
          legitimacy: 15,
          corruption: 85,
          eliteSupport: 10,
        ),
        ai: _country('BBB', gdp: 500),
      );
      final next = _advance(state, 365);

      expect(next.countries['AAA']!.lastCrisisDay, greaterThanOrEqualTo(0));
      expect(next.crises.any((crisis) => crisis.countryId == 'AAA'), isFalse);
    });

    test('полный день с кризисом не ломает мир и завершает кризис', () {
      var state = beginPoliticalCrisis(_crisisWorld(), 'BBB');
      for (var day = 0; day < 30; day += 1) {
        state = advanceDay(state).state;
      }

      expect(state.crises, isEmpty);
      expect(state.countries['BBB']!.lastCrisisDay, greaterThanOrEqualTo(0));
      expect(state.countries['AAA']!.gdp, greaterThan(0));
      expect(state.countries['BBB']!.stability, inInclusiveRange(0, 100));
      expect(state.regions['BBB-1']!.unrest, inInclusiveRange(0, 100));
    });

    test('за год у нестабильной страны ИИ возникает хотя бы один кризис', () {
      final state = _advance(_crisisWorld(), 365);

      expect(state.crises.length, lessThanOrEqualTo(1));
      expect(
        state.countries['BBB']!.lastCrisisDay,
        greaterThanOrEqualTo(0),
      );
      expect(
        state.news.any(
          (item) =>
              item.title == 'Протесты' ||
              item.title == 'Политический кризис' ||
              item.title == 'Реформы' ||
              item.title == 'Досрочные выборы' ||
              item.title == 'Разгон протестов' ||
              item.title == 'Переворот',
        ),
        isTrue,
      );
    });
  });

  group('сохранения', () {
    test('кризис и дата последнего кризиса переживают сохранение', () {
      final state = beginPoliticalCrisis(_crisisWorld(), 'BBB');
      final decoded = SaveCodec.decode(
        jsonDecode(jsonEncode(SaveCodec.encode(state))) as Map<String, dynamic>,
      );

      expect(decoded.crises, hasLength(1));
      expect(decoded.crises.first.countryId, 'BBB');
      expect(decoded.crises.first.cause, PoliticalCrisisCause.corruption);
      expect(decoded.countries['BBB']!.lastCrisisDay, 0);
      expect(decoded.schemaVersion, currentSaveSchemaVersion);
    });
  });

  group('гражданская война', () {
    test('подавление мятежа снижает силу и тратит казну', () {
      final base = _world(
        player: _country('AAA', stability: 25, legitimacy: 25),
      );
      final state = base.copyWith(
        countries: {
          ...base.countries,
          'AAA': base.countries['AAA']!.copyWith(
            civilWar: true,
            civilWarDay: 0,
          ),
        },
        regions: {
          ...base.regions,
          'AAA-1': base.regions['AAA-1']!.copyWith(
            rebelControl: true,
            rebelStrength: 50,
            separatism: 80,
          ),
        },
      );
      final before = state.countries['AAA']!.treasury;
      final result = suppressRebelsFor(state, 'AAA', 'AAA-1');
      final region = result.state.regions['AAA-1']!;

      expect(result.ok, isTrue);
      expect(result.state.countries['AAA']!.treasury, lessThan(before));
      expect(
        region.rebelStrength < 50 || !region.rebelControl,
        isTrue,
      );
    });

    test('день гражданской войны меняет силу повстанцев', () {
      final base = _world();
      final state = base.copyWith(
        countries: {
          ...base.countries,
          'AAA': base.countries['AAA']!.copyWith(
            civilWar: true,
            civilWarDay: 0,
          ),
        },
        regions: {
          ...base.regions,
          'AAA-1': base.regions['AAA-1']!.copyWith(
            rebelControl: true,
            rebelStrength: 50,
            separatism: 80,
          ),
        },
      );
      final next = advanceCivilWar(state);
      final region = next.regions['AAA-1']!;

      expect(region.rebelStrength != 50 || !region.rebelControl, isTrue);
    });
  });
}
