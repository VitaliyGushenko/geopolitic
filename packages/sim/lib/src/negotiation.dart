import 'dart:math' as math;

import 'diplomacy.dart';
import 'memory.dart';
import 'models.dart';
import 'politics.dart';
import 'pows.dart';
import 'resources.dart';
import 'war.dart';

/// Результат переговорного шага.
class NegotiationOutcome {
  const NegotiationOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.session,
    this.counter,
    this.factors = const [],
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
  final NegotiationSession? session;
  final Deal? counter;
  final List<DiplomaticDecisionFactor> factors;
}

/// Предпросмотр реакции ИИ на сделку.
class NegotiationPreview {
  const NegotiationPreview({
    required this.score,
    required this.threshold,
    required this.accepted,
    required this.factors,
  });

  final double score;
  final double threshold;
  final bool accepted;
  final List<DiplomaticDecisionFactor> factors;

  int get chance => ((score - threshold + 20) / 40 * 100).clamp(0, 100).round();
}

class DiplomaticDecisionFactor {
  const DiplomaticDecisionFactor(this.label, this.weight);

  final String label;
  final double weight;
}

String _name(WorldState state, String id) => state.countries[id]?.name ?? id;

String _key(String a, String b) => relationKey(a, b);

/// Открывает мирную конференцию между игроком и лидером противника.
WorldState openPeaceNegotiation(WorldState state, String warId) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) return state;
  if (state.negotiations.any(
    (session) =>
        session.isOpen &&
        session.warId == warId &&
        (session.initiatorId == state.playerCountryId ||
            session.responderId == state.playerCountryId),
  )) {
    return state;
  }
  final enemyId = war.opponentLeaderOf(state.playerCountryId);
  final enemy = state.countries[enemyId];
  if (enemy == null) return state;
  final score = warScoreFor(state, war, state.playerCountryId);
  final leverage = (1 + score / 100).clamp(0.3, 2.0).toDouble();
  final deal = Deal(
    id: 'peace|$warId|${state.day}',
    context: NegotiationContext.peace,
    warId: warId,
    createdDay: state.day,
    items: [
      DealItem(
        type: DealItemType.whitePeace,
        fromId: enemyId,
        toId: state.playerCountryId,
      ),
    ],
  );
  final session = NegotiationSession(
    id: 'neg|$warId|${state.day}',
    context: NegotiationContext.peace,
    initiatorId: state.playerCountryId,
    responderId: enemyId,
    deal: deal,
    createdDay: state.day,
    deadlineDay: state.day + 14,
    warId: warId,
    leverage: leverage,
    style: _styleFor(enemy),
    redLines: _redLinesFor(state, enemyId),
    seed: state.seed ^ state.day,
  );
  return state.copyWith(
    negotiations: [session, ...state.negotiations].take(50).toList(),
  );
}

/// Открывает современную мирную конференцию из входящего предложения ИИ.
///
/// Старый [PendingPeace] конвертируется в обычную сделку, чтобы игрок видел
/// те же условия, что и в переговорах, начатых им самим.
WorldState openPeaceNegotiationFromPending(WorldState state) {
  final pending = state.pendingPeace;
  if (pending == null) return state;
  if (pending.offer == PeaceOffer.prisonerExchange) return state;
  // Планы посредника пока оставляем в старом диалоге: у них есть бонус
  // посредника и дополнительная реакция на отказ.
  if (pending.mediatorId.isNotEmpty || pending.sweetener.isNotEmpty) {
    return state;
  }
  final war = warById(state, pending.warId);
  if (war == null) return state;
  final playerId = state.playerCountryId;
  final enemyId = pending.fromCountryId;
  final enemy = state.countries[enemyId];
  if (enemy == null || enemyId == playerId) return state;
  for (final session in state.negotiations) {
    if (session.isOpen && session.warId == pending.warId) {
      // По этой войне уже идут переговоры: новое предложение не плодит
      // вторую сессию, а открывает существующую.
      return state.copyWith(clearPendingPeace: true);
    }
  }

  final deal = _dealFromPendingPeace(state, war, pending);
  if (deal.items.isEmpty) return state;
  final score = warScoreFor(state, war, playerId);
  final leverage = (1 + score / 100).clamp(0.3, 2.0).toDouble();
  final session = NegotiationSession(
    id: 'neg|ai-peace|${pending.warId}|${state.day}',
    context: NegotiationContext.peace,
    initiatorId: playerId,
    responderId: enemyId,
    deal: deal,
    createdDay: state.day,
    deadlineDay: state.day + 14,
    warId: pending.warId,
    maxRounds: pending.maxRounds,
    leverage: leverage,
    style: _styleFor(enemy),
    redLines: _redLinesFor(state, enemyId),
    seed: state.seed ^ state.day,
    aiInitiated: true,
  );
  return state.copyWith(
    clearPendingPeace: true,
    negotiations: [session, ...state.negotiations].take(50).toList(),
  );
}

