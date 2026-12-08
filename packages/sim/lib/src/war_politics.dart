import 'dart:math' as math;

import 'ai_log.dart';
import 'alliances.dart';
import 'army_orders.dart';
import 'decisions.dart';
import 'diplomacy.dart';
import 'mobilization.dart';
import 'models.dart';
import 'politics.dart';
import 'rng.dart';
import 'war.dart';

/// Сколько очков влияния стоит требование прекратить огонь.
const int ceasefireInfluenceCost = 2;

/// Сколько дней должно пройти между требованиями по одной войне.
const int ceasefireDemandCooldownDays = 10;

/// Порог, с которого ИИ соглашается прекратить огонь.
const int ceasefireThreshold = 30;

/// Сколько стран максимум осуждают одну войну.
const int maxCondemnationsPerWar = 6;

/// Сколько дней между мирными планами посредников по одной войне.
const int mediationCooldownDays = 20;

/// Минимальная длительность войны, с которой посредники начинают действовать.
const int mediationMinWarDays = 10;

class WarPoliticsOutcome {
  const WarPoliticsOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.decision,
    this.decisionBy = '',
    this.counterOffer = false,
  });

  final WorldState state;
  final bool ok;

  /// ИИ согласился с требованием.
  final bool accepted;
  final String message;

  /// Подробное объяснение решения ИИ для официального письма.
  final DiplomaticDecision? decision;

  /// Страна, приславшая решение; пусто — решения нет.
  final String decisionBy;

  /// ИИ согласился, но на условиях: игроку пришло предложение мира.
  final bool counterOffer;
}

const int _maxNews = 80;

String _name(WorldState state, String id) => state.countries[id]?.name ?? id;

WarPoliticsOutcome _fail(WorldState state, String message) =>
    WarPoliticsOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: message,
    );

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.normal,
}) {
  return state.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: title,
        body: body,
        type: 'war',
        importance: importance,
      ),
      ...state.news,
    ].take(_maxNews).toList(growable: false),
  );
}

WorldState _changeRelationBetween(
  WorldState state,
  String a,
  String b,
  int delta,
) {
  final key = relationKey(a, b);
  final value = (relationBetween(state, a, b) + delta).clamp(-100, 100).toInt();
  return state.copyWith(relations: {...state.relations, key: value});
}

WorldState _updateCountry(
  WorldState state,
  String countryId,
  CountryState Function(CountryState country) update,
) {
  final country = state.countries[countryId];
  if (country == null) return state;
  return state.copyWith(
    countries: {...state.countries, countryId: update(country)},
  );
}

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final existing in state.wars)
        if (existing.id == war.id) war else existing,
    ],
  );
}

String _regionNames(WorldState state, Iterable<String> regionIds) =>
    regionIds.map((id) => state.regions[id]?.name ?? id).join(', ');

// --- Осуждение войн ---------------------------------------------------------

/// Игрок публично осуждает одну из сторон войны.
WarPoliticsOutcome condemnWar(WorldState state, String warId, WarSide side) {
  final war = warById(state, warId);
  if (war == null) return _fail(state, 'Война не найдена');
  final playerId = state.playerCountryId;
  final target = side == WarSide.attacker ? war.attackerId : war.defenderId;
  final other = side == WarSide.attacker ? war.defenderId : war.attackerId;
  if (war.sideOf(playerId).contains(target)) {
    return _fail(state, 'Нельзя осудить сторону, на которой вы воюете');
  }
  if (state.influence < 1) return _fail(state, 'Нужно 1 очко влияния');
  final already = side == WarSide.attacker
      ? war.condemnedBy
      : war.defenderCondemnedBy;
  if (already.contains(playerId)) {
    return _fail(state, 'Вы уже осуждали эту сторону');
  }

  var next = state.copyWith(influence: state.influence - 1);
  next = _changeRelationBetween(next, playerId, target, -15);
  next = _changeRelationBetween(next, playerId, other, 8);
  next = _updateCountry(
    next,
    playerId,
    (country) =>
        country.copyWith(stability: (country.stability + 2).clamp(0.0, 100.0)),
  );
  next = _updateCountry(
    next,
    target,
    (country) => country.copyWith(
      stability: (country.stability - 1.5).clamp(0.0, 100.0),
    ),
  );
  final updated = side == WarSide.attacker
      ? war.copyWith(condemnedBy: [...war.condemnedBy, playerId])
      : war.copyWith(
          defenderCondemnedBy: [...war.defenderCondemnedBy, playerId],
        );
  next = _replaceWar(next, updated);

  final targetName = _name(state, target);
  final otherName = _name(state, other);
  final body = side == WarSide.attacker
      ? 'Вы осудили нападение $targetName на $otherName.'
      : 'Вы осудили действия $targetName в войне против $otherName.';
  next = _withNews(
    next,
    title: 'Осуждение войны',
    body: body,
    importance: NewsImportance.major,
  );
  return WarPoliticsOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: '$body Отношения с $targetName: −15, с $otherName: +8.',
  );
}

