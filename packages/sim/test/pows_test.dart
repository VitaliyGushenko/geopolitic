import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(String id, {double army = 100, double treasury = 100}) {
  return CountryState(
    id: id,
    name: id,
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: treasury,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 1,
    army: army,
    capitalRegionId: '${id[0]}1',
  );
}

RegionState _region(String id, {required String owner}) {
  return RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    population: 10,
    gdp: 100,
    unrest: 0,
    fortification: 0,
  );
}

WorldState _world({
  List<PowCohort> pows = const [],
  List<War> wars = const [],
  double aaaTreasury = 100,
  double bbbTreasury = 100,
  double aaaArmy = 100,
  double bbbArmy = 50,
}) {
  return WorldState(
    seed: 1,
    day: 0,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', army: aaaArmy, treasury: aaaTreasury),
      'BBB': _country('BBB', army: bbbArmy, treasury: bbbTreasury),
    },
    regions: {
      'A1': _region('A1', owner: 'AAA'),
      'B1': _region('B1', owner: 'BBB'),
    },
    news: const [],
    config: EconomyConfig.defaults,
    pows: pows,
    wars: wars,
  );
}

PowCohort _cohort({
  String holderId = 'AAA',
  String originId = 'BBB',
  double count = 10,
  double condition = 50,
  int officers = 2,
}) {
  return PowCohort(
    id: 'pow|$holderId|$originId',
    holderId: holderId,
    originId: originId,
    count: count,
    condition: condition,
    officers: officers,
    sinceDay: 0,
  );
}