Deal _dealFromPendingPeace(WorldState state, War war, PendingPeace pending) {
  final playerId = state.playerCountryId;
  final aiId = pending.fromCountryId;
  final items = <DealItem>[];

  void addPeace() {
    if (items.any((item) => item.type == DealItemType.whitePeace)) return;
    items.add(
      DealItem(type: DealItemType.whitePeace, fromId: aiId, toId: playerId),
    );
  }

  final score = warScoreFor(state, war, playerId);
  final fallbackTarget = score >= 0 ? aiId : playerId;

  switch (pending.offer) {
    case PeaceOffer.prisonerExchange:
      break;
    case PeaceOffer.capitulate:
      addPeace();
      final ai = state.countries[aiId];
      if (ai != null) {
        final amount = math.min(ai.gdp * 0.05, ai.treasury);
        if (amount > 0) {
          items.add(
            DealItem(
              type: DealItemType.reparations,
              fromId: aiId,
              toId: playerId,
              amount: amount,
            ),
          );
        }
      }
    case PeaceOffer.reparations:
      addPeace();
      final payerId = pending.affectedCountryId.isEmpty
          ? fallbackTarget
          : pending.affectedCountryId;
      final payer = state.countries[payerId];
      if (payer != null) {
        final receiverId = payerId == playerId ? aiId : playerId;
        final amount = math.min(payer.gdp * 0.05, payer.treasury);
        if (amount > 0) {
          items.add(
            DealItem(
              type: DealItemType.reparations,
              fromId: payerId,
              toId: receiverId,
              amount: amount,
            ),
          );
        }
      }
    case PeaceOffer.demilitarization:
    case PeaceOffer.regimeChange:
      addPeace();
      final targetId = pending.affectedCountryId.isEmpty
          ? fallbackTarget
          : pending.affectedCountryId;
      final fromId = targetId == playerId ? aiId : playerId;
      items.add(
        DealItem(
          type: pending.offer == PeaceOffer.demilitarization
              ? DealItemType.demilitarization
              : DealItemType.regimeChange,
          fromId: fromId,
          toId: targetId,
        ),
      );
    case PeaceOffer.annexOccupied:
    case PeaceOffer.regionExchange:
    case PeaceOffer.whitePeace:
      addPeace();
  }

  final cededTo = pending.cededToId.isEmpty ? playerId : pending.cededToId;
  for (final regionId in pending.cededRegionIds) {
    final region = state.regions[regionId];
    if (region == null || cededTo.isEmpty || region.ownerId == cededTo) {
      continue;
    }
    if (items.any(
      (item) =>
          item.type == DealItemType.regionTransfer && item.regionId == regionId,
    )) {
      continue;
    }
    items.add(
      DealItem(
        type: DealItemType.regionTransfer,
        fromId: region.ownerId,
        toId: cededTo,
        regionId: regionId,
      ),
    );
  }

  if (pending.mediatorId.isNotEmpty) {
    final mediatorId = pending.mediatorId;
    final mediator = state.countries[mediatorId];
    switch (pending.sweetener) {
      case 'trade':
        items.add(
          DealItem(
            type: DealItemType.treaty,
            fromId: playerId,
            toId: mediatorId,
            treatyCode: TreatyType.tradeAgreement.code,
          ),
        );
      case 'aid':
        if (mediator != null) {
          final amount = math.min(mediator.gdp * 0.005, mediator.treasury);
          if (amount > 0) {
            items.add(
              DealItem(
                type: DealItemType.cash,
                fromId: mediatorId,
                toId: playerId,
                amount: amount,
              ),
            );
          }
        }
      case 'sanctions':
        items.add(
          DealItem(
            type: DealItemType.sanctionLift,
            fromId: mediatorId,
            toId: playerId,
          ),
        );
    }
  }

  return Deal(
    id: 'ai-peace|${pending.warId}|${state.day}',
    context: NegotiationContext.peace,
    warId: pending.warId,
    items: items,
    createdDay: state.day,
  );
}

/// Открывает переговоры по договору.
WorldState openTreatyNegotiation(
  WorldState state,
  String otherId,
  TreatyType? type,
) {
  final other = state.countries[otherId];
  if (other == null) return state;
  final deal = Deal(
    id: 'treaty|$otherId|${state.day}',
    context: NegotiationContext.treaty,
    createdDay: state.day,
    items: [
      if (type != null)
        DealItem(
          type: DealItemType.treaty,
          fromId: state.playerCountryId,
          toId: otherId,
          treatyCode: type.code,
        ),
    ],
  );
  final session = NegotiationSession(
    id: 'neg|treaty|$otherId|${state.day}',
    context: NegotiationContext.treaty,
    initiatorId: state.playerCountryId,
    responderId: otherId,
    deal: deal,
    createdDay: state.day,
    deadlineDay: state.day + 10,
    leverage: _economyLeverage(state, state.playerCountryId, otherId),
    style: _styleFor(other),
    redLines: _redLinesFor(state, otherId),
    seed: state.seed ^ state.day,
  );
  return state.copyWith(
    negotiations: [session, ...state.negotiations].take(50).toList(),
  );
}