/// Реакция мира на только что начавшуюся войну: всеобщая мобилизация
/// воюющих стран, осуждение и санкции.
WorldState reactToNewWar(WorldState state, String warId) {
  final war = warById(state, warId);
  if (war == null) return state;
  var next = _mobilizeWarSides(state, war);
  // Если игрок заранее собрал фронт у границы, объявление войны превращает
  // этот «домашний» фронт в боевой, не переставляя войска.
  if (war.involves(state.playerCountryId)) {
    next = bindDeclaredFrontToWar(
      next,
      countryId: state.playerCountryId,
      warId: war.id,
      objectiveRegionId: war.goal?.regionId ?? '',
    );
  }
  // Война начинается не с бумажного объявления: обе стороны сразу
  // подтягивают войска к линии соприкосновения.
  for (final id in {
    war.attackerId,
    war.defenderId,
    ...war.attackerAllies,
    ...war.defenderAllies,
  }) {
    if (id == state.playerCountryId) continue;
    next = deployArmyToWarFronts(next, id, emergency: true);
  }
  next = _condemnAttacker(next, war, maxCount: 5);
  // Институты голосуют по коллективным санкциям против агрессора.
  for (final alliance in next.alliances) {
    if (alliance.type != AllianceType.military) continue;
    if (alliance.institution.isEmpty) continue;
    if (alliance.involves(war.attackerId)) continue;
    next = runInstitutionSanctionVote(next, alliance.id, war.attackerId);
  }
  return next;
}

WorldState _mobilizeWarSides(WorldState state, War war) {
  var next = state;
  final ids = <String>{
    war.attackerId,
    war.defenderId,
    ...war.attackerAllies,
    ...war.defenderAllies,
  };
  final mobilized = <String>[];
  for (final id in ids) {
    if (id == state.playerCountryId) continue;
    final before = next.countries[id]?.mobilization;
    next = mobilizeCountry(
      next,
      id,
      target: MobilizationLevel.full,
      withNews: false,
      ignoreCooldown: true,
    );
    final after = next.countries[id]?.mobilization;
    if (before != null && after != null && after.index > before.index) {
      mobilized.add(next.countries[id]?.name ?? id);
    }
  }
  if (mobilized.isEmpty) return next;
  return _withNews(
    next,
    title: 'Всеобщая мобилизация',
    body:
        'С началом войны всеобщую мобилизацию объявили: '
        '${mobilized.join(', ')}.',
    importance: NewsImportance.breaking,
  );
}

/// Новые осуждения в идущих войнах: по одному за раз, не каждый день.
WorldState advanceWarPolitics(WorldState state) {
  var next = state;
  for (final war in state.wars) {
    if (war.condemnedBy.length >= maxCondemnationsPerWar) continue;
    if (random01(state.seed, state.day, 'condemn-daily|${war.id}') >= 0.05) {
      continue;
    }
    final current = warById(next, war.id);
    if (current == null) continue;
    next = _condemnAttacker(next, current, maxCount: 1);
  }
  return next;
}

