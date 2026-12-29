import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState country(
  String id, {
  double gdp = 1000,
  double army = 100,
  AiProfile profile = AiProfile.opportunist,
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
    treasury: gdp * 0.2,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: army,
    aiProfile: profile,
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
    control: control,
    isCapital: capital,
  );
}

WorldState world({War? war, String day = '0'}) {
  final w = War.start(
    attackerId: war?.attackerId ?? 'AAA',
    defenderId: war?.defenderId ?? 'BBB',
    startDay: 0,
  );
  return WorldState(
    seed: 42,
    day: int.parse(day),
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
        neighbors: ['BBB-1'],
      ),
      'AAA-2': region('AAA-2', owner: 'AAA', troops: 100),
      'BBB-1': region(
        'BBB-1',
        owner: 'BBB',
        occupier: 'AAA',
        control: 100,
        troops: 10,
        gdp: 20,
        neighbors: ['AAA-1', 'BBB-2'],
      ),
      'BBB-2': region(
        'BBB-2',
        owner: 'BBB',
        capital: true,
        troops: 10,
        gdp: 180,
        neighbors: ['BBB-1'],
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: [w],
  );
}

void main() {
  group('переговорный протокол', () {
    test('мирная сессия открывается и сохраняется', () {
      final state = openPeaceNegotiation(world(), 'AAA|BBB|0');
      final session = state.negotiations.single;

      expect(session.context, NegotiationContext.peace);
      expect(session.initiatorId, 'AAA');
      expect(session.responderId, 'BBB');
      expect(session.isOpen, isTrue);

      final decoded = SaveCodec.decode(SaveCodec.encode(state));
      expect(decoded.negotiations.single.id, session.id);
      expect(decoded.negotiations.single.context, NegotiationContext.peace);
    });

    test('невыгодное предложение получает встречное', () {
      final state = openPeaceNegotiation(world(), 'AAA|BBB|0');
      final session = state.negotiations.single;
      final empty = Deal(
        id: 'offer',
        context: NegotiationContext.peace,
        items: const [],
        createdDay: 0,
        warId: session.warId,
      );

      final outcome = submitNegotiationDeal(state, session.id, empty);
      expect(outcome.accepted, isFalse);
      expect(outcome.counter, isNotNull);
      expect(outcome.state.negotiations.single.round, 2);
      expect(
        outcome.counter!.items.any((item) => item.type == DealItemType.cash),
        isTrue,
      );
    });

    test('выгодная сделка с регионом и деньгами исполняется', () {
      final state = openPeaceNegotiation(world(), 'AAA|BBB|0');
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'offer',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: 0,
        items: [
          DealItem(
            type: DealItemType.whitePeace,
            fromId: 'BBB',
            toId: 'AAA',
          ),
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
            amount: 600,
          ),
        ],
      );

      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isTrue);
      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isTrue);
      expect(outcome.state.regions['BBB-1']!.ownerId, 'AAA');
      expect(outcome.state.wars, isEmpty);
    });

    test('столица противника — красная линия', () {
      final state = openPeaceNegotiation(world(), 'AAA|BBB|0');
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'offer',
        context: NegotiationContext.peace,
        warId: session.warId,
        createdDay: 0,
        items: [
          DealItem(
            type: DealItemType.regionTransfer,
            fromId: 'BBB',
            toId: 'AAA',
            regionId: 'BBB-2',
          ),
        ],
      );

      final preview = previewDeal(state, session, deal);
      expect(preview.accepted, isFalse);
      expect(
        preview.factors.any((factor) => factor.label == 'Красная линия'),
        isTrue,
      );
    });

    test('встречное предложение можно принять', () {
      final state = openPeaceNegotiation(world(), 'AAA|BBB|0');
      final session = state.negotiations.single;
      final empty = Deal(
        id: 'offer',
        context: NegotiationContext.peace,
        items: const [],
        createdDay: 0,
        warId: session.warId,
      );
      final offered = submitNegotiationDeal(state, session.id, empty);
      final counterSession = offered.state.negotiations.single;

      final accepted = acceptNegotiationOffer(offered.state, counterSession.id);
      expect(accepted.accepted, isTrue);
      expect(accepted.state.wars, isEmpty);
    });

    test('договор через протокол заключается', () {
      final state = openTreatyNegotiation(
        world().copyWith(wars: const []),
        'BBB',
        TreatyType.tradeAgreement,
      );
      final session = state.negotiations.single;
      final deal = Deal(
        id: 'treaty',
        context: NegotiationContext.treaty,
        createdDay: 0,
        items: [
          DealItem(
            type: DealItemType.treaty,
            fromId: 'AAA',
            toId: 'BBB',
            treatyCode: TreatyType.tradeAgreement.code,
          ),
        ],
      );

      final outcome = submitNegotiationDeal(state, session.id, deal);
      expect(outcome.accepted, isTrue);
      expect(
        hasTreaty(outcome.state, 'AAA', 'BBB', TreatyType.tradeAgreement),
        isTrue,
      );
    });

    test('ультиматум истекает по сроку', () {
      final state = openUltimatum(
        world().copyWith(wars: const []),
        'BBB',
        Deal(
          id: 'ultimatum',
          context: NegotiationContext.ultimatum,
          items: const [],
          createdDay: 0,
        ),
        days: 7,
      );
      final session = state.negotiations.single;
      final expired = expireNegotiations(
        state.copyWith(day: session.deadlineDay),
      );

      expect(expired.negotiations.single.status, NegotiationStatus.expired);
    });

    test('ИИ может выдвинуть ультиматум игроку', () {
      final state = openUltimatumBetween(
        world().copyWith(wars: const []),
        'BBB',
        'AAA',
        Deal(
          id: 'ai-ultimatum',
          context: NegotiationContext.ultimatum,
          items: [
            DealItem(
              type: DealItemType.cash,
              fromId: 'AAA',
              toId: 'BBB',
              amount: 20,
            ),
          ],
          createdDay: 0,
        ),
        days: 10,
      );
      final session = state.negotiations.single;
      expect(session.initiatorId, 'BBB');
      expect(session.responderId, 'AAA');
      expect(session.context, NegotiationContext.ultimatum);
      expect(session.deadlineDay, 10);
    });

    test('агрессивный ИИ сам выдвигает ультиматум', () {
      var state = world(day: '100').copyWith(
        wars: const [],
        relations: {relationKey('BBB', 'AAA'): -90},
        countries: {
          'AAA': country('AAA', gdp: 5000, army: 100),
          'BBB':
              country(
                'BBB',
                gdp: 500,
                army: 500,
                profile: AiProfile.aggressor,
              ).copyWith(
                aiPlan: const AiPlan(
                  goal: AiGoal.secureResources,
                  targetId: 'AAA',
                  reason: 'Тест',
                ),
              ),
        },
      );
      for (var day = 100; day < 400; day += 1) {
        state = maybeAiUltimatum(state.copyWith(day: day));
        if (state.negotiations.isNotEmpty) break;
      }

      expect(state.negotiations, isNotEmpty);
      expect(state.negotiations.first.context, NegotiationContext.ultimatum);
      expect(state.negotiations.first.initiatorId, 'BBB');
      expect(state.negotiations.first.responderId, 'AAA');
    });

    test('предложение мира ИИ открывается в общем протоколе', () {
      final base = world();
      final war = base.wars.single;
      final pending = PendingPeace(
        warId: war.id,
        fromCountryId: 'BBB',
        day: 0,
        offer: PeaceOffer.whitePeace,
        cededRegionIds: const ['BBB-1'],
        cededToId: 'AAA',
        text: 'Мы готовы признать ваши права на занятые регионы.',
      );
      final state = openPeaceNegotiationFromPending(
        base.copyWith(pendingPeace: pending),
      );

      expect(state.pendingPeace, isNull);
      final session = state.negotiations.single;
      expect(session.aiInitiated, isTrue);
      expect(
        session.deal.items.any((item) => item.type == DealItemType.whitePeace),
        isTrue,
      );
      expect(
        session.deal.items.any(
          (item) =>
              item.type == DealItemType.regionTransfer &&
              item.regionId == 'BBB-1' &&
              item.toId == 'AAA',
        ),
        isTrue,
      );

      final decoded = SaveCodec.decode(SaveCodec.encode(state));
      expect(decoded.negotiations.single.aiInitiated, isTrue);

      final accepted = acceptNegotiationOffer(state, session.id);
      expect(accepted.accepted, isTrue);
      expect(accepted.state.wars, isEmpty);
      expect(accepted.state.regions['BBB-1']!.ownerId, 'AAA');
    });

    test('обмен пленными не переводится в мирную конференцию', () {
      final base = world();
      final war = base.wars.single;
      final pending = PendingPeace(
        warId: war.id,
        fromCountryId: 'BBB',
        day: 0,
        offer: PeaceOffer.prisonerExchange,
        powFromEnemy: 5,
        powFromUs: 4,
      );
      final state = openPeaceNegotiationFromPending(
        base.copyWith(pendingPeace: pending),
      );

      expect(state.pendingPeace, isNotNull);
      expect(state.negotiations, isEmpty);
    });

    test('AI-AI мир идёт через переговорный протокол', () {
      final war = War.start(
        attackerId: 'BBB',
        defenderId: 'CCC',
        startDay: 0,
        goal: const WarGoal(type: WarGoalType.reparations, text: 'Репарации'),
      ).copyWith(fullOccupationSince: 0);
      final state = WorldState(
        seed: 42,
        day: 40,
        playerCountryId: 'AAA',
        countries: {
          'AAA': country('AAA', gdp: 1000, army: 100),
          'BBB': country('BBB', gdp: 500, army: 300),
          'CCC': country('CCC', gdp: 100, army: 10),
        },
        regions: {
          'AAA-1': region('AAA-1', owner: 'AAA'),
          'BBB-1': region('BBB-1', owner: 'BBB', neighbors: ['CCC-1']),
          'CCC-1': region(
            'CCC-1',
            owner: 'CCC',
            occupier: 'BBB',
            neighbors: ['BBB-1'],
            troops: 50,
          ),
        },
        news: const [],
        config: EconomyConfig.defaults,
        wars: [war],
      );

      final next = advanceAi(state);
      expect(next.wars, isEmpty);
      final session = next.negotiations.firstWhere(
        (item) =>
            item.context == NegotiationContext.peace && item.warId == war.id,
      );
      expect(session.status, NegotiationStatus.accepted);
      expect(session.deal.items, isNotEmpty);
    });
  });

  test('пункты сделки влияют на третьи страны и лимит армии', () {
    final base = world();
    final withC = base.copyWith(
      countries: {...base.countries, 'CCC': country('CCC', gdp: 300, army: 30)},
      regions: {
        ...base.regions,
        'CCC-1': region('CCC-1', owner: 'CCC', troops: 20),
      },
      wars: [
        ...base.wars,
        War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0),
      ],
      treaties: [
        Treaty.between(TreatyType.tradeAgreement, 'BBB', 'CCC', startDay: 0),
      ],
      relations: {relationKey('AAA', 'CCC'): 10, relationKey('BBB', 'CCC'): 40},
    );
    final deal = Deal(
      id: 'third-party-deal',
      context: NegotiationContext.treaty,
      createdDay: 0,
      items: const [
        DealItem(
          type: DealItemType.thirdSanctionImpose,
          fromId: 'BBB',
          toId: 'AAA',
          thirdCountryId: 'CCC',
        ),
        DealItem(
          type: DealItemType.thirdEmbargoImpose,
          fromId: 'AAA',
          toId: 'BBB',
          thirdCountryId: 'CCC',
        ),
        DealItem(
          type: DealItemType.thirdTreatyBreak,
          fromId: 'BBB',
          toId: 'AAA',
          thirdCountryId: 'CCC',
          treatyCode: 'trade',
        ),
        DealItem(
          type: DealItemType.thirdWarEnd,
          fromId: 'BBB',
          toId: 'AAA',
          thirdCountryId: 'CCC',
        ),
        DealItem(
          type: DealItemType.demilitarization,
          fromId: 'AAA',
          toId: 'BBB',
          count: 10,
        ),
      ],
    );

    final result = applyDealBetween(
      withC,
      initiatorId: 'AAA',
      responderId: 'BBB',
      deal: deal,
    );

    expect(result.ok, isTrue);
    expect(
      result.state.sanctions.any(
        (sanction) => sanction.senderId == 'BBB' && sanction.targetId == 'CCC',
      ),
      isTrue,
    );
    expect(
      result.state.embargoes.any(
        (embargo) => embargo.senderId == 'AAA' && embargo.targetId == 'CCC',
      ),
      isTrue,
    );
    expect(
      result.state.treaties.any(
        (treaty) =>
            treaty.involves('BBB') &&
            treaty.other('BBB') == 'CCC' &&
            treaty.type == TreatyType.tradeAgreement,
      ),
      isFalse,
    );
    expect(warBetween(result.state, 'BBB', 'CCC'), isNull);
    expect(result.state.countries['BBB']!.army, lessThanOrEqualTo(10));
  });

  test('в переговорах можно вернуть часть пленных за деньги', () {
    final base = world().copyWith(
      pows: const [
        PowCohort(
          id: 'pow|BBB|AAA',
          holderId: 'BBB',
          originId: 'AAA',
          count: 10,
          officers: 1,
          sinceDay: 0,
        ),
      ],
    );
    final deal = Deal(
      id: 'pow-deal',
      context: NegotiationContext.treaty,
      createdDay: base.day,
      items: const [
        DealItem(
          type: DealItemType.prisonerRelease,
          fromId: 'BBB',
          toId: 'AAA',
          count: 5,
        ),
        DealItem(
          type: DealItemType.cash,
          fromId: 'AAA',
          toId: 'BBB',
          amount: 2,
        ),
      ],
    );

    final result = applyDealBetween(
      base,
      initiatorId: 'AAA',
      responderId: 'BBB',
      deal: deal,
      context: NegotiationContext.treaty,
    );

    expect(result.ok, isTrue);
    expect(powsHeldBy(result.state, 'BBB', origins: {'AAA'}), closeTo(5, 1e-9));
    expect(result.state.countries['AAA']!.treasury, lessThan(1000));
    expect(result.state.countries['BBB']!.treasury, greaterThan(100));
  });
}
