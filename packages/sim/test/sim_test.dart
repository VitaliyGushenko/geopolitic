import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double population = 50,
  double taxRate = 0.28,
  double militaryShare = 0.02,
  double socialShare = 0.12,
  double intelShare = 0.005,
  double infraShare = 0.03,
  double debt = 400,
  double treasury = 20,
  double stability = 60,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
    gdp: gdp,
    taxRate: taxRate,
    militaryShare: militaryShare,
    socialShare: socialShare,
    intelShare: intelShare,
    infraShare: infraShare,
    debt: debt,
    treasury: treasury,
    stability: stability,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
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
      'AAA-1': const RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: 60,
        gdp: 1200,
        unrest: 0,
        fortification: 0,
      ),
      'BBB-1': const RegionState(
        id: 'BBB-1',
        name: 'BBB-1',
        countryId: 'BBB',
        ownerId: 'BBB',
        population: 20,
        gdp: 300,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
  );
}

void main() {
  group('экономика', () {
    test('день приносит доход и меняет ВВП', () {
      final before = country('AAA');
      final result = applyCountryDay(before, EconomyConfig.defaults, day: 1);

      expect(result.summary.revenue, greaterThan(0));
      expect(result.summary.spending, greaterThan(0));
      expect(result.summary.gdp, greaterThan(0));
      expect(result.country.gdp, isNot(equals(before.gdp)));
      expect(result.summary.stability, inInclusiveRange(0, 100));
    });

    test('профицит делится между казной и долгом', () {
      final before = country('AAA', treasury: 0, debt: 400);
      final result = applyCountryDay(before, EconomyConfig.defaults, day: 1);

      expect(result.summary.balance, greaterThan(0));
      expect(result.country.treasury, greaterThan(0));
      expect(result.country.debt, lessThan(before.debt));
    });

    test('расшифровка доходов и расходов сходится с итогами', () {
      final before = country('AAA', gdp: 1200, treasury: 20);
      final result = applyCountryDay(
        before,
        EconomyConfig.defaults,
        day: 1,
        extraRevenue: 0.10 + 0.04,
        tradeRevenue: 0.04,
        occupationRevenue: 0.10,
        extraSpending: 0.03 + 0.02,
        occupationSpending: 0.03,
        rebelSpending: 0.02,
      );
      final summary = result.summary;

      expect(
        summary.revenueLines.fold<double>(0, (sum, line) => sum + line.amount),
        closeTo(summary.revenue, 1e-9),
      );
      expect(
        summary.spendingLines.fold<double>(0, (sum, line) => sum + line.amount),
        closeTo(summary.totalSpending, 1e-9),
      );
      expect(summary.hasReconciliation, isTrue);
      expect(
        summary.treasuryChangeFromEconomy,
        closeTo(result.country.treasury - before.treasury, 1e-9),
      );
      expect(
        summary.balance,
        closeTo(summary.revenue - summary.totalSpending, 1e-9),
      );
    });

    test('итоги дня сверяют фактическое изменение казны', () {
      final before = world();
      final opening = before.player.treasury;
      final result = advanceDay(before);
      final summary = result.summary!;
      final closing = result.state.player.treasury;

      expect(summary.hasReconciliation, isTrue);
      expect(summary.treasuryOpening, closeTo(opening, 1e-9));
      expect(summary.treasuryClosing, closeTo(closing, 1e-9));
      expect(summary.treasuryChange, closeTo(closing - opening, 1e-9));

      final flows = summary.postDayLines.fold<double>(
        0,
        (sum, line) => sum + line.amount,
      );
      expect(
        summary.treasuryChangeFromEconomy + flows,
        closeTo(summary.treasuryChange, 1e-7),
      );
      expect(
        summary.treasuryChangeFromEconomy,
        closeTo(
          summary.treasuryAfterEconomy - summary.treasuryBeforeEconomy,
          1e-9,
        ),
      );
    });

    test('армия автоматически пополняется из людских ресурсов', () {
      final before = country(
        'AAA',
        gdp: 1200,
        population: 60,
        treasury: 20,
      ).copyWith(army: 50, manpower: 0.3);
      final result = applyCountryDay(before, EconomyConfig.defaults, day: 1);

      expect(result.summary.armyRecruited, greaterThan(0));
      expect(result.country.army, greaterThan(50));
      expect(result.country.manpower, lessThan(0.3));
    });

    test('можно пополнить армию за казну и людские ресурсы', () {
      final base = country(
        'AAA',
        gdp: 1000,
        treasury: 10,
      ).copyWith(army: 40, manpower: 0.5);
      final state = world().copyWith(
        countries: {...world().countries, 'AAA': base},
      );
      final plan = armyRecruitPlan(state, 'AAA');

      expect(plan.maxThousands, greaterThan(0));

      final next = recruitArmy(state, 'AAA', 10);
      expect(next.player.army, greaterThan(base.army));
      expect(next.player.treasury, lessThan(base.treasury));
      expect(next.player.manpower, lessThan(base.manpower));
    });

    test('дефицит увеличивает долг', () {
      final before = country(
        'AAA',
        militaryShare: 0.08,
        socialShare: 0.20,
        infraShare: 0.07,
        taxRate: 0.15,
        treasury: 0,
      );
      final result = applyCountryDay(before, EconomyConfig.defaults, day: 1);

      expect(result.summary.balance, lessThan(0));
      expect(result.country.debt, greaterThan(before.debt));
    });

    test('превью не меняет исходную страну', () {
      final before = country('AAA');
      final summary = previewCountryDay(before, EconomyConfig.defaults);
      expect(summary.gdp, isNot(equals(0)));
      expect(before.gdp, 1000);
    });
  });

  group('мир', () {
    test('365 дней без NaN и с отчётами', () {
      var state = world();
      for (var day = 0; day < 365; day += 1) {
        state = advanceDay(state).state;
      }

      expect(state.day, 365);
      expect(state.date, DateTime.utc(2028, 1, 1));
      expect(state.news, isNotEmpty);
      expect(state.history, hasLength(365));
      for (final country in state.countries.values) {
        expect(country.gdp.isFinite, isTrue);
        expect(country.gdp, greaterThan(0));
        expect(country.stability, inInclusiveRange(0, 100));
        expect(country.debt.isFinite, isTrue);
      }
    });

    test('сохранение и загрузка не теряют состояние', () {
      var state = world().copyWith(seenHints: ['war', 'intel']);
      for (var day = 0; day < 30; day += 1) {
        state = advanceDay(state).state;
      }

      final encoded = SaveCodec.encode(state);
      final decoded = SaveCodec.decode(encoded);

      expect(decoded.day, state.day);
      expect(decoded.playerCountryId, state.playerCountryId);
      expect(
        decoded.countries['AAA']!.gdp,
        closeTo(state.countries['AAA']!.gdp, 1e-9),
      );
      expect(decoded.regions.length, state.regions.length);
      expect(decoded.news.length, state.news.length);
      expect(decoded.history.length, state.history.length);
      expect(decoded.seenHints, containsAll(['war', 'intel']));
    });

    test('несовместимая схема сохранения отклоняется', () {
      final encoded = SaveCodec.encode(world());
      encoded['schemaVersion'] = 999;
      expect(
        () => SaveCodec.decode(encoded),
        throwsA(isA<SaveFormatException>()),
      );
    });

    test('отношения и влияние сохраняются и загружаются', () {
      final state = world().copyWith(
        relations: {relationKey('AAA', 'BBB'): 25},
        influence: 2,
      );
      final decoded = SaveCodec.decode(SaveCodec.encode(state));
      expect(relationBetween(decoded, 'AAA', 'BBB'), 25);
      expect(decoded.influence, 2);
    });

    test('влияние восстанавливается за день', () {
      final state = advanceDay(world().copyWith(influence: 0)).state;
      expect(state.influence, 3);
    });
  });
}