WorldState _condemnAttacker(
  WorldState state,
  War war, {
  required int maxCount,
}) {
  final attacker = state.countries[war.attackerId];
  final defender = state.countries[war.defenderId];
  if (attacker == null || defender == null) return state;

  final candidates = <CountryState>[];
  for (final country in state.countries.values) {
    final id = country.id;
    if (war.involves(id) || id == state.playerCountryId) continue;
    if (war.condemnedBy.contains(id)) continue;
    if (country.aiProfile == AiProfile.isolationist) continue;
    final relationDefender = relationBetween(state, id, war.defenderId);
    final relationAttacker = relationBetween(state, id, war.attackerId);
    var chance = 0.12;
    if (relationDefender >= 20) chance += 0.2;
    if (relationDefender >= 50) chance += 0.2;
    if (relationAttacker <= -30) chance += 0.2;
    if (relationAttacker <= -60) chance += 0.15;
    chance += switch (country.aiProfile) {
      AiProfile.defender => 0.15,
      AiProfile.trader => 0.05,
      AiProfile.opportunist => 0.0,
      AiProfile.aggressor => -0.1,
      AiProfile.isolationist => -1.0,
    };
    if (chance <= 0) continue;
    if (random01(state.seed, state.day, 'condemn|$id|${war.id}') >= chance) {
      continue;
    }
    candidates.add(country);
  }
  if (candidates.isEmpty) return state;
  candidates.sort((a, b) {
    final byGdp = b.gdp.compareTo(a.gdp);
    if (byGdp != 0) return byGdp;
    return a.id.compareTo(b.id);
  });
  final chosen = candidates.take(maxCount).toList(growable: false);

  var next = state;
  final sanctioners = <String>[];
  for (final country in chosen) {
    next = _changeRelationBetween(next, country.id, war.attackerId, -10);
    next = _changeRelationBetween(next, country.id, war.defenderId, 5);
    next = recordAiDecision(
      next,
      countryId: country.id,
      action: 'condemn',
      targetId: war.attackerId,
      summary:
          '${country.name} осудила нападение на '
          '${_name(next, war.defenderId)}.',
      factors: [
        AiDecisionFactor(
          'Отношения с жертвой',
          relationBetween(next, country.id, war.defenderId) ~/ 5,
        ),
        AiDecisionFactor(
          'Отношения с агрессором',
          -(relationBetween(next, country.id, war.attackerId) ~/ 5),
        ),
        AiDecisionFactor('Профиль', country.aiProfile.index),
      ],
    );
    final strongEnough = country.gdp >= attacker.gdp * 0.9;
    final roll = random01(
      state.seed,
      state.day,
      'condemn-sanction|${country.id}|${war.id}',
    );
    if (strongEnough &&
        roll < 0.35 &&
        !hasSanctionsBy(next, country.id, war.attackerId)) {
      final severity = country.gdp >= attacker.gdp * 3
          ? 3
          : country.gdp >= attacker.gdp * 2
          ? 2
          : 1;
      next = breakAllianceBetween(next, country.id, war.attackerId);
      next = next.copyWith(
        sanctions: [
          ...next.sanctions,
          Sanction(
            senderId: country.id,
            targetId: war.attackerId,
            startDay: next.day,
            expiresDay: next.day + 365,
            severity: severity,
          ),
        ],
      );
      sanctioners.add(country.name);

      // Коалиционные санкции: союзники санкционера с враждебным
      // отношением к агрессору присоединяются к ограничениям.
      var coalitionAdded = 0;
      for (final alliance in state.alliances) {
        if (coalitionAdded >= 5) break;
        if (!alliance.involves(country.id)) continue;
        for (final memberId in alliance.members) {
          if (coalitionAdded >= 5) break;
          if (memberId == country.id || memberId == war.attackerId) continue;
          final member = next.countries[memberId];
          if (member == null ||
              member.collapsed ||
              !member.sovereign ||
              hasSanctionsBy(next, memberId, war.attackerId) ||
              sameMilitaryAlliance(next, memberId, war.attackerId) ||
              relationBetween(next, memberId, war.attackerId) > -20) {
            continue;
          }
          next = next.copyWith(
            sanctions: [
              ...next.sanctions,
              Sanction(
                senderId: memberId,
                targetId: war.attackerId,
                startDay: next.day,
                expiresDay: next.day + 365,
                severity: 1,
              ),
            ],
          );
          sanctioners.add(member.name);
          coalitionAdded += 1;
        }
      }
    }
  }
  next = _updateCountry(
    next,
    war.attackerId,
    (country) => country.copyWith(
      stability: (country.stability - math.min(4, chosen.length.toDouble()))
          .clamp(0.0, 100.0),
    ),
  );
  final current = warById(next, war.id);
  if (current == null) return next;
  next = _replaceWar(
    next,
    current.copyWith(
      condemnedBy: [
        ...current.condemnedBy,
        ...chosen.map((country) => country.id),
      ],
    ),
  );

  final names = chosen.map((country) => country.name).join(', ');
  final sanctionsText = sanctioners.isEmpty
      ? ''
      : ' Санкции ввели: ${sanctioners.join(', ')}.';
  if (war.attackerId == state.playerCountryId) {
    return _withNews(
      next,
      title: 'Ваше нападение осудили',
      body:
          'Нападение на ${defender.name} осудили: $names. '
          'Отношения с ними ухудшились.$sanctionsText',
      importance: NewsImportance.breaking,
    );
  }
  return _withNews(
    next,
    title: 'Реакция мира',
    body:
        'Нападение ${attacker.name} на ${defender.name} осудили: $names.'
        '$sanctionsText',
    importance: NewsImportance.major,
  );
}