/// Ультиматум игрока другой стране.
WorldState openUltimatum(
  WorldState state,
  String otherId,
  Deal deal, {
  int days = 14,
}) => openUltimatumBetween(
  state,
  state.playerCountryId,
  otherId,
  deal,
  days: days,
);

/// Ультиматум любой страны любой другой: игрок и ИИ используют один путь.
WorldState openUltimatumBetween(
  WorldState state,
  String initiatorId,
  String responderId,
  Deal deal, {
  int days = 14,
}) {
  final responder = state.countries[responderId];
  final initiator = state.countries[initiatorId];
  if (responder == null || initiator == null) return state;
  final session = NegotiationSession(
    id: 'neg|ultimatum|$responderId|$initiatorId|${state.day}',
    context: NegotiationContext.ultimatum,
    initiatorId: initiatorId,
    responderId: responderId,
    deal: deal.copyWith(createdDay: state.day),
    createdDay: state.day,
    deadlineDay: state.day + days.clamp(7, 30),
    leverage: _economyLeverage(state, initiatorId, responderId),
    style: _styleFor(responder),
    redLines: _redLinesFor(state, responderId),
    seed: state.seed ^ state.day,
  );
  return state.copyWith(
    negotiations: [session, ...state.negotiations].take(50).toList(),
    warningDays: {
      ...state.warningDays,
      'ultimatum|$initiatorId|$responderId': state.day,
    },
  );
}

/// Исполняет сделку без раундов: используется ультиматумами и инициативами.
NegotiationOutcome applyDealBetween(
  WorldState state, {
  required String initiatorId,
  required String responderId,
  required Deal deal,
  NegotiationContext context = NegotiationContext.ultimatum,
  String warId = '',
}) {
  final session = NegotiationSession(
    id: 'apply|$initiatorId|$responderId|${state.day}',
    context: context,
    initiatorId: initiatorId,
    responderId: responderId,
    deal: deal,
    createdDay: state.day,
    deadlineDay: state.day,
    warId: warId,
    seed: state.seed ^ state.day,
  );
  return _applyDeal(state, session, deal);
}

NegotiationSession? negotiationById(WorldState state, String id) {
  for (final session in state.negotiations) {
    if (session.id == id) return session;
  }
  return null;
}

NegotiationSession? openNegotiationWith(WorldState state, String countryId) {
  for (final session in state.negotiations) {
    if (session.isOpen &&
        (session.responderId == countryId ||
            session.initiatorId == countryId)) {
      return session;
    }
  }
  return null;
}

/// Убирает повторные передачи одного и того же региона.
///
/// Встречное предложение могло собрать требование игрока и ответный запрос
/// ИИ на тот же регион. В договоре регион должен передаваться только один раз.
Deal _normalizeDeal(Deal deal) {
  final items = <DealItem>[];
  final regions = <String>{};
  for (final item in deal.items) {
    if (item.type == DealItemType.regionTransfer) {
      if (!regions.add(item.regionId)) continue;
    }
    items.add(item);
  }
  if (items.length == deal.items.length) return deal;
  return deal.copyWith(items: items);
}

/// Оценка сделки глазами получателя.
NegotiationPreview previewDeal(
  WorldState state,
  NegotiationSession session,
  Deal deal,
) {
  final normalized = _normalizeDeal(deal);
  final responder = session.responderId;
  final factors = <DiplomaticDecisionFactor>[];
  var score = 0.0;
  for (final item in normalized.items) {
    final itemValue = _itemValue(state, session, item, responder);
    score += itemValue.value;
    if (itemValue.value != 0) {
      factors.add(
        DiplomaticDecisionFactor(
          itemValue.label ?? item.type.label,
          itemValue.value,
        ),
      );
    }
  }
  final threshold = _thresholdFor(state, session, responder);
  final redLine = _violatesRedLines(state, session, normalized);
  final forbiddenUnion = _containsForbiddenUnion(normalized);
  final accepted = score >= threshold && !redLine && !forbiddenUnion;
  if (redLine) {
    factors.add(const DiplomaticDecisionFactor('Красная линия', -100));
  }
  if (forbiddenUnion) {
    factors.add(
      const DiplomaticDecisionFactor(
        'Военные и экономические союзы оформляются в разделе «Союзы»',
        -100,
      ),
    );
  }
  return NegotiationPreview(
    score: score,
    threshold: threshold,
    accepted: accepted,
    factors: factors,
  );
}

