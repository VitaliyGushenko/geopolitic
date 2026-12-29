import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 1000,
  double army = 100,
  double treasury = 100,
}) {
  return CountryState(
    id: id,
    name: id,
    population: 50,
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
    manpower: 0.5,
    army: army,
    aiProfile: AiProfile.opportunist,
  );
}

RegionState _region(
  String id, {
  required String owner,
  List<String> neighbors = const [],
  double troops = 10,
  double gdp = 100,
  double population = 10,
  bool capital = false,
  String occupier = '',
  double control = 100,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: owner,
    ownerId: owner,
    occupierId: occupier,
    neighbors: neighbors,
    troops: troops,
    population: population,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
    control: control,
    isCapital: capital,
  );
}

WorldState _losingPeaceWorld({double treasury = 100}) {
  final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return WorldState(
    seed: 42,
    day: 10,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', gdp: 1000, army: 100, treasury: treasury),
      'BBB': _country('BBB', gdp: 1000, army: 300),
    },
    regions: {
      'AAA-1': _region(
        'AAA-1',
        owner: 'AAA',
        capital: true,
        occupier: 'BBB',
        neighbors: ['BBB-1'],
      ),
      'AAA-2': _region('AAA-2', owner: 'AAA', gdp: 100),
      'BBB-1': _region('BBB-1', owner: 'BBB', neighbors: ['AAA-1']),
      'BBB-2': _region('BBB-2', owner: 'BBB', capital: true),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
}

void main() {
  group('P0: честные переговоры', () {
    test('проигрывающему не дают белый мир бесплатно', () {
      final base = _losingPeaceWorld();
      final state = openPeaceNegotiation(base, base.wars.single.id);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'white',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: state.day,
        items: const [
          DealItem(
            type: DealItemType.whitePeace,
            fromId: 'BBB',
            toId: 'AAA',
          ),
        ],
      );
      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isFalse);
      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isFalse);
      expect(outcome.state.wars, isNotEmpty);
    });

    test('пустая казна не позволяет купить уступки обещанием денег', () {
      final base = _losingPeaceWorld(treasury: 0);
      final state = openPeaceNegotiation(base, base.wars.single.id);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'fake-cash',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: state.day,
        items: const [
          DealItem(type: DealItemType.whitePeace, fromId: 'BBB', toId: 'AAA'),
          DealItem(
            type: DealItemType.cash,
            fromId: 'AAA',
            toId: 'BBB',
            amount: 500,
          ),
        ],
      );
      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isFalse);
      final cashFactor = preview.factors.where((f) => f.label == 'Деньги');
      expect(cashFactor, isEmpty);
    });

    test('союзы нельзя оформить через переговоры', () {
      final base = _losingPeaceWorld().copyWith(wars: const []);
      final state = openTreatyNegotiation(base, 'BBB', null);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'union',
        context: NegotiationContext.treaty,
        createdDay: state.day,
        items: const [
          DealItem(
            type: DealItemType.treaty,
            fromId: 'AAA',
            toId: 'BBB',
            treatyCode: 'military',
          ),
        ],
      );
      expect(previewDeal(state, session, deal).accepted, isFalse);
      final result = applyDealBetween(
        base,
        initiatorId: 'AAA',
        responderId: 'BBB',
        deal: deal,
        context: NegotiationContext.treaty,
      );
      expect(result.ok, isFalse);
      expect(
        hasTreaty(result.state, 'AAA', 'BBB', TreatyType.militaryAlliance),
        isFalse,
      );
    });
  });

  group('P0: оккупация, крепости, пленные', () {
    test('налоговая база владельца уменьшается на оккупированные регионы', () {
      final state = _losingPeaceWorld();
      expect(occupiedGdpShare(state, 'AAA'), closeTo(100 / 200, 1e-9));
      final full = applyCountryDay(
        state.countries['AAA']!,
        state.config,
        day: 1,
      );
      final reduced = applyCountryDay(
        state.countries['AAA']!,
        state.config,
        day: 1,
        taxBaseShare: 0.5,
      );
      expect(reduced.summary.revenue, lessThan(full.summary.revenue));
    });

    test('укрепления дорожают и дают меньший бонус', () {
      expect(maxFortification, 12);
      expect(fortificationBonus, 0.08);
      final base = _losingPeaceWorld().copyWith(wars: const []);
      final zero = fortificationCost(base, 'AAA-1');
      final leveled = base.copyWith(
        regions: {
          ...base.regions,
          'AAA-1': base.regions['AAA-1']!.copyWith(fortification: 10),
        },
      );
      expect(fortificationCost(leveled, 'AAA-1'), greaterThan(zero * 2));
    });

    test('пленные освобождаются после мира', () {
      final state = _losingPeaceWorld().copyWith(
        pows: const [
          PowCohort(
            id: 'pow|AAA|BBB',
            holderId: 'AAA',
            originId: 'BBB',
            count: 10,
            officers: 1,
            sinceDay: 0,
          ),
        ],
      );
      final next = endWar(
        state,
        state.wars.single,
        title: 'Мир',
        body: 'Мир подписан.',
      );
      expect(next.pows, isEmpty);
      expect(next.powReturns, isNotEmpty);
    });
  });

  group('P0: честные числа и политика', () {
    test('вероятность боя соответствует реальным броскам', () {
      expect(battleWinProbability(1.0), closeTo(0.5, 0.01));
      expect(battleWinProbability(1.15), inInclusiveRange(0.80, 0.90));
      expect(battleWinProbability(0.85), lessThan(0.15));
      expect(battleWinProbability(2.0), 1.0);
    });

    test('эффект ВВП события показывается с реальным масштабом', () {
      expect(
        eventGdpDeltaShare(const EventEffects(gdpShare: 0.015)),
        closeTo(0.00525, 1e-9),
      );
    });

    test('политическое действие имеет кулдаун', () {
      final base = WorldState(
        seed: 42,
        day: 0,
        playerCountryId: 'AAA',
        countries: {'AAA': _country('AAA', treasury: 500)},
        regions: {'AAA-1': _region('AAA-1', owner: 'AAA', capital: true)},
        news: const [],
        config: EconomyConfig.defaults,
      );
      final first = performPoliticalActionFor(
        base,
        'AAA',
        PoliticalAction.antiCorruption,
      );
      expect(first.ok, isTrue);
      final again = performPoliticalActionFor(
        first.state,
        'AAA',
        PoliticalAction.antiCorruption,
      );
      expect(again.ok, isFalse);
      final later = performPoliticalActionFor(
        first.state.copyWith(day: politicalActionCooldownDays),
        'AAA',
        PoliticalAction.antiCorruption,
      );
      expect(later.ok, isTrue);
    });

    test('потеря столицы переносит её в оставшийся регион', () {
      final base = WorldState(
        seed: 42,
        day: 0,
        playerCountryId: 'AAA',
        countries: {
          'AAA': _country('AAA').copyWith(capitalRegionId: 'AAA-1'),
          'BBB': _country('BBB').copyWith(capitalRegionId: 'BBB-1'),
        },
        regions: {
          'AAA-1': _region('AAA-1', owner: 'AAA', capital: true, gdp: 300),
          'AAA-2': _region('AAA-2', owner: 'AAA', gdp: 50),
          'BBB-1': _region('BBB-1', owner: 'BBB', capital: true),
        },
        news: const [],
        config: EconomyConfig.defaults,
      );
      final next = transferRegion(base, 'AAA-1', 'BBB');
      expect(next.countries['AAA']!.capitalRegionId, 'AAA-2');
      expect(next.regions['AAA-2']!.isCapital, isTrue);
      expect(next.regions['AAA-1']!.isCapital, isFalse);
    });
  });
}