// --- Требование прекратить огонь -------------------------------------------

/// Оценка, с которой ИИ соглашается прекратить войну по требованию.
DiplomaticDecision ceasefireDecision(
  WorldState state,
  War war,
  String demanderId,
  String targetId,
) {
  final target = state.countries[targetId];
  if (target == null) {
    return const DiplomaticDecision(
      accepted: false,
      score: 0,
      threshold: ceasefireThreshold,
      factors: [DecisionFactor('Страна не найдена', -100)],
    );
  }

  final factors = <DecisionFactor>[];
  if (demanderId == state.playerCountryId) {
    factors.add(DecisionFactor('Ваше влияние', state.influence * 4));
  } else {
    final ratio =
        ((state.countries[demanderId]?.gdp ?? 0) / math.max(target.gdp, 0.1))
            .clamp(0.0, 2.0);
    factors.add(DecisionFactor('Вес посредника', (ratio * 10).round()));
  }

  final targetScore = warScoreFor(state, war, targetId);
  if (targetScore != 0) {
    factors.add(DecisionFactor('Ход войны', (-targetScore * 0.3).round()));
  }
  final relation = relationBetween(state, demanderId, targetId);
  if (relation != 0) {
    factors.add(DecisionFactor('Отношения', relation ~/ 3));
  }
  final days = state.day - war.startDay;
  final fatigue =
      math.min(25, days ~/ 3) +
      ((60 - target.stability).clamp(0.0, 60.0) / 4).round();
  if (fatigue > 0) {
    factors.add(DecisionFactor('Усталость от войны', fatigue));
  }
  final condemned = war.isAttackerSide(targetId)
      ? war.condemnedBy.length
      : war.defenderCondemnedBy.length;
  if (condemned > 0) {
    factors.add(
      DecisionFactor(
        'Осуждение третьими странами',
        math.min(18, condemned * 6),
      ),
    );
  }
  final profile = switch (target.aiProfile) {
    AiProfile.aggressor => -12,
    AiProfile.defender => 8,
    AiProfile.trader => 10,
    AiProfile.opportunist => 0,
    AiProfile.isolationist => 4,
  };
  if (profile != 0) {
    factors.add(
      DecisionFactor(
        'Профиль: ${target.aiProfile.label.toLowerCase()}',
        profile,
      ),
    );
  }
  final crisis = politicalCrisisSeverity(state, targetId);
  if (crisis > 0) {
    factors.add(DecisionFactor('Политический кризис', (crisis * 0.3).round()));
  }
  factors.add(
    DecisionFactor(
      'Внутренние политические колебания',
      randomInt(
        state.seed,
        state.day,
        'ceasefire|${war.id}|$demanderId|$targetId',
        -4,
        4,
      ),
    ),
  );

  final score = factors.fold<int>(0, (sum, factor) => sum + factor.weight);
  return DiplomaticDecision(
    accepted: score >= ceasefireThreshold,
    score: score,
    threshold: ceasefireThreshold,
    factors: factors,
  );
}