/// Отправить предложение. Если ИИ не согласен — он присылает встречное.
NegotiationOutcome submitNegotiationDeal(
  WorldState state,
  String sessionId,
  Deal deal,
) {
  final session = negotiationById(state, sessionId);
  if (session == null || !session.isOpen) {
    return NegotiationOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Переговоры уже закрыты',
    );
  }
  final normalized = _normalizeDeal(deal);
  final preview = previewDeal(state, session, normalized);
  if (preview.accepted) {
    final applied = _applyDeal(state, session, normalized);
    if (!applied.ok) return applied;
    final updated = _replaceSession(
      applied.state,
      session.copyWith(
        deal: normalized,
        status: NegotiationStatus.accepted,
        history: [normalized, ...session.history].take(10).toList(),
      ),
    );
    return NegotiationOutcome(
      state: updated,
      ok: true,
      accepted: true,
      message: '${_name(state, session.responderId)} приняла условия.',
      session: session,
      factors: preview.factors,
    );
  }
  if (session.round >= session.maxRounds) {
    final updated = _replaceSession(
      state,
      session.copyWith(status: NegotiationStatus.rejected),
    );
    return NegotiationOutcome(
      state: updated,
      ok: true,
      accepted: false,
      message: '${_name(state, session.responderId)} прекратила переговоры.',
      session: session,
      factors: preview.factors,
    );
  }
  final counter = _counterDeal(state, session, normalized, preview);
  final updated = _replaceSession(
    state,
    session.copyWith(
      deal: counter,
      round: session.round + 1,
      history: [normalized, ...session.history].take(10).toList(),
    ),
  );
  return NegotiationOutcome(
    state: updated,
    ok: true,
    accepted: false,
    message:
        '${_name(state, session.responderId)} предлагает встречные условия.',
    session: session.copyWith(deal: counter, round: session.round + 1),
    counter: counter,
    factors: preview.factors,
  );
}

/// Принять текущее встречное предложение ИИ.
NegotiationOutcome acceptNegotiationOffer(WorldState state, String sessionId) {
  final session = negotiationById(state, sessionId);
  if (session == null || !session.isOpen) {
    return NegotiationOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Переговоры уже закрыты',
    );
  }
  final acceptedDeal = _normalizeDeal(session.deal);
  final applied = _applyDeal(state, session, acceptedDeal);
  if (!applied.ok) return applied;
  final updated = _replaceSession(
    applied.state,
    session.copyWith(
      deal: acceptedDeal,
      status: NegotiationStatus.accepted,
      history: [acceptedDeal, ...session.history].take(10).toList(),
    ),
  );
  return NegotiationOutcome(
    state: updated,
    ok: true,
    accepted: true,
    message: 'Условия приняты.',
    session: session,
  );
}

NegotiationOutcome rejectNegotiation(WorldState state, String sessionId) {
  final session = negotiationById(state, sessionId);
  if (session == null) {
    return NegotiationOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Переговоры не найдены',
    );
  }
  var updated = _replaceSession(
    state,
    session.copyWith(status: NegotiationStatus.rejected),
  );
  if (session.aiInitiated && session.context == NegotiationContext.peace) {
    updated = updated.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: 'Мир отклонён',
          body:
              '${_name(state, session.responderId)} получила отказ. '
              'Война продолжается.',
          type: 'war',
          importance: NewsImportance.major,
        ),
        ...updated.news,
      ].take(80).toList(growable: false),
    );
  }
  return NegotiationOutcome(
    state: updated,
    ok: true,
    accepted: false,
    message: 'Переговоры прекращены.',
    session: session,
  );
}

WorldState expireNegotiations(WorldState state) {
  var next = state;
  for (final session in state.negotiations) {
    if (!session.isOpen) continue;
    if (state.day < session.deadlineDay) continue;
    next = _replaceSession(
      next,
      session.copyWith(status: NegotiationStatus.expired),
    );
    if (session.context == NegotiationContext.ultimatum &&
        session.responderId == state.playerCountryId) {
      // Истёкший ультиматум ИИ — повод для войны, но не автоматический.
      next = _changeRelation(
        next,
        session.initiatorId,
        session.responderId,
        -15,
      );
    }
  }
  return next;
}

double _thresholdFor(
  WorldState state,
  NegotiationSession session,
  String responderId,
) {
  final style = switch (session.style) {
    'hard' => 8.0,
    'merchant' => -4.0,
    'defender' => 4.0,
    'ideologue' => 6.0,
    _ => 0.0,
  };
  final leverage = session.leverage.clamp(0.3, 2.0);
  return (10 - (leverage - 1) * 12 + style).clamp(-15, 35);
}