void main() {
  test('содержание списывает казну и улучшает условия', () {
    final state = _world(pows: [_cohort()]);
    final next = advancePowDay(state);

    expect(
      next.countries['AAA']!.treasury,
      closeTo(100 - 10 * powUpkeepPerThousand, 1e-9),
    );
    expect(next.pows.single.condition, greaterThan(50));
  });

  test('без денег условия падают, а казна не уходит в минус', () {
    final state = _world(pows: [_cohort(condition: 50)], aaaTreasury: 0);
    final next = advancePowDay(state);

    expect(next.countries['AAA']!.treasury, 0);
    expect(next.pows.single.condition, lessThan(50));
  });

  test('свои пленные создают давление и бьют по стабильности', () {
    final state = _world(
      pows: [_cohort(holderId: 'BBB', originId: 'AAA', count: 20)],
    );
    final next = advancePowDay(state);
    final player = next.countries['AAA']!;

    expect(player.powPressure, closeTo(20 / 120 * 100, 0.01));
    expect(player.stability, lessThan(60));
    expect(player.legitimacy, lessThan(60));
  });

  test('плохие условия бьют по репутации держателя', () {
    final state = _world(pows: [_cohort(condition: 0)], aaaTreasury: 0);
    final next = advancePowDay(state);

    expect(next.countries['AAA']!.reputation, lessThan(50));
  });

  test('освобождение возвращает солдат и повышает репутацию', () {
    final state = _world(pows: [_cohort(count: 10)]);
    final result = releasePows(state, holderId: 'AAA', originId: 'BBB');

    expect(result.ok, isTrue);
    expect(result.state.pows, isEmpty);
    expect(result.state.countries['BBB']!.army, closeTo(53, 1e-9));
    expect(
      result.state.countries['BBB']!.manpower,
      closeTo(1 + 10 * powReleaseManpowerShare, 1e-9),
    );
    expect(result.state.countries['AAA']!.reputation, greaterThan(50));
  });

  test('выкуп переводит деньги и освобождает пленных', () {
    final state = _world(pows: [_cohort(count: 10)]);
    final result = ransomPows(state, holderId: 'AAA', originId: 'BBB');

    expect(result.ok, isTrue);
    expect(result.state.pows, isEmpty);
    expect(result.state.countries['AAA']!.treasury, closeTo(105, 1e-9));
    expect(result.state.countries['BBB']!.treasury, closeTo(95, 1e-9));
    expect(result.state.countries['BBB']!.army, closeTo(53, 1e-9));
  });

  test('улучшение условий стоит денег и поднимает состояние', () {
    final state = _world(pows: [_cohort(count: 10, condition: 30)]);
    final result = improvePowConditions(state, holderId: 'AAA');

    expect(result.ok, isTrue);
    expect(
      result.state.countries['AAA']!.treasury,
      closeTo(100 - 10 * powImproveCostPerThousand, 1e-9),
    );
    expect(result.state.pows.single.condition, closeTo(45, 1e-9));
  });

  test('мирный обмен пленными работает без войны', () {
    final state = _world(
      pows: [
        _cohort(holderId: 'BBB', originId: 'AAA', count: 10),
        _cohort(holderId: 'AAA', originId: 'BBB', count: 8),
      ],
    );

    final chance = peacetimePowExchangeChance(
      state,
      'BBB',
      takeFromOther: 10,
      giveToOther: 8,
    );
    expect(chance, 100);

    final result = proposePeacetimePowExchange(
      state,
      'BBB',
      takeFromOther: 10,
      giveToOther: 8,
    );
    expect(result.ok, isTrue);
    expect(result.accepted, isTrue);
    expect(result.state.pows, isEmpty);
  });

  test('без войны можно вернуть только часть пленных', () {
    final state = _world(
      pows: [
        _cohort(holderId: 'BBB', originId: 'AAA', count: 10),
        _cohort(holderId: 'AAA', originId: 'BBB', count: 10),
      ],
    );
    final chance = peacetimePowExchangeChance(
      state,
      'BBB',
      takeFromOther: 5,
      giveToOther: 5,
    );

    expect(chance, inInclusiveRange(0, 100));
    expect(chance, greaterThan(0));
  });

  test('содержание и давление переживают сохранение', () {
    final state = advancePowDay(
      _world(
        pows: [_cohort(holderId: 'BBB', originId: 'AAA', count: 20)],
      ),
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.countries['AAA']!.powPressure, greaterThan(0));
    expect(decoded.pows.single.condition, isNot(50));
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('обмен возвращает людей в армию и ресурсы за 30 дней', () {
    var state = _world(
      pows: [
        _cohort(holderId: 'AAA', originId: 'BBB', count: 10),
        _cohort(holderId: 'BBB', originId: 'AAA', count: 12),
      ],
    );
    state = exchangePows(
      state,
      aId: 'AAA',
      bId: 'BBB',
      aReceivesFromB: 12,
      bReceivesFromA: 10,
    );

    expect(state.pows, isEmpty);
    expect(state.powReturns, hasLength(2));

    for (var day = 0; day < 30; day += 1) {
      state = advancePowDay(state);
    }
    expect(state.powReturns, isEmpty);
    expect(state.countries['AAA']!.army, closeTo(106, 1e-9));
    expect(state.countries['BBB']!.army, closeTo(55, 1e-9));
    expect(state.countries['AAA']!.manpower, closeTo(1 + 12 * 0.0008, 1e-9));
    expect(state.countries['BBB']!.manpower, closeTo(1 + 10 * 0.0008, 1e-9));
  });

  test('шанс обмена растёт, если отдать больше своих', () {
    final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
    final state = _world(
      pows: [
        _cohort(holderId: 'AAA', originId: 'BBB', count: 20),
        _cohort(holderId: 'BBB', originId: 'AAA', count: 20),
      ],
      wars: [war],
    );

    final oneToOne = powExchangeChance(
      state,
      war,
      takeFromEnemy: 10,
      giveToEnemy: 10,
    );
    final twoToOne = powExchangeChance(
      state,
      war,
      takeFromEnemy: 10,
      giveToEnemy: 20,
    );
    final allForAll = powExchangeChance(
      state,
      war,
      takeFromEnemy: 20,
      giveToEnemy: 20,
    );

    expect(oneToOne, lessThan(twoToOne));
    expect(allForAll, greaterThanOrEqualTo(90));
  });

  test('ИИ предлагает обмен и ценит своих пленных выше', () {
    final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
    final state = _world(
      pows: [
        _cohort(holderId: 'AAA', originId: 'BBB', count: 20),
        _cohort(holderId: 'BBB', originId: 'AAA', count: 10),
      ],
      wars: [war],
    );

    final next = maybeAiPowExchange(state);
    final pending = next.pendingPeace;

    expect(pending, isNotNull);
    expect(pending!.offer, PeaceOffer.prisonerExchange);
    expect(pending.powFromUs, greaterThan(pending.powFromEnemy));
    expect(next.wars.first.lastPowExchangeDay, next.day);
  });

  test('принятие обмена ИИ не завершает войну', () {
    final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
    final state =
        _world(
          pows: [
            _cohort(holderId: 'AAA', originId: 'BBB', count: 10),
            _cohort(holderId: 'BBB', originId: 'AAA', count: 10),
          ],
          wars: [war],
        ).copyWith(
          pendingPeace: const PendingPeace(
            warId: 'AAA|BBB|0',
            fromCountryId: 'BBB',
            day: 0,
            offer: PeaceOffer.prisonerExchange,
            powFromEnemy: 10,
            powFromUs: 10,
          ),
        );

    final result = acceptAiPeaceOffer(state);

    expect(result.ok, isTrue);
    expect(result.state.wars, hasLength(1));
    expect(result.state.pendingPeace, isNull);
    expect(result.state.pows, isEmpty);
    expect(result.state.powReturns, isNotEmpty);
  });

  test('возврат пленных переживает сохранение', () {
    var state = _world(
      pows: [
        _cohort(holderId: 'AAA', originId: 'BBB', count: 10),
        _cohort(holderId: 'BBB', originId: 'AAA', count: 10),
      ],
    );
    state = exchangePows(
      state,
      aId: 'AAA',
      bId: 'BBB',
      aReceivesFromB: 10,
      bReceivesFromA: 10,
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.powReturns, hasLength(2));
    expect(decoded.powReturns.first.daysLeft, 30);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });

  test('365 дней содержания не дают NaN и выхода за границы', () {
    var state = _world(
      pows: [
        _cohort(count: 50, condition: 10),
        _cohort(holderId: 'BBB', originId: 'AAA', count: 40, condition: 5),
      ],
      aaaTreasury: 0,
      bbbTreasury: 0,
    );
    for (var day = 0; day < 365; day += 1) {
      state = advancePowDay(state);
      for (final cohort in state.pows) {
        expect(cohort.count.isFinite, isTrue);
        expect(cohort.condition, inInclusiveRange(0, 100));
      }
      for (final country in state.countries.values) {
        expect(country.powPressure.isFinite, isTrue);
        expect(country.powPressure, inInclusiveRange(0, 100));
        expect(country.treasury.isFinite, isTrue);
        expect(country.treasury, greaterThanOrEqualTo(0));
      }
    }
  });
}