/// Игрок требует прекратить войну: свою или чужую.
WarPoliticsOutcome demandCeasefire(WorldState state, String warId) {
  final war = warById(state, warId);
  if (war == null) return _fail(state, 'Война не найдена');
  if (state.influence < ceasefireInfluenceCost) {
    return _fail(state, 'Нужно $ceasefireInfluenceCost очка влияния');
  }
  final since = state.day - war.lastCeasefireDemandDay;
  if (war.lastCeasefireDemandDay >= 0 && since < ceasefireDemandCooldownDays) {
    return _fail(
      state,
      'Требование уже выдвигалось: подождите ещё '
      '${ceasefireDemandCooldownDays - since} дн.',
    );
  }

  final playerId = state.playerCountryId;
  // Решение ИИ принимается по влиянию до списания: игрок опирается на весь
  // накопленный ресурс, а не на остаток после оплаты требования.
  final outcome = war.involves(playerId)
      ? _demandFromEnemy(state, war)
      : _mediateWar(state, war);

  var next = outcome.state.copyWith(
    influence: state.influence - ceasefireInfluenceCost,
  );
  final updated = warById(next, warId);
  if (updated != null) {
    next = _replaceWar(
      next,
      updated.copyWith(lastCeasefireDemandDay: state.day),
    );
  }
  return WarPoliticsOutcome(
    state: next,
    ok: true,
    accepted: outcome.accepted,
    message: outcome.message,
    decision: outcome.decision,
    decisionBy: outcome.decisionBy,
    counterOffer: outcome.counterOffer,
  );
}

WarPoliticsOutcome _demandFromEnemy(WorldState state, War war) {
  final playerId = state.playerCountryId;
  final target = war.opponentLeaderOf(playerId);
  final decision = ceasefireDecision(state, war, playerId, target);
  final targetName = _name(state, target);

  if (!decision.accepted) {
    var next = _changeRelationBetween(state, playerId, target, -5);
    next = _withNews(
      next,
      title: 'Требование отвергнуто',
      body: '$targetName отвергла требование прекратить огонь.',
    );
    return WarPoliticsOutcome(
      state: next,
      ok: true,
      accepted: false,
      message: '$targetName отвергла требование прекратить огонь.',
      decision: decision,
      decisionBy: target,
    );
  }

  final targetScore = warScoreFor(state, war, target);
  final playerSide = war.sideOf(playerId).toSet();
  final targetSide = war.sideOf(target).toSet();
  final targetHeld = state.regions.values
      .where(
        (region) =>
            playerSide.contains(region.ownerId) &&
            targetSide.contains(region.controllerId),
      )
      .toList(growable: false);
  final playerHeld = state.regions.values
      .where(
        (region) =>
            region.ownerId == target &&
            playerSide.contains(region.controllerId),
      )
      .toList(growable: false);

  if (targetScore > 15 && targetHeld.isNotEmpty) {
    final ceded = targetHeld.map((region) => region.id).toList(growable: false);
    final names = _regionNames(state, ceded);
    final text =
        'Мы согласны прекратить огонь, но оставляем за собой занятые '
        'регионы: $names.';
    var next = state.copyWith(
      pendingPeace: PendingPeace(
        warId: war.id,
        fromCountryId: target,
        day: state.day,
        offer: PeaceOffer.whitePeace,
        kind: PeaceProposalKind.ceasefireCounter,
        cededRegionIds: ceded,
        cededToId: target,
        text: text,
      ),
    );
    next = _withNews(
      next,
      title: 'Условие прекращения огня',
      body: '$targetName готова прекратить огонь, но требует регионы: $names.',
      importance: NewsImportance.major,
    );
    return WarPoliticsOutcome(
      state: next,
      ok: true,
      accepted: true,
      counterOffer: true,
      message:
          '$targetName согласна прекратить огонь, но требует оставить за '
          'собой регионы: $names.',
      decision: decision,
    );
  }

  if (targetScore < -15 && playerHeld.isNotEmpty && decision.margin >= 12) {
    final ceded = playerHeld.map((region) => region.id).toList(growable: false);
    final names = _regionNames(state, ceded);
    final text =
        'Мы согласны прекратить огонь и признать ваши права на занятые '
        'регионы: $names.';
    var next = state.copyWith(
      pendingPeace: PendingPeace(
        warId: war.id,
        fromCountryId: target,
        day: state.day,
        offer: PeaceOffer.whitePeace,
        kind: PeaceProposalKind.ceasefireCounter,
        cededRegionIds: ceded,
        cededToId: playerId,
        text: text,
      ),
    );
    next = _withNews(
      next,
      title: 'Условие прекращения огня',
      body: '$targetName готова прекратить огонь и уступить регионы: $names.',
      importance: NewsImportance.major,
    );
    return WarPoliticsOutcome(
      state: next,
      ok: true,
      accepted: true,
      counterOffer: true,
      message:
          '$targetName согласна прекратить огонь и признать ваши права на '
          'регионы: $names.',
      decision: decision,
    );
  }

  final next = endWar(
    state,
    war,
    title: 'Прекращение огня',
    body:
        '${_name(state, playerId)} потребовала прекратить войну, и '
        '$targetName согласилась.',
  );
  return WarPoliticsOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: '$targetName согласилась прекратить огонь. Война завершена.',
    decision: decision,
  );
}