String _styleFor(CountryState country) => switch (country.aiProfile) {
  AiProfile.aggressor => 'hard',
  AiProfile.trader => 'merchant',
  AiProfile.defender => 'defender',
  AiProfile.isolationist => 'defender',
  AiProfile.opportunist => 'balanced',
};

List<String> _redLinesFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return const [];
  final result = <String>[];
  if (country.capitalRegionId.isNotEmpty) {
    result.add('capital:${country.capitalRegionId}');
  }
  final totalGdp = state.regions.values
      .where((region) => region.ownerId == countryId)
      .fold<double>(0, (sum, region) => sum + region.gdp);
  for (final region in state.regions.values) {
    if (region.ownerId != countryId) continue;
    if (totalGdp > 0 && region.gdp / totalGdp >= 0.35) {
      result.add('region:${region.id}');
    }
  }
  return result;
}

bool _containsForbiddenUnion(Deal deal) {
  for (final item in deal.items) {
    if (item.type != DealItemType.treaty) continue;
    final type = TreatyType.fromCode(item.treatyCode);
    if (type == TreatyType.militaryAlliance ||
        type == TreatyType.economicUnion) {
      return true;
    }
  }
  return false;
}

bool _violatesRedLines(
  WorldState state,
  NegotiationSession session,
  Deal deal,
) {
  for (final item in deal.items) {
    if (item.type != DealItemType.regionTransfer) continue;
    if (item.fromId != session.responderId) continue;
    if (session.redLines.contains('capital:${item.regionId}')) return true;
    if (session.redLines.contains('region:${item.regionId}')) return true;
  }
  return false;
}

class _ItemValue {
  const _ItemValue(this.value, [this.label]);

  final double value;
  final String? label;
}

_ItemValue _itemValue(
  WorldState state,
  NegotiationSession session,
  DealItem item,
  String selfId,
) {
  final receives = item.toId == selfId;
  final gives = item.fromId == selfId;
  if (!receives && !gives) return const _ItemValue(0);
  final sign = receives ? 1.0 : -1.0;
  switch (item.type) {
    case DealItemType.regionTransfer:
      final region = state.regions[item.regionId];
      if (region == null) return const _ItemValue(0);
      final assessment = assessRegionConcession(
        state,
        regionId: item.regionId,
        giverId: item.fromId,
        claimantId: item.toId,
        warId: session.warId,
      );
      // Получатель ценит приобретение чуть выше, чем теряет уступающий:
      // иначе обмен «равными» регионами всегда казался бы невыгодным.
      final value = assessment.value * (receives ? 1.12 : 1.0);
      return _ItemValue(sign * value, '${region.name}: ${assessment.reason}');
    case DealItemType.cash:
      return _ItemValue(
        _cashValue(state, item, selfId, receives, capToTreasury: true),
      );
    case DealItemType.reparations:
      return _ItemValue(
        _cashValue(state, item, selfId, receives, capToTreasury: false),
      );
    case DealItemType.demilitarization:
      final target = state.countries[item.toId];
      final currentArmy = target?.army ?? 0;
      final limit = item.count > 0 ? item.count : currentArmy * 0.7;
      final severity = currentArmy <= 0
          ? 0.0
          : (1 - limit / currentArmy).clamp(0.0, 1.0);
      final value = 10 + severity * 55;
      return _ItemValue(
        sign * (item.toId == selfId ? -value : value * 0.7),
        'демилитаризация до ${limit.toStringAsFixed(0)} тыс.',
      );
    case DealItemType.regimeChange:
      return _ItemValue(sign * (item.toId == selfId ? -60.0 : 25.0));
    case DealItemType.prisonerExchange:
      return _ItemValue(sign * (item.count * 0.6).clamp(0, 40));
    case DealItemType.prisonerRelease:
      return _ItemValue(sign * (item.count * 0.5).clamp(0, 30));
    case DealItemType.sanctionLift:
      return _ItemValue(sign * (item.toId == selfId ? 25.0 : -10.0));
    case DealItemType.sanctionImpose:
      return _ItemValue(sign * (item.toId == selfId ? -30.0 : 15.0));
    case DealItemType.thirdSanctionImpose:
    case DealItemType.thirdEmbargoImpose:
      final thirdId = item.thirdCountryId;
      final relation = relationBetween(state, selfId, thirdId);
      final cost = relation >= 30
          ? 32.0
          : relation >= 0
          ? 18.0
          : relation <= -20
          ? 4.0
          : 10.0;
      if (item.fromId == selfId) return _ItemValue(-cost);
      return const _ItemValue(14.0);
    case DealItemType.thirdTreatyBreak:
      final thirdId = item.thirdCountryId;
      final relation = relationBetween(state, selfId, thirdId);
      final cost = relation >= 30
          ? 45.0
          : relation >= 0
          ? 25.0
          : 8.0;
      if (item.fromId == selfId) return _ItemValue(-cost);
      return const _ItemValue(18.0);
    case DealItemType.thirdWarEnd:
      if (item.fromId == selfId) return const _ItemValue(8.0);
      return const _ItemValue(16.0);
    case DealItemType.treaty:
      final type = TreatyType.fromCode(item.treatyCode);
      final value = switch (type) {
        TreatyType.militaryAlliance => 45.0,
        TreatyType.economicUnion => 30.0,
        TreatyType.nonAggressionPact => 22.0,
        _ => 12.0,
      };
      return _ItemValue(sign * value);
    case DealItemType.ceasefire:
      return const _ItemValue(3.0, 'Прекращение огня');
    case DealItemType.whitePeace:
      return const _ItemValue(4.0, 'Мир / прекращение огня');
    case DealItemType.recognition:
      return _ItemValue(sign * 10.0);
  }
}

