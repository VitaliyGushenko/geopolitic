import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState polCountry(
  String id, {
  double gdp = 500,
  double population = 50,
  double army = 100,
  double treasury = 50,
  AiProfile profile = AiProfile.opportunist,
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
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
    army: army,
    aiProfile: profile,
  );
}

RegionState polRegion(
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

WorldState politicsWorld({
  int seed = 11,
  int day = 20,
  int influence = 10,
  List<War> wars = const [],
  Map<String, int> relations = const {},
  Map<String, RegionState> regions = const {},
  AiProfile dddProfile = AiProfile.trader,
}) {
  final base = <String, RegionState>{
    'AAA-1': polRegion(
      'AAA-1',
      country: 'AAA',
      neighbors: ['AAA-2', 'BBB-1'],
      troops: 120,
      gdp: 1200,
    ),
    'AAA-2': polRegion(
      'AAA-2',
      country: 'AAA',
      neighbors: ['AAA-1'],
      troops: 80,
      gdp: 800,
    ),
    'BBB-1': polRegion(
      'BBB-1',
      country: 'BBB',
      neighbors: ['AAA-1', 'BBB-2', 'CCC-1'],
      troops: 80,
      gdp: 400,
    ),
    'BBB-2': polRegion(
      'BBB-2',
      country: 'BBB',
      neighbors: ['BBB-1', 'DDD-1'],
      troops: 70,
      gdp: 400,
    ),
    'CCC-1': polRegion(
      'CCC-1',
      country: 'CCC',
      neighbors: ['BBB-1'],
      troops: 80,
      gdp: 600,
    ),
    'DDD-1': polRegion(
      'DDD-1',
      country: 'DDD',
      neighbors: ['BBB-2'],
      troops: 120,
      gdp: 900,
    ),
  };
  base.addAll(regions);
  return WorldState(
    seed: seed,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': polCountry('AAA', gdp: 2000, army: 200),
      'BBB': polCountry('BBB', gdp: 800, army: 150),
      'CCC': polCountry('CCC', gdp: 600, army: 80),
      'DDD': polCountry('DDD', gdp: 900, army: 120, profile: dddProfile),
    },
    regions: base,
    news: const [],
    config: EconomyConfig.defaults,
    influence: influence,
    wars: wars,
    relations: relations,
  );
}

/// Игрок напал на BBB и удерживает BBB-1.
WorldState playerWinningWorld({
  int seed = 11,
  int day = 20,
  int influence = 10,
}) {
  final war = War.start(
    attackerId: 'AAA',
    defenderId: 'BBB',
    startDay: 0,
  ).copyWith(attackerVictories: 2);
  return politicsWorld(
    seed: seed,
    day: day,
    influence: influence,
    wars: [war],
    regions: {
      'BBB-1': polRegion(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'BBB-2', 'CCC-1'],
        troops: 60,
        gdp: 400,
        occupierId: 'AAA',
      ),
    },
  );
}

/// BBB напал на CCC; игрок в войне не участвует.
WorldState thirdPartyWarWorld({
  int seed = 11,
  int day = 20,
  int influence = 10,
}) {
  final war = War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0);
  return politicsWorld(seed: seed, day: day, influence: influence, wars: [war]);
}