WarPoliticsOutcome _mediateWar(WorldState state, War war) {
  final playerId = state.playerCountryId;
  final attackerDecision = ceasefireDecision(
    state,
    war,
    playerId,
    war.attackerId,
  );
  final defenderDecision = ceasefireDecision(
    state,
    war,
    playerId,
    war.defenderId,
  );
  final attackerName = _name(state, war.attackerId);
  final defenderName = _name(state, war.defenderId);

  if (attackerDecision.accepted && defenderDecision.accepted) {
    var next = endWar(
      state,
      war,
      title: 'Мир по посредничеству',
      body:
          'По требованию ${_name(state, playerId)} $attackerName и '
          '$defenderName прекратили войну.',
    );
    next = _changeRelationBetween(next, playerId, war.attackerId, 8);
    next = _changeRelationBetween(next, playerId, war.defenderId, 8);
    next = _updateCountry(
      next,
      playerId,
      (country) => country.copyWith(
        stability: (country.stability + 2).clamp(0.0, 100.0),
      ),
    );
    return WarPoliticsOutcome(
      state: next,
      ok: true,
      accepted: true,
      message: 'Обе стороны приняли ваше посредничество. Война завершена.',
      decision: attackerDecision,
    );
  }

  var next = state;
  if (!attackerDecision.accepted) {
    next = _changeRelationBetween(next, playerId, war.attackerId, -3);
  }
  if (!defenderDecision.accepted) {
    next = _changeRelationBetween(next, playerId, war.defenderId, -3);
  }
  final refused = !attackerDecision.accepted && !defenderDecision.accepted
      ? 'Обе стороны'
      : !attackerDecision.accepted
      ? attackerName
      : defenderName;
  next = _withNews(
    next,
    title: 'Посредничество отвергнуто',
    body: '$refused отказались прекратить войну по вашему требованию.',
  );
  return WarPoliticsOutcome(
    state: next,
    ok: true,
    accepted: false,
    message: '$refused отказались прекратить войну.',
    decision: !attackerDecision.accepted ? attackerDecision : defenderDecision,
    decisionBy: !attackerDecision.accepted ? war.attackerId : war.defenderId,
  );
}

// --- Посредники -------------------------------------------------------------

String? _pickMediator(
  WorldState state,
  War war,
  String a,
  String b, {
  int minRelationA = 30,
  int minRelationB = 0,
}) {
  String? best;
  var bestRelation = -1000;
  for (final country in state.countries.values) {
    final id = country.id;
    if (war.involves(id) || id == a || id == b) continue;
    if (id == state.playerCountryId) continue;
    if (country.aiProfile == AiProfile.aggressor ||
        country.aiProfile == AiProfile.isolationist) {
      continue;
    }
    if (warBetween(state, id, a) != null || warBetween(state, id, b) != null) {
      continue;
    }
    final relationA = relationBetween(state, id, a);
    if (relationA < minRelationA) continue;
    if (relationBetween(state, id, b) < minRelationB) continue;
    if (relationA > bestRelation) {
      bestRelation = relationA;
      best = id;
    }
  }
  return best;
}

String _sweetenerText(String sweetener) {
  return switch (sweetener) {
    'trade' => 'подписывает с вами торговое соглашение',
    'sanctions' => 'снимает санкции против вас',
    _ => 'направляет вам экономическую помощь',
  };
}