/// Ценность денег падает с ростом экономики: 1 млрд для богатой страны
/// и для бедной — разные величины.
double _cashValue(
  WorldState state,
  DealItem item,
  String selfId,
  bool receives, {
  bool capToTreasury = false,
}) {
  final country = state.countries[selfId];
  if (country == null) return 0;
  var amount = item.amount;
  if (capToTreasury) {
    // Обещать можно только реальные деньги: ИИ оценивает то, что
    // действительно дойдёт до него, а не сумму на слайдере.
    final payer = state.countries[item.fromId];
    amount = math.min(amount, math.max(0, payer?.treasury ?? 0));
  }
  if (amount <= 0) return 0;
  final scale =
      math.sqrt(amount / math.max(1, country.gdp * 0.01)) * 10;
  final value = scale.clamp(0, 150).toDouble();
  return receives ? value : -value;
}

/// Обратная к [_cashValue]: сколько денег нужно, чтобы закрыть разрыв.
double _cashAmountForValue(WorldState state, String countryId, double value) {
  final country = state.countries[countryId];
  final gdp = math.max(1.0, country?.gdp ?? 1);
  final amount = math.pow(value / 10, 2) * gdp * 0.01;
  return math.max(2.0, amount.toDouble());
}

/// Встречная денежная просьба не должна превышать платёжеспособность.
double _counterCashAmount(
  WorldState state,
  String payerId,
  String receiverId,
  double missing,
) {
  final amount = _cashAmountForValue(state, receiverId, missing);
  final payer = state.countries[payerId];
  if (payer == null) return amount;
  return math.min(amount, math.max(2.0, payer.treasury * 0.5));
}

Deal _counterDeal(
  WorldState state,
  NegotiationSession session,
  Deal offered,
  NegotiationPreview preview,
) {
  final responder = session.responderId;
  final initiator = session.initiatorId;
  final normalized = _normalizeDeal(offered);
  final items = <DealItem>[...normalized.items];
  final offeredRegions = normalized.items
      .where((item) => item.type == DealItemType.regionTransfer)
      .map((item) => item.regionId)
      .toSet();
  final missing = (preview.threshold - preview.score).clamp(0, 150).toDouble();
  final cashIndex = items.indexWhere(
    (item) => item.type == DealItemType.cash && item.toId == responder,
  );
  final cash = _counterCashAmount(state, initiator, responder, missing);
  if (cashIndex >= 0) {
    final item = items[cashIndex];
    items[cashIndex] = DealItem(
      type: item.type,
      fromId: item.fromId,
      toId: item.toId,
      amount: item.amount + cash,
    );
  } else {
    items.add(
      DealItem(
        type: DealItemType.cash,
        fromId: initiator,
        toId: responder,
        amount: cash,
      ),
    );
  }
  // Если противник удерживает закреплённый регион, он может потребовать его.
  if (missing > 60) {
    final region =
        state.regions.values
            .where(
              (region) =>
                  region.ownerId == responder &&
                  region.controllerId == initiator &&
                  region.isConsolidated &&
                  !offeredRegions.contains(region.id),
            )
            .toList(growable: false)
          ..sort((a, b) => b.gdp.compareTo(a.gdp));
    if (region.isNotEmpty) {
      items.add(
        DealItem(
          type: DealItemType.regionTransfer,
          fromId: initiator,
          toId: responder,
          regionId: region.first.id,
        ),
      );
    }
  }
  final hasPeace = items.any(
    (item) =>
        item.type == DealItemType.whitePeace ||
        item.type == DealItemType.ceasefire,
  );
  if (session.context == NegotiationContext.peace && !hasPeace) {
    items.add(
      DealItem(
        type: DealItemType.whitePeace,
        fromId: responder,
        toId: initiator,
      ),
    );
  }
  return Deal(
    id: 'counter|${session.id}|${session.round + 1}',
    context: session.context,
    warId: session.warId,
    createdDay: state.day,
    items: items,
  );
}