void main() {
  group('осуждение войн', () {
    test('игрок осуждает нападение и портит отношения с агрессором', () {
      final state = thirdPartyWarWorld();
      final war = state.wars.first;
      final result = condemnWar(state, war.id, WarSide.attacker);

      expect(result.ok, isTrue);
      expect(result.state.influence, state.influence - 1);
      expect(relationBetween(result.state, 'AAA', 'BBB'), -15);
      expect(relationBetween(result.state, 'AAA', 'CCC'), 8);
      expect(warById(result.state, war.id)!.condemnedBy, contains('AAA'));
      expect(
        result.state.news.any((item) => item.title == 'Осуждение войны'),
        isTrue,
      );
    });

    test('нельзя осудить собственную сторону и осудить дважды', () {
      final state = thirdPartyWarWorld();
      final war = state.wars.first;
      final own = condemnWar(
        playerWinningWorld(),
        playerWinningWorld().wars.first.id,
        WarSide.attacker,
      );
      final twice = condemnWar(
        condemnWar(state, war.id, WarSide.attacker).state,
        war.id,
        WarSide.attacker,
      );

      expect(own.ok, isFalse);
      expect(own.message, contains('на которой вы воюете'));
      expect(twice.ok, isFalse);
      expect(twice.message, contains('уже осуждали'));
    });

    test('мир осуждает нападение игрока', () {
      final base = politicsWorld(
        relations: {
          relationKey('CCC', 'BBB'): 70,
          relationKey('DDD', 'BBB'): 70,
          relationKey('CCC', 'AAA'): -60,
          relationKey('DDD', 'AAA'): -60,
        },
      );
      WorldState? reacted;
      for (var seed = 0; seed < 40 && reacted == null; seed += 1) {
        final declared = declareWar(base.copyWith(seed: seed), 'BBB');
        if (!declared.ok || declared.warId == null) continue;
        final next = reactToNewWar(declared.state, declared.warId!);
        if (warById(next, declared.warId!)!.condemnedBy.isNotEmpty) {
          reacted = next;
        }
      }

      expect(reacted, isNotNull);
      final war = reacted!.wars.first;
      expect(war.condemnedBy, isNotEmpty);
      expect(war.condemnedBy, isNot(contains('AAA')));
      expect(
        reacted.news.any((item) => item.title == 'Ваше нападение осудили'),
        isTrue,
      );
      for (final id in war.condemnedBy) {
        expect(relationBetween(reacted, id, 'AAA'), lessThan(-60));
      }
    });

    test('осуждение повышает шанс репараций и сохраняется', () {
      final state = playerWinningWorld();
      final war = state.wars.first;
      final before = peaceAcceptanceChance(state, war, PeaceOffer.reparations);
      final condemned = state.copyWith(
        wars: [
          war.copyWith(defenderCondemnedBy: const ['CCC', 'DDD']),
        ],
      );
      final ownCondemned = state.copyWith(
        wars: [
          war.copyWith(condemnedBy: const ['CCC', 'DDD']),
        ],
      );
      final after = peaceAcceptanceChance(
        condemned,
        condemned.wars.first,
        PeaceOffer.reparations,
      );
      final ownPenalty = peaceAcceptanceChance(
        ownCondemned,
        ownCondemned.wars.first,
        PeaceOffer.reparations,
      );
      final decoded = SaveCodec.decode(SaveCodec.encode(condemned));

      expect(after, greaterThan(before));
      expect(ownPenalty, lessThan(before));
      expect(decoded.wars.first.defenderCondemnedBy, ['CCC', 'DDD']);
    });
  });

  group('требование прекратить огонь', () {
    test('сильное влияние останавливает войну без условий', () {
      final state = politicsWorld(
        wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
      );
      final war = state.wars.first;
      final result = demandCeasefire(state, war.id);

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.counterOffer, isFalse);
      expect(result.state.wars, isEmpty);
      expect(result.state.pendingPeace, isNull);
      expect(result.decision, isNotNull);
      expect(result.decision!.accepted, isTrue);
    });

    test('проигрывающий противник уступает занятые регионы', () {
      final state = playerWinningWorld();
      final war = state.wars.first;
      final result = demandCeasefire(state, war.id);
      final pending = result.state.pendingPeace;

      expect(result.accepted, isTrue);
      expect(result.counterOffer, isTrue);
      expect(pending, isNotNull);
      expect(pending!.kind, PeaceProposalKind.ceasefireCounter);
      expect(pending.cededToId, 'AAA');
      expect(pending.cededRegionIds, ['BBB-1']);

      final accepted = acceptAiPeaceOffer(result.state);
      expect(accepted.ok, isTrue);
      expect(accepted.state.wars, isEmpty);
      expect(accepted.state.regions['BBB-1']!.ownerId, 'AAA');
      expect(accepted.state.regions['BBB-1']!.isOccupied, isFalse);
    });

    test('побеждающий противник соглашается только на свои условия', () {
      final war = War.start(
        attackerId: 'BBB',
        defenderId: 'AAA',
        startDay: 0,
      ).copyWith(attackerVictories: 3);
      final state = politicsWorld(
        day: 60,
        wars: [war],
        regions: {
          'AAA-2': polRegion(
            'AAA-2',
            country: 'AAA',
            neighbors: ['AAA-1'],
            troops: 40,
            gdp: 800,
            occupierId: 'BBB',
          ),
        },
      );
      final result = demandCeasefire(state, war.id);
      final pending = result.state.pendingPeace;

      expect(result.accepted, isTrue);
      expect(result.counterOffer, isTrue);
      expect(pending!.cededToId, 'BBB');
      expect(pending.cededRegionIds, ['AAA-2']);

      final rejected = rejectAiPeaceOffer(result.state);
      expect(rejected.wars, hasLength(1));
      expect(rejected.regions['AAA-2']!.ownerId, 'AAA');
    });

    test('слабое влияние не останавливает войну', () {
      final war = War.start(
        attackerId: 'BBB',
        defenderId: 'AAA',
        startDay: 0,
      ).copyWith(attackerVictories: 3);
      final state = politicsWorld(influence: 2, wars: [war]);
      final result = demandCeasefire(state, war.id);

      expect(result.ok, isTrue);
      expect(result.accepted, isFalse);
      expect(result.state.wars, hasLength(1));
      expect(result.state.pendingPeace, isNull);
      expect(result.decision!.accepted, isFalse);
    });

    test('требование можно повторить только через 10 дней', () {
      final war = War.start(
        attackerId: 'BBB',
        defenderId: 'AAA',
        startDay: 0,
      ).copyWith(attackerVictories: 3);
      final state = politicsWorld(influence: 4, wars: [war]);
      final first = demandCeasefire(state, war.id);
      final again = demandCeasefire(first.state, war.id);
      final later = demandCeasefire(
        first.state.copyWith(day: first.state.day + 10),
        war.id,
      );

      expect(first.accepted, isFalse);
      expect(first.state.wars, hasLength(1));
      expect(again.ok, isFalse);
      expect(again.message, contains('подождите'));
      expect(later.ok, isTrue);
      expect(later.state.influence, 0);
    });

    test('без очков влияния требование недоступно', () {
      final state = thirdPartyWarWorld(influence: 1);
      final result = demandCeasefire(state, state.wars.first.id);

      expect(result.ok, isFalse);
      expect(result.message, contains('влияния'));
      expect(result.state.influence, 1);
    });

    test('игрок выступает посредником в чужой войне', () {
      final state = thirdPartyWarWorld();
      final result = demandCeasefire(state, state.wars.first.id);

      expect(result.ok, isTrue);
      expect(result.accepted, isTrue);
      expect(result.state.wars, isEmpty);
      expect(relationBetween(result.state, 'AAA', 'BBB'), 8);
      expect(relationBetween(result.state, 'AAA', 'CCC'), 8);
    });
  });

  group('посредники и политический торг', () {
    test('посредник предлагает игроку мирный план с бонусом', () {
      var state = playerWinningWorld().copyWith(
        relations: {
          relationKey('DDD', 'AAA'): 60,
          relationKey('DDD', 'BBB'): 20,
        },
      );
      state = state.copyWith(
        wars: [
          state.wars.first.copyWith(defenderVictories: 3, attackerVictories: 0),
        ],
      );

      PendingPeace? plan;
      for (var day = 20; day < 200 && plan == null; day += 1) {
        plan = maybeAiMediation(state.copyWith(day: day)).pendingPeace;
      }

      expect(plan, isNotNull);
      expect(plan!.kind, PeaceProposalKind.mediatorPlan);
      expect(plan.mediatorId, 'DDD');
      expect(plan.fromCountryId, 'BBB');
      expect(plan.sweetener, 'trade');
      expect(plan.text, contains('Посредник'));

      final accepted = acceptAiPeaceOffer(
        state.copyWith(day: 40, pendingPeace: plan),
      );
      expect(accepted.ok, isTrue);
      expect(accepted.state.wars, isEmpty);
      expect(
        hasTreaty(accepted.state, 'AAA', 'DDD', TreatyType.tradeAgreement),
        isTrue,
      );
      expect(relationBetween(accepted.state, 'AAA', 'DDD'), 70);
    });

    test('отказ от плана посредника портит отношения с ним', () {
      final state = thirdPartyWarWorld();
      final pending = PendingPeace(
        warId: state.wars.first.id,
        fromCountryId: 'BBB',
        day: state.day,
        offer: PeaceOffer.whitePeace,
        kind: PeaceProposalKind.mediatorPlan,
        mediatorId: 'DDD',
        sweetener: 'aid',
        text: 'План',
      );
      final result = rejectAiPeaceOffer(state.copyWith(pendingPeace: pending));

      expect(result.pendingPeace, isNull);
      expect(result.wars, hasLength(1));
      expect(relationBetween(result, 'AAA', 'DDD'), -5);
    });

    test('третья страна мирит воюющие страны ИИ', () {
      var state = thirdPartyWarWorld(day: 25).copyWith(
        relations: {
          relationKey('DDD', 'BBB'): 40,
          relationKey('DDD', 'CCC'): 40,
        },
      );

      for (var day = 25; day < 400 && state.wars.isNotEmpty; day += 1) {
        state = aiMediateWars(state.copyWith(day: day));
      }

      expect(state.wars, isEmpty);
      expect(
        state.news.any((item) => item.title == 'Мир по посредничеству'),
        isTrue,
      );
    });

    test('проигрывающий ИИ предлагает уступить свои регионы', () {
      final war = War.start(
        attackerId: 'AAA',
        defenderId: 'BBB',
        startDay: 0,
      ).copyWith(attackerVictories: 16);
      final state = politicsWorld(
        day: 40,
        wars: [war],
        regions: {
          'BBB-1': polRegion(
            'BBB-1',
            country: 'BBB',
            neighbors: ['AAA-1', 'BBB-2', 'CCC-1'],
            troops: 80,
            gdp: 300,
          ),
          'BBB-2': polRegion(
            'BBB-2',
            country: 'BBB',
            neighbors: ['BBB-1', 'BBB-3', 'DDD-1'],
            troops: 70,
            gdp: 400,
          ),
          'BBB-3': polRegion(
            'BBB-3',
            country: 'BBB',
            neighbors: ['BBB-2'],
            troops: 0,
            gdp: 200,
          ),
        },
      );
      final next = maybeAiPeaceOffer(state);
      final pending = next.pendingPeace;

      expect(pending, isNotNull);
      expect(pending!.offer, PeaceOffer.whitePeace);
      expect(pending.cededToId, 'AAA');
      expect(pending.cededRegionIds, ['BBB-1']);
      expect(pending.text, contains('уступить'));

      final accepted = acceptAiPeaceOffer(next);
      for (final regionId in pending.cededRegionIds) {
        expect(accepted.state.regions[regionId]!.ownerId, 'AAA');
        expect(accepted.state.regions[regionId]!.troops, 0);
      }
      expect(accepted.state.wars, isEmpty);
      expect(accepted.state.regions['BBB-2']!.ownerId, 'BBB');
    });

    test('предложение мира с условиями переживает сохранение', () {
      final state = demandCeasefire(
        playerWinningWorld(),
        playerWinningWorld().wars.first.id,
      ).state;
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.pendingPeace, isNotNull);
      expect(decoded.pendingPeace!.kind, PeaceProposalKind.ceasefireCounter);
      expect(decoded.pendingPeace!.cededRegionIds, ['BBB-1']);
      expect(decoded.pendingPeace!.cededToId, 'AAA');
      expect(decoded.wars.first.lastCeasefireDemandDay, state.day);
    });
  });
}