/// Посредник предлагает игроку мирный план с бонусом за согласие.
WorldState maybeAiMediation(WorldState state) {
  if (state.gameEnd != null || state.pendingPeace != null) return state;
  final playerId = state.playerCountryId;

  for (final war in state.wars) {
    if (!war.involves(playerId)) continue;
    // Пока игрок уже ведёт переговоры по этой войне, посредник не
    // открывает второй параллельный диалог.
    if (state.negotiations.any(
      (session) => session.isOpen && session.warId == war.id,
    )) {
      continue;
    }
    if (state.day - war.startDay < mediationMinWarDays) continue;
    final since = state.day - war.lastMediationDay;
    if (war.lastMediationDay >= 0 && since < mediationCooldownDays) continue;
    final score = warScoreFor(state, war, playerId);
    if (score >= 60) continue;
    if (random01(state.seed, state.day, 'mediate|${war.id}') >= 0.05) continue;

    final enemy = war.opponentLeaderOf(playerId);
    final mediatorId = _pickMediator(state, war, playerId, enemy);
    if (mediatorId == null) continue;
    final mediator = state.countries[mediatorId]!;
    final enemyName = _name(state, enemy);

    final sweetener = hasSanctionsBy(state, mediatorId, playerId)
        ? 'sanctions'
        : mediator.aiProfile == AiProfile.trader ||
              relationBetween(state, mediatorId, playerId) >= 50
        ? 'trade'
        : 'aid';
    final winning = score >= 30;
    final offer = winning ? PeaceOffer.capitulate : PeaceOffer.whitePeace;
    final friendly = war.sideOf(playerId).toSet();
    final playerHeld = winning
        ? state.regions.values
              .where(
                (region) =>
                    region.ownerId == enemy &&
                    friendly.contains(region.controllerId),
              )
              .toList(growable: false)
        : const <RegionState>[];
    final ceded = playerHeld.map((region) => region.id).toList(growable: false);

    final parts = <String>[
      if (winning) '$enemyName выплачивает репарации',
      '$enemyName прекращает огонь',
      if (ceded.isNotEmpty)
        'и признаёт ваши права на регионы: ${_regionNames(state, ceded)}',
    ];
    final text =
        'Посредник ${mediator.name} предлагает план: ${parts.join(' ')}. '
        'В обмен на ваше согласие посредник ${_sweetenerText(sweetener)}.';

    var next = _replaceWar(state, war.copyWith(lastMediationDay: state.day));
    next = next.copyWith(
      pendingPeace: PendingPeace(
        warId: war.id,
        fromCountryId: enemy,
        day: state.day,
        offer: offer,
        kind: PeaceProposalKind.mediatorPlan,
        cededRegionIds: ceded,
        cededToId: ceded.isEmpty ? '' : playerId,
        mediatorId: mediatorId,
        sweetener: sweetener,
        text: text,
      ),
    );
    return _withNews(
      next,
      title: 'Мирный план посредника',
      body:
          '${mediator.name} предлагает план урегулирования войны с $enemyName.',
      importance: NewsImportance.major,
    );
  }
  return state;
}

/// Третьи страны выступают посредниками в войнах между странами ИИ.
WorldState aiMediateWars(WorldState state) {
  var next = state;
  for (final war in state.wars) {
    if (war.involves(state.playerCountryId)) continue;
    if (state.day - war.startDay < 20) continue;
    final since = state.day - war.lastMediationDay;
    if (war.lastMediationDay >= 0 && since < mediationCooldownDays) continue;
    if (random01(state.seed, state.day, 'ai-mediate|${war.id}') >= 0.04) {
      continue;
    }
    final mediatorId = _pickMediator(
      next,
      war,
      war.attackerId,
      war.defenderId,
      minRelationA: 20,
      minRelationB: 20,
    );
    if (mediatorId == null) continue;
    // Посредник не заканчивает войну в одностороннем порядке: нужен
    // взаимный тупик или истощение обеих сторон.
    final attackerScore = warScoreFor(next, war, war.attackerId);
    final defenderScore = warScoreFor(next, war, war.defenderId);
    final attackerExhaustion = warExhaustion(next, war, war.attackerId);
    final defenderExhaustion = warExhaustion(next, war, war.defenderId);
    final exhausted = attackerExhaustion >= 0.45 && defenderExhaustion >= 0.45;
    final stalemate =
        state.day - war.startDay >= 120 &&
        attackerScore.abs() < 15 &&
        defenderScore.abs() < 15;
    if (!exhausted && !stalemate) continue;
    final current = warById(next, war.id);
    if (current == null) continue;
    final mediatorName = _name(next, mediatorId);
    next = endWar(
      next,
      current,
      title: 'Мир по посредничеству',
      body:
          '$mediatorName выступила посредником: ${_name(next, war.attackerId)} '
          'и ${_name(next, war.defenderId)} прекратили войну.',
      importance: NewsImportance.normal,
    );
    next = _changeRelationBetween(next, mediatorId, war.attackerId, 5);
    next = _changeRelationBetween(next, mediatorId, war.defenderId, 5);
  }
  return next;
}
