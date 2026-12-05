import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState mobCountry(
  String id, {
  double gdp = 500,
  double population = 50,
  double army = 100,
  double treasury = 50,
  double manpower = 1,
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
    manpower: manpower,
    army: army,
  );
}

RegionState mobRegion(
  String id, {
  required String country,
  required List<String> neighbors,
  double troops = 0,
  double gdp = 100,
  String occupierId = '',
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    occupierId: occupierId,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

WorldState mobWorld({
  int day = 20,
  bool atWar = true,
  bool playerOccupies = false,
  double playerManpower = 1,
  double playerTreasury = 50,
}) {
  final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return WorldState(
    seed: 5,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': mobCountry(
        'AAA',
        gdp: 1000,
        army: 100,
        manpower: playerManpower,
        treasury: playerTreasury,
      ),
      'BBB': mobCountry('BBB', army: 100, manpower: 1, treasury: 50),
    },
    regions: {
      'AAA-1': mobRegion(
        'AAA-1',
        country: 'AAA',
        neighbors: ['BBB-1'],
        troops: 100,
        gdp: 1000,
      ),
      'BBB-1': mobRegion(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'BBB-2'],
        troops: 50,
        gdp: 400,
        occupierId: playerOccupies ? 'AAA' : '',
      ),
      'BBB-2': mobRegion(
        'BBB-2',
        country: 'BBB',
        neighbors: ['BBB-1'],
        troops: 50,
        gdp: 400,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: atWar ? [war] : const [],
  );
}

void main() {
  group('мобилизация', () {
    test('без войны мобилизация недоступна', () {
      final plan = mobilizationPlan(mobWorld(atWar: false), 'AAA');

      expect(plan.available, isFalse);
      expect(plan.blockReason, contains('войны'));
      expect(
        mobilizePlayer(mobWorld(atWar: false)).countries['AAA']!.army,
        100,
      );
    });

    test('план показывает призыв и стоимость', () {
      final plan = mobilizationPlan(mobWorld(), 'AAA');

      expect(plan.available, isTrue);
      expect(plan.recruits, 500);
      expect(plan.cost, closeTo(10, 0.001));
      expect(plan.stabilityCost, mobilizationStabilityCost);
    });

    test('мобилизация увеличивает армию за счёт казны и стабильности', () {
      final state = mobWorld();
      final next = mobilizePlayer(state);
      final player = next.countries['AAA']!;

      expect(player.army, 600);
      expect(player.manpower, closeTo(0.5, 0.0001));
      expect(player.treasury, closeTo(40, 0.001));
      expect(player.stability, 54);
      expect(player.mobilizedDay, state.day);
      expect(
        next.news.any((item) => item.title == 'Всеобщая мобилизация'),
        isTrue,
      );
      expect(player.mobilization, MobilizationLevel.full);
      expect(player.mobilizationRaised, 500);
    });

    test('повторная мобилизация доступна только через 30 дней', () {
      final state = demobilizePlayer(mobilizePlayer(mobWorld()));
      final blocked = mobilizationPlan(
        state,
        'AAA',
        target: MobilizationLevel.partial,
      );
      final later = mobilizationPlan(
        state.copyWith(day: 60),
        'AAA',
        target: MobilizationLevel.partial,
      );

      expect(blocked.available, isFalse);
      expect(blocked.blockReason, contains('через'));
      expect(later.available, isTrue);
    });

    test('без людских ресурсов и средств мобилизация невозможна', () {
      final plan = mobilizationPlan(
        mobWorld(playerManpower: 0, playerTreasury: 0),
        'AAA',
      );

      expect(plan.available, isFalse);
      expect(plan.blockReason, contains('ресурсов'));
    });

    test('проигрывающий ИИ мобилизуется', () {
      final state = mobWorld(playerOccupies: true);
      final next = aiMobilizeIfLosing(state, 'BBB');

      expect(warScoreFor(state, state.wars.first, 'BBB'), lessThan(-25));
      expect(
        next.countries['BBB']!.army,
        greaterThan(state.countries['BBB']!.army),
      );
      expect(next.countries['BBB']!.mobilizedDay, state.day);
      expect(next.countries['BBB']!.mobilization, MobilizationLevel.full);
    });

    test('частичная мобилизация возможна до войны при угрозе', () {
      var state = mobWorld(atWar: false);
      state = state.copyWith(
        countries: {
          ...state.countries,
          'AAA': state.countries['AAA']!.copyWith(lastThreatDay: state.day),
        },
      );

      final plan = mobilizationPlan(
        state,
        'AAA',
        target: MobilizationLevel.partial,
      );
      expect(plan.available, isTrue);
      expect(plan.recruits, 250);

      final next = mobilizeCountry(
        state,
        'AAA',
        target: MobilizationLevel.partial,
      );
      expect(next.countries['AAA']!.mobilization, MobilizationLevel.partial);
      expect(next.countries['AAA']!.army, 350);
      expect(next.countries['AAA']!.manpower, closeTo(0.75, 0.0001));
    });

    test('частичная мобилизация без угрозы недоступна', () {
      final plan = mobilizationPlan(
        mobWorld(atWar: false),
        'AAA',
        target: MobilizationLevel.partial,
      );

      expect(plan.available, isFalse);
      expect(plan.blockReason, contains('угрозе'));
    });

    test('всеобщая мобилизация после частичной добирает до 50%', () {
      var state = mobilizeCountry(
        mobWorld(),
        'AAA',
        target: MobilizationLevel.partial,
      );
      state = mobilizeCountry(state, 'AAA', target: MobilizationLevel.full);
      final player = state.countries['AAA']!;

      expect(player.mobilization, MobilizationLevel.full);
      expect(player.army, closeTo(600, 0.001));
      expect(player.mobilizationRaised, closeTo(500, 0.001));
      expect(player.manpower, closeTo(0.5, 0.001));
    });

    test('демобилизация возвращает солдат и снимает нагрузку', () {
      final mobilized = mobilizePlayer(mobWorld());
      final state = demobilizePlayer(mobilized);
      final player = state.countries['AAA']!;

      expect(player.mobilization, MobilizationLevel.none);
      expect(player.mobilizationRaised, 0);
      expect(player.army, closeTo(100, 0.001));
      expect(player.manpower, closeTo(1, 0.001));
      expect(state.news.any((item) => item.title == 'Демобилизация'), isTrue);
    });

    test('после войны всеобщая мобилизация понижается до частичной', () {
      final full = mobilizeCountry(
        mobWorld(),
        'BBB',
        target: MobilizationLevel.full,
      );
      final raised = full.countries['BBB']!.mobilizationRaised;
      final army = full.countries['BBB']!.army;

      final partial = demoteMobilization(full, 'BBB');
      final bbb = partial.countries['BBB']!;

      expect(bbb.mobilization, MobilizationLevel.partial);
      expect(bbb.mobilizationRaised, closeTo(raised / 2, 0.001));
      expect(bbb.army, closeTo(army - raised / 2, 0.001));
    });

    test('после войны без угрозы мобилизация снимается полностью', () {
      final full = mobilizeCountry(
        mobWorld(),
        'BBB',
        target: MobilizationLevel.full,
      );
      final peace = full.copyWith(wars: const []);
      final calm = demobilizeIfCalm(peace, 'BBB', threatened: false);

      expect(calm.countries['BBB']!.mobilization, MobilizationLevel.none);
      expect(calm.countries['BBB']!.army, closeTo(100, 0.001));
    });

    test('после войны при угрозе остаётся частичная мобилизация', () {
      final full = mobilizeCountry(
        mobWorld(),
        'BBB',
        target: MobilizationLevel.full,
      );
      final peace = full.copyWith(wars: const []);
      final calm = demobilizeIfCalm(peace, 'BBB', threatened: true);

      expect(calm.countries['BBB']!.mobilization, MobilizationLevel.partial);
    });

    test('мобилизация ухудшает экономику, демобилизация возвращает', () {
      final base = mobCountry('AAA', gdp: 1000, treasury: 50);
      final normal = applyCountryDay(base, EconomyConfig.defaults, day: 1);
      final partial = applyCountryDay(
        base.copyWith(mobilization: MobilizationLevel.partial),
        EconomyConfig.defaults,
        day: 1,
      );
      final full = applyCountryDay(
        base.copyWith(mobilization: MobilizationLevel.full),
        EconomyConfig.defaults,
        day: 1,
      );

      expect(partial.summary.spending, greaterThan(normal.summary.spending));
      expect(full.summary.spending, greaterThan(partial.summary.spending));
      expect(
        partial.summary.growthAnnual,
        lessThan(normal.summary.growthAnnual),
      );
      expect(full.summary.growthAnnual, lessThan(partial.summary.growthAnnual));
    });

    test('выигрывающий ИИ не мобилизуется', () {
      final state = mobWorld();
      final next = aiMobilizeIfLosing(state, 'AAA');

      expect(next.countries['AAA']!.army, state.countries['AAA']!.army);
      expect(next.countries['AAA']!.mobilizedDay, neverMobilizedDay);
    });

    test('с началом войны ИИ объявляет всеобщую мобилизацию', () {
      final state = mobWorld();
      final war = state.wars.first;
      final next = reactToNewWar(state, war.id);
      final bbb = next.countries['BBB']!;

      expect(bbb.mobilization, MobilizationLevel.full);
      expect(bbb.army, greaterThan(state.countries['BBB']!.army));
      expect(
        next.news.any((item) => item.title == 'Всеобщая мобилизация'),
        isTrue,
      );
    });

    test('начало войны поднимает частичную мобилизацию до всеобщей', () {
      var state = mobilizeCountry(
        mobWorld(),
        'BBB',
        target: MobilizationLevel.partial,
      );
      final partiallyMobilized = state.countries['BBB']!.army;
      state = reactToNewWar(state, state.wars.first.id);

      expect(state.countries['BBB']!.mobilization, MobilizationLevel.full);
      expect(state.countries['BBB']!.army, greaterThan(partiallyMobilized));
    });

    test('день мобилизации переживает сохранение', () {
      final state = mobilizePlayer(mobWorld());
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.countries['AAA']!.mobilizedDay, state.day);
      expect(decoded.countries['AAA']!.mobilization, MobilizationLevel.full);
      expect(decoded.countries['AAA']!.mobilizationRaised, 500);
      expect(decoded.countries['BBB']!.mobilizedDay, neverMobilizedDay);
      expect(decoded.countries['BBB']!.mobilization, MobilizationLevel.none);
    });
  });
}
