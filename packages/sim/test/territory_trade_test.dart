import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double army = 100,
  double treasury = 200,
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

RegionState region(
  String id, {
  required String owner,
  List<String> neighbors = const [],
  double troops = 0,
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
    development: 50,
    control: control,
    isCapital: capital,
  );
}

WorldState world({
  int day = 0,
  double enemyArmy = 40,
  double playerArmy = 200,
}) {
  final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
  return WorldState(
    seed: 42,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': country('AAA', gdp: 5000, army: playerArmy),
      'BBB': country('BBB', gdp: 500, army: enemyArmy),
    },
    regions: {
      'AAA-1': region(
        'AAA-1',
        owner: 'AAA',
        capital: true,
        troops: 100,
        gdp: 100,
        neighbors: ['BBB-1'],
      ),
      'AAA-2': region('AAA-2', owner: 'AAA', gdp: 100),
      'BBB-1': region(
        'BBB-1',
        owner: 'BBB',
        occupier: 'AAA',
        control: 100,
        troops: 10,
        gdp: 20,
        neighbors: ['AAA-1', 'BBB-2'],
      ),
      'BBB-2': region('BBB-2', owner: 'BBB', gdp: 100, neighbors: ['BBB-1']),
      'BBB-3': region('BBB-3', owner: 'BBB', capital: true, gdp: 180),
      'BBB-4': region(
        'BBB-4',
        owner: 'BBB',
        occupier: 'AAA',
        control: 100,
        troops: 5,
        gdp: 10,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: [war],
  );
}

void main() {
  group('территориальный торг', () {
    test('оккупированный регион противник отдаёт охотнее', () {
      final state = world();
      final war = state.wars.single;
      final occupied = assessRegionConcession(
        state,
        regionId: 'BBB-1',
        giverId: 'BBB',
        claimantId: 'AAA',
        warId: war.id,
      );
      final held = assessRegionConcession(
        state,
        regionId: 'BBB-2',
        giverId: 'BBB',
        claimantId: 'AAA',
        warId: war.id,
      );

      expect(occupied.occupiedByClaimant, isTrue);
      expect(held.occupiedByClaimant, isFalse);
      expect(occupied.readiness, greaterThan(0.6));
      expect(held.readiness, lessThan(occupied.readiness));
      expect(occupied.value, lessThan(held.value));
    });

    test('ослабленная армия повышает готовность уступить', () {
      final strong = world(enemyArmy: 40);
      final weak = world(enemyArmy: 1);
      final war = strong.wars.single;

      final strongHeld = assessRegionConcession(
        strong,
        regionId: 'BBB-2',
        giverId: 'BBB',
        claimantId: 'AAA',
        warId: war.id,
      );
      final weakHeld = assessRegionConcession(
        weak,
        regionId: 'BBB-2',
        giverId: 'BBB',
        claimantId: 'AAA',
        warId: war.id,
      );

      expect(weakHeld.readiness, greaterThan(strongHeld.readiness));
      expect(weakHeld.value, lessThan(strongHeld.value));
    });

    test('шанс обмена выше для занятого региона', () {
      final state = world();
      final war = state.wars.single;
      final occupiedChance = regionExchangeAcceptanceChance(
        state,
        war,
        demandIds: const ['BBB-1'],
        giveIds: const [],
      );
      final heldChance = regionExchangeAcceptanceChance(
        state,
        war,
        demandIds: const ['BBB-2'],
        giveIds: const [],
      );

      expect(occupiedChance, greaterThan(heldChance));
    });

    test('встречное предложение не передаёт регион в обе стороны', () {
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);
      final base = WorldState(
        seed: 42,
        day: 10,
        playerCountryId: 'AAA',
        countries: {
          'AAA': country('AAA', gdp: 5000, army: 200),
          'BBB': country('BBB', gdp: 500, army: 40),
        },
        regions: {
          'AAA-1': region(
            'AAA-1',
            owner: 'AAA',
            capital: true,
            troops: 100,
            gdp: 50,
            neighbors: ['BBB-1'],
          ),
          'BBB-1': region(
            'BBB-1',
            owner: 'BBB',
            occupier: 'AAA',
            control: 100,
            troops: 50,
            gdp: 1000,
            population: 100,
            neighbors: ['AAA-1'],
          ),
          'BBB-2': region('BBB-2', owner: 'BBB', capital: true, gdp: 10),
        },
        news: const [],
        config: EconomyConfig.defaults,
        influence: 10,
        wars: [war],
      );
      final state = openPeaceNegotiation(base, war.id);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'demand',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: state.day,
        items: [
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'BBB',
            toId: 'AAA',
            regionId: 'BBB-1',
          ),
        ],
      );

      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isFalse);
      final transfers = outcome.counter!.items
          .where(
            (item) =>
                item.type == DealItemType.regionTransfer &&
                item.regionId == 'BBB-1',
          )
          .toList(growable: false);

      expect(transfers, hasLength(1));
      expect(transfers.single.fromId, 'BBB');
      expect(transfers.single.toId, 'AAA');
    });

    test('незакреплённая оккупация показывается, но не торгуется', () {
      final base = world();
      final state = base.copyWith(
        regions: {
          ...base.regions,
          'BBB-1': base.regions['BBB-1']!.copyWith(control: 40),
        },
      );
      final war = state.wars.single;
      final available = exchangeableRegions(
        state,
        war,
      ).map((region) => region.id).toList(growable: false);
      final blocked = blockedExchangeRegions(
        state,
        war,
      ).map((region) => region.id).toList(growable: false);

      expect(available, isNot(contains('BBB-1')));
      expect(blocked, contains('BBB-1'));
      expect(blocked, isNot(contains('BBB-4')));
    });

    test('занятый регион уступают с небольшой доплатой', () {
      final base = world();
      final state = openPeaceNegotiation(base, base.wars.single.id);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'occupied',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: 0,
        items: [
          DealItem(type: DealItemType.whitePeace, fromId: 'BBB', toId: 'AAA'),
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'BBB',
            toId: 'AAA',
            regionId: 'BBB-1',
          ),
          DealItem(
            type: DealItemType.cash,
            fromId: 'AAA',
            toId: 'BBB',
            amount: 20,
          ),
        ],
      );

      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isTrue);
      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isTrue);
      expect(outcome.state.regions['BBB-1']!.ownerId, 'AAA');
    });

    test('многорегиональная сделка передаёт все регионы', () {
      final base = world();
      final state = openPeaceNegotiation(base, base.wars.single.id);
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'multi',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: 0,
        items: [
          DealItem(type: DealItemType.whitePeace, fromId: 'BBB', toId: 'AAA'),
          DealItem(
            type: DealItemType.cash,
            fromId: 'AAA',
            toId: 'BBB',
            amount: 120,
          ),
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'BBB',
            toId: 'AAA',
            regionId: 'BBB-1',
          ),
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'BBB',
            toId: 'AAA',
            regionId: 'BBB-4',
          ),
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'AAA',
            toId: 'BBB',
            regionId: 'AAA-2',
          ),
        ],
      );

      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isTrue);
      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isTrue);
      expect(outcome.state.regions['BBB-1']!.ownerId, 'AAA');
      expect(outcome.state.regions['BBB-4']!.ownerId, 'AAA');
      expect(outcome.state.regions['AAA-2']!.ownerId, 'BBB');
      expect(outcome.state.wars, isEmpty);
    });
  });
}