NegotiationOutcome _applyDeal(
  WorldState state,
  NegotiationSession session,
  Deal deal,
) {
  var next = state;
  final war = session.warId.isEmpty ? null : warById(state, session.warId);
  final items = _normalizeDeal(deal).items;
  if (_containsForbiddenUnion(deal)) {
    return NegotiationOutcome(
      state: state,
      ok: false,
      accepted: false,
      message:
          'Военные и экономические союзы заключаются в разделе «Союзы», '
          'а не в переговорах',
    );
  }
  // Сначала исполняем всё, что не заканчивает войну.
  for (final item in items) {
    switch (item.type) {
      case DealItemType.regionTransfer:
        final region = next.regions[item.regionId];
        if (region == null || region.ownerId != item.fromId) {
          return NegotiationOutcome(
            state: state,
            ok: false,
            accepted: false,
            message: 'Регион уже не принадлежит стороне сделки',
          );
        }
        if (region.controllerId != item.fromId &&
            region.controllerId != item.toId) {
          return NegotiationOutcome(
            state: state,
            ok: false,
            accepted: false,
            message: 'Регион контролирует третья сторона',
          );
        }
        if (session.context == NegotiationContext.peace &&
            region.controllerId == item.fromId &&
            !region.isConsolidated) {
          return NegotiationOutcome(
            state: state,
            ok: false,
            accepted: false,
            message: 'Регион ещё не закреплён: передача невозможна',
          );
        }
        next = transferRegion(
          next,
          item.regionId,
          item.toId,
          withdrawGarrison: true,
        );
      case DealItemType.cash:
        final from = next.countries[item.fromId];
        final to = next.countries[item.toId];
        if (from == null || to == null) continue;
        final amount = math.min(item.amount, from.treasury);
        next = _updateCountry(
          next,
          item.fromId,
          (country) => country.copyWith(
            treasury: math.max(0, country.treasury - amount),
          ),
        );
        next = _updateCountry(
          next,
          item.toId,
          (country) => country.copyWith(treasury: country.treasury + amount),
        );
      case DealItemType.reparations:
        final from = next.countries[item.fromId];
        final to = next.countries[item.toId];
        if (from == null || to == null) continue;
        final amount = item.amount;
        final paid = math.min(amount, from.treasury);
        final debt = amount - paid;
        next = _updateCountry(
          next,
          item.fromId,
          (country) => country.copyWith(
            treasury: math.max(0, country.treasury - paid),
            debt: country.debt + debt,
            stability: (country.stability - 3).clamp(0, 100),
          ),
        );
        next = _updateCountry(
          next,
          item.toId,
          (country) => country.copyWith(
            treasury: country.treasury + paid,
            stability: (country.stability + 2).clamp(0, 100),
          ),
        );
      case DealItemType.demilitarization:
        final target = next.countries[item.toId];
        if (target == null) continue;
        final limit = item.count > 0 ? item.count : target.army * 0.7;
        next = _updateCountry(
          next,
          item.toId,
          (country) => country.copyWith(
            militaryShare: (country.militaryShare * 0.5).clamp(0.01, 0.10),
            army: math.max(0, math.min(country.army, limit)),
            stability: (country.stability - 4).clamp(0, 100),
          ),
        );
        next = normalizeArmyDeployment(next, item.toId);
      case DealItemType.regimeChange:
        final target = next.countries[item.toId];
        if (target == null) continue;
        next = _updateCountry(
          next,
          item.toId,
          (country) => country.copyWith(
            government: GovernmentType.hybrid,
            lastElectionDay: 0,
            leader: leaderFor(
              country.id,
              GovernmentType.hybrid,
              day: state.day,
              salt: state.day + 1,
              previous: country.leader,
            ),
            stability: (country.stability - 12).clamp(0, 100),
            legitimacy: (country.legitimacy - 18).clamp(0, 100),
          ),
        );
      case DealItemType.prisonerExchange:
        final a = powsHeldBy(next, item.fromId, origins: {item.toId});
        final b = powsHeldBy(next, item.toId, origins: {item.fromId});
        final take = math.min(item.count, a);
        final give = math.min(item.count, b);
        if (take > 0 || give > 0) {
          next = exchangePows(
            next,
            aId: item.toId,
            bId: item.fromId,
            aReceivesFromB: take,
            bReceivesFromA: give,
          );
        }
      case DealItemType.prisonerRelease:
        final held = powsHeldBy(next, item.fromId, origins: {item.toId});
        final amount = item.count > 0 ? math.min(item.count, held) : held;
        if (amount > 0.001) {
          next = exchangePows(
            next,
            aId: item.toId,
            bId: item.fromId,
            aReceivesFromB: amount,
            bReceivesFromA: 0,
          );
        }
      case DealItemType.sanctionLift:
        next = liftSanctionsBetween(next, item.fromId, item.toId);
      case DealItemType.sanctionImpose:
        if (!hasSanctionsBy(next, item.fromId, item.toId)) {
          next = next.copyWith(
            sanctions: [
              ...next.sanctions,
              Sanction(
                senderId: item.fromId,
                targetId: item.toId,
                startDay: state.day,
                expiresDay: state.day + 365,
                severity: 1,
              ),
            ],
          );
        }
      case DealItemType.thirdSanctionImpose:
        final thirdId = item.thirdCountryId;
        if (thirdId.isNotEmpty && !hasSanctionsBy(next, item.fromId, thirdId)) {
          next = next.copyWith(
            sanctions: [
              ...next.sanctions,
              Sanction(
                senderId: item.fromId,
                targetId: thirdId,
                startDay: state.day,
                expiresDay: state.day + 365,
                severity: 2,
              ),
            ],
          );
          next = changeRelationBetween(next, item.fromId, thirdId, -20);
        }
      case DealItemType.thirdEmbargoImpose:
        final thirdId = item.thirdCountryId;
        if (thirdId.isNotEmpty && !hasEmbargoBy(next, item.fromId, thirdId)) {
          next = next.copyWith(
            embargoes: [
              ...next.embargoes,
              Embargo(
                senderId: item.fromId,
                targetId: thirdId,
                startDay: state.day,
                expiresDay: state.day + 365,
                resourceCodes: const [],
              ),
            ],
          );
          next = changeRelationBetween(next, item.fromId, thirdId, -15);
        }
      case DealItemType.thirdTreatyBreak:
        final thirdId = item.thirdCountryId;
        final type = TreatyType.fromCode(item.treatyCode);
        if (thirdId.isNotEmpty && type != null) {
          next = next.copyWith(
            treaties: next.treaties
                .where(
                  (treaty) =>
                      !(treaty.involves(item.fromId) &&
                          treaty.other(item.fromId) == thirdId &&
                          treaty.type == type),
                )
                .toList(growable: false),
          );
          next = changeRelationBetween(next, item.fromId, thirdId, -30);
        }
      case DealItemType.thirdWarEnd:
        final thirdId = item.thirdCountryId;
        final war = warBetween(next, item.fromId, thirdId);
        if (war != null) {
          next = endWar(
            next,
            war,
            title: 'Мир при посредничестве',
            body:
                '${_name(next, item.fromId)} и ${_name(next, thirdId)} '
                'завершили войну в рамках сделки.',
          );
          next = changeRelationBetween(next, item.fromId, thirdId, 8);
        }
      case DealItemType.treaty:
        final type =
            TreatyType.fromCode(item.treatyCode) ?? TreatyType.tradeAgreement;
        if (!hasTreaty(next, item.fromId, item.toId, type)) {
          next = next.copyWith(
            treaties: [
              ...next.treaties,
              Treaty.between(type, item.fromId, item.toId, startDay: state.day),
            ],
          );
        }
      case DealItemType.ceasefire:
      case DealItemType.whitePeace:
        break;
      case DealItemType.recognition:
        next = adjustTrust(next, item.fromId, item.toId, 5);
    }
  }

  final makesPeace = items.any(
    (item) =>
        item.type == DealItemType.ceasefire ||
        item.type == DealItemType.whitePeace,
  );
  if (session.context == NegotiationContext.peace && war != null && makesPeace) {
    next = endWar(
      next,
      war,
      title: 'Мир',
      body:
          '${_name(next, session.initiatorId)} и '
          '${_name(next, session.responderId)} подписали мир '
          'по итогам переговоров.',
      importance: NewsImportance.major,
    );
    next = rememberWarEnd(next, session.initiatorId, session.responderId);
  }
  return NegotiationOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: 'Сделка исполнена.',
  );
}

WorldState _replaceSession(WorldState state, NegotiationSession session) {
  return state.copyWith(
    negotiations: [
      for (final item in state.negotiations)
        if (item.id == session.id) session else item,
    ],
  );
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

WorldState _changeRelation(WorldState state, String a, String b, int delta) {
  final key = _key(a, b);
  final value = (relationBetween(state, a, b) + delta).clamp(-100, 100).toInt();
  return state.copyWith(relations: {...state.relations, key: value});
}

double _economyLeverage(WorldState state, String a, String b) {
  final ca = state.countries[a];
  final cb = state.countries[b];
  if (ca == null || cb == null) return 1;
  return (ca.gdp / math.max(1, cb.gdp)).clamp(0.4, 2.5);
}
