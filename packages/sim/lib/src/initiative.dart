import 'dart:math' as math;

import 'alliances.dart';
import 'diplomacy.dart';
import 'memory.dart';
import 'models.dart';
import 'negotiation.dart';
import 'tension.dart';

/// Ответ игрока на инициативу ИИ.
enum InitiativeResponse { accept, refuse, counter }

class InitiativeOutcome {
  const InitiativeOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.negotiation,
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
  final NegotiationSession? negotiation;
}

bool _isWarGoal(AiGoal goal) =>
    goal == AiGoal.recoverTerritory ||
    goal == AiGoal.secureResources ||
    goal == AiGoal.containRival;

ForeignPolicyPosture? postureFor(
  WorldState state,
  String countryId,
  String targetId,
) {
  for (final posture in state.postures) {
    if (posture.countryId == countryId && posture.targetId == targetId) {
      return posture;
    }
  }
  return null;
}

List<ForeignPolicyPosture> posturesAgainst(WorldState state, String targetId) =>
    state.postures
        .where((posture) => posture.targetId == targetId)
        .toList(growable: false);

List<AiInitiative> openInitiativesFor(WorldState state, String toId) => state
    .initiatives
    .where((initiative) => initiative.isOpen && initiative.toId == toId)
    .toList(growable: false);

List<Coalition> activeCoalitionsAgainst(WorldState state, String targetId) =>
    state.coalitions
        .where(
          (coalition) => coalition.active && coalition.targetId == targetId,
        )
        .toList(growable: false);

/// Ежедневное обновление публичных намерений и коалиций.
WorldState advancePostures(WorldState state) {
  var next = state;
  final playerId = state.playerCountryId;
  final active = activeCountryIds(state);
  final worldGdp = state.countries.values
      .where((country) => !country.collapsed && country.sovereign)
      .fold<double>(0, (sum, country) => sum + country.gdp);
  final playerShare = worldGdp <= 0
      ? 0.0
      : (state.countries[playerId]?.gdp ?? 0) / worldGdp;
  final countries =
      state.countries.values
          .where(
            (country) =>
                country.id != playerId &&
                country.sovereign &&
                !country.collapsed &&
                active.contains(country.id),
          )
          .toList(growable: false)
        ..sort((a, b) => b.gdp.compareTo(a.gdp));

  for (var index = 0; index < countries.length; index += 1) {
    if (index % 3 != state.day % 3) continue;
    final country = countries[index];
    String targetId = '';
    ForeignPostureStage stage = ForeignPostureStage.watch;
    String goal = '';
    final evidence = <String>[];

    War? war;
    for (final item in state.wars) {
      if (item.involves(country.id)) {
        war = item;
        break;
      }
    }
    if (war != null) {
      targetId = war.opponentLeaderOf(country.id);
      stage = ForeignPostureStage.war;
      goal = 'defend';
      evidence.add('идёт война');
    } else {
      final plan = country.aiPlan;
      if (plan != null &&
          plan.targetId.isNotEmpty &&
          _isWarGoal(plan.goal) &&
          state.countries[plan.targetId] != null) {
        targetId = plan.targetId;
        goal = plan.goal.name;
        evidence.add('план: ${plan.reason.toLowerCase()}');
        stage =
            plan.goal == AiGoal.recoverTerritory ||
                (country.warPreparationDay >= 0 &&
                    state.day - country.warPreparationDay >= 10)
            ? ForeignPostureStage.ultimatum
            : ForeignPostureStage.demand;
      } else if (playerShare >= 0.04 &&
          relationWithMemory(
                state,
                country.id,
                playerId,
                relationBetween(state, country.id, playerId),
              ) <=
              -15) {
        targetId = playerId;
        goal = 'contain';
        stage = playerShare >= 0.2
            ? ForeignPostureStage.sanctions
            : ForeignPostureStage.demand;
        evidence.add('рост силы игрока');
        evidence.add('доля мира ${(playerShare * 100).round()}%');
      } else {
        final threats = threatsTo(state, country.id);
        for (final threat in threats) {
          if (threat.fromId != playerId) continue;
          targetId = playerId;
          stage = ForeignPostureStage.watch;
          goal = 'secureBorder';
          evidence.add('войска у границы');
          break;
        }
      }
    }

    if (targetId.isEmpty) {
      next = next.copyWith(
        postures: next.postures
            .where((posture) => posture.countryId != country.id)
            .toList(growable: false),
      );
      continue;
    }

    // Слабая страна не выдвигает требования более сильной, а при хороших
    // отношениях для требования вообще нет политической причины.
    if (targetId == playerId &&
        (stage == ForeignPostureStage.demand ||
            stage == ForeignPostureStage.ultimatum) &&
        !_canPressTarget(next, country, playerId, goal)) {
      stage = ForeignPostureStage.watch;
    }

    final current = postureFor(next, country.id, targetId);
    final reviewed = current?.copyWith(
      stage: stage,
      goal: goal,
      evidence: evidence,
      confidence: _confidenceFor(country, playerShare),
      nextReviewDay: state.day + 7,
    );
    next = next.copyWith(
      postures: [
        if (reviewed != null) reviewed,
        ...next.postures.where(
          (posture) =>
              posture.countryId != country.id || posture.targetId == targetId,
        ),
      ].take(50).toList(growable: false),
    );
    if (reviewed == null) {
      next = next.copyWith(
        postures: [
          ForeignPolicyPosture(
            id: 'posture|${country.id}|$targetId',
            countryId: country.id,
            targetId: targetId,
            stage: stage,
            goal: goal,
            evidence: evidence,
            confidence: _confidenceFor(country, playerShare),
            createdDay: state.day,
            nextReviewDay: state.day + 7,
          ),
          ...next.postures,
        ].take(50).toList(growable: false),
      );
    }

    if (targetId == playerId &&
        (stage == ForeignPostureStage.demand ||
            stage == ForeignPostureStage.ultimatum) &&
        _canSendInitiative(next, country.id, playerId)) {
      next = _sendDemand(next, country, playerId, goal);
    }
  }

  next = advanceCoalitions(next);
  next = expireInitiatives(next);
  return next;
}

int _confidenceFor(CountryState country, double playerShare) {
  var value = 40 + (country.intelShare * 1000).round();
  value += (playerShare * 100).round() ~/ 2;
  return value.clamp(20, 95);
}

/// Может ли страна вообще давить на цель с учётом отношений и силы.
///
/// Требование от карлика гиганту выглядит абсурдно, а при хороших
/// отношениях для него нет причины. Сила считается по ВВП и армии:
/// милитаризованная страна с большой армией всё ещё может угрожать.
bool _canPressTarget(
  WorldState state,
  CountryState country,
  String targetId,
  String goal,
) {
  final target = state.countries[targetId];
  if (target == null || target.collapsed) return false;
  if (sameMilitaryAlliance(state, country.id, targetId)) return false;
  if (hasTreaty(state, country.id, targetId, TreatyType.nonAggressionPact)) {
    return false;
  }

  final relation = relationWithMemory(
    state,
    country.id,
    targetId,
    relationBetween(state, country.id, targetId),
  );
  final gdpRatio = country.gdp / math.max(1.0, target.gdp);
  final armyRatio = country.army / math.max(1.0, target.army);
  final power = math.max(gdpRatio, armyRatio * 0.8);

  return switch (goal) {
    'contain' || 'containRival' => relation <= 0 && power >= 0.08,
    'secureResources' => relation <= 5 && power >= 0.15,
    'recoverTerritory' =>
      relation <= 10 && (power >= 0.12 || country.revanchism >= 45),
    _ => false,
  };
}

bool _canSendInitiative(WorldState state, String fromId, String toId) {
  final open = openInitiativesFor(state, toId);
  if (open.length >= 3) return false;
  if (open.any((initiative) => initiative.fromId == fromId)) {
    return false;
  }
  final key = 'initiative|$fromId|$toId';
  final last = state.warningDays[key];
  return last == null || state.day - last >= 60;
}

WorldState _sendDemand(
  WorldState state,
  CountryState country,
  String playerId,
  String goal,
) {
  final items = <DealItem>[];
  if (hasSanctionsBy(state, playerId, country.id)) {
    items.add(
      DealItem(
        type: DealItemType.sanctionLift,
        fromId: playerId,
        toId: country.id,
      ),
    );
  } else if (country.aiProfile == AiProfile.aggressor) {
    items.add(
      DealItem(
        type: DealItemType.demilitarization,
        fromId: country.id,
        toId: playerId,
      ),
    );
  }
  final player = state.countries[playerId];
  final targetGdp = player?.gdp ?? 1;
  // Требование не может быть больше, чем страна способна «переварить»:
  // 2% ВВП цели, но не более 10% собственного ВВП и не более 25 млрд.
  final amount = math
      .min(targetGdp * 0.02, country.gdp * 0.10)
      .clamp(0.5, 25.0)
      .toDouble();
  items.add(
    DealItem(
      type: DealItemType.cash,
      fromId: playerId,
      toId: country.id,
      amount: amount,
    ),
  );
  final reason = switch (goal) {
    'contain' => 'рост вашей силы',
    'containRival' => 'борьба за влияние',
    'secureResources' => 'зависимость от ресурсов',
    'recoverTerritory' => 'исторические претензии',
    'secureBorder' => 'угроза границе',
    _ => 'рост напряжённости',
  };
  final deal = Deal(
    id: 'demand|${country.id}|$playerId|${state.day}',
    context: NegotiationContext.ultimatum,
    items: items,
    createdDay: state.day,
  );
  final initiative = AiInitiative(
    id: 'initiative|${country.id}|$playerId|${state.day}',
    fromId: country.id,
    toId: playerId,
    kind: InitiativeKind.demand,
    title: 'Требование от ${country.name}',
    body:
        '${country.name} требует уступок: '
        '${items.map((item) => item.type.label.toLowerCase()).join(', ')}. '
        'Причина: $reason. Срок — 14 дней.',
    createdDay: state.day,
    deadlineDay: state.day + 14,
    deal: deal,
    postureId: 'posture|${country.id}|$playerId',
  );
  return state.copyWith(
    initiatives: [initiative, ...state.initiatives].take(50).toList(),
    warningDays: {
      ...state.warningDays,
      'initiative|${country.id}|$playerId': state.day,
    },
  );
}

/// Ответ на инициативу ИИ.
InitiativeOutcome respondToInitiative(
  WorldState state,
  String initiativeId,
  InitiativeResponse response,
) {
  AiInitiative? initiative;
  for (final item in state.initiatives) {
    if (item.id == initiativeId) {
      initiative = item;
      break;
    }
  }
  if (initiative == null || !initiative.isOpen) {
    return InitiativeOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Инициатива уже закрыта',
    );
  }
  final from = state.countries[initiative.fromId];
  if (from == null) {
    return InitiativeOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Страна уже недоступна',
    );
  }

  if (response == InitiativeResponse.refuse) {
    var next = _changeRelation(next: state, initiative: initiative, delta: -8);
    next = adjustTrust(next, initiative.fromId, initiative.toId, -4);
    next = adjustGrudge(next, initiative.toId, initiative.fromId, 8);
    next = _replaceInitiative(
      next,
      initiative.copyWith(status: InitiativeStatus.refused),
    );
    next = _escalate(next, initiative);
    return InitiativeOutcome(
      state: next,
      ok: true,
      accepted: false,
      message: '${from.name} получила отказ. Отношения ухудшились.',
    );
  }

  if (response == InitiativeResponse.counter) {
    final session = NegotiationSession(
      id: 'neg|counter|${initiative.id}',
      context:
          initiative.deal?.items.any(
                (item) => item.type == DealItemType.treaty,
              ) ==
              true
          ? NegotiationContext.treaty
          : NegotiationContext.ultimatum,
      initiatorId: initiative.fromId,
      responderId: initiative.toId,
      deal:
          initiative.deal ??
          Deal(
            id: 'empty|${initiative.id}',
            context: NegotiationContext.ultimatum,
            items: const [],
            createdDay: state.day,
          ),
      createdDay: state.day,
      deadlineDay: state.day + 14,
      leverage: 1,
      seed: state.seed ^ state.day,
    );
    var next = state.copyWith(
      negotiations: [session, ...state.negotiations].take(50).toList(),
    );
    next = _replaceInitiative(
      next,
      initiative.copyWith(status: InitiativeStatus.countered),
    );
    return InitiativeOutcome(
      state: next,
      ok: true,
      accepted: false,
      message: 'Можно предложить встречные условия.',
      negotiation: session,
    );
  }

  if (initiative.deal != null) {
    final applied = applyDealBetween(
      state,
      initiatorId: initiative.fromId,
      responderId: initiative.toId,
      deal: initiative.deal!,
      context: NegotiationContext.ultimatum,
    );
    if (!applied.ok) {
      return InitiativeOutcome(
        state: state,
        ok: false,
        accepted: false,
        message: applied.message,
      );
    }
    var next = _replaceInitiative(
      applied.state,
      initiative.copyWith(status: InitiativeStatus.accepted),
    );
    next = _changeRelation(next: next, initiative: initiative, delta: 6);
    return InitiativeOutcome(
      state: next,
      ok: true,
      accepted: true,
      message: 'Требования ${from.name} приняты.',
    );
  }

  return InitiativeOutcome(
    state: state,
    ok: true,
    accepted: true,
    message: 'Инициатива принята.',
  );
}

WorldState expireInitiatives(WorldState state) {
  var next = state;
  for (final initiative in state.initiatives) {
    if (!initiative.isOpen || state.day < initiative.deadlineDay) continue;
    next = _replaceInitiative(
      next,
      initiative.copyWith(status: InitiativeStatus.expired),
    );
    next = _changeRelation(next: next, initiative: initiative, delta: -6);
    next = _escalate(next, initiative);
  }
  return next;
}

WorldState _replaceInitiative(WorldState state, AiInitiative initiative) {
  return state.copyWith(
    initiatives: [
      for (final item in state.initiatives)
        if (item.id == initiative.id) initiative else item,
    ],
  );
}

WorldState _changeRelation({
  required WorldState next,
  required AiInitiative initiative,
  required int delta,
}) {
  final key = relationKey(initiative.fromId, initiative.toId);
  final value =
      (relationBetween(next, initiative.fromId, initiative.toId) + delta)
          .clamp(-100, 100)
          .toInt();
  return next.copyWith(relations: {...next.relations, key: value});
}

WorldState _escalate(WorldState state, AiInitiative initiative) {
  final posture = postureFor(state, initiative.fromId, initiative.toId);
  if (posture == null) return state;
  final index = posture.stage.index;
  final nextStage = ForeignPostureStage
      .values[math.min(index + 1, ForeignPostureStage.war.index)];
  return state.copyWith(
    postures: [
      for (final item in state.postures)
        if (item.id == posture.id)
          item.copyWith(stage: nextStage, lastActionDay: state.day)
        else
          item,
    ],
  );
}

/// Формирует и распускает коалиции против гегемона.
WorldState advanceCoalitions(WorldState state) {
  final active = activeCountryIds(state);
  final worldGdp = state.countries.values
      .where((country) => !country.collapsed && country.sovereign)
      .fold<double>(0, (sum, country) => sum + country.gdp);
  if (worldGdp <= 0) return state;
  CountryState? hegemon;
  for (final country in state.countries.values) {
    if (country.collapsed || !country.sovereign) continue;
    if (!active.contains(country.id)) continue;
    if (hegemon == null || country.gdp > hegemon.gdp) hegemon = country;
  }
  if (hegemon == null) return state;
  final target = hegemon;
  final share = target.gdp / worldGdp;
  var next = state;
  if (share < 0.20) {
    return next.copyWith(
      coalitions: [
        for (final coalition in next.coalitions)
          coalition.copyWith(active: false),
      ],
    );
  }
  final candidates =
      state.countries.values
          .where(
            (country) =>
                country.id != target.id &&
                country.sovereign &&
                !country.collapsed &&
                active.contains(country.id) &&
                country.gdp / worldGdp >= 0.008 &&
                !sameMilitaryAlliance(state, country.id, target.id) &&
                relationWithMemory(
                      state,
                      country.id,
                      target.id,
                      relationBetween(state, country.id, target.id),
                    ) <=
                    -5,
          )
          .toList(growable: false)
        ..sort((a, b) => b.gdp.compareTo(a.gdp));
  final existing = activeCoalitionsAgainst(state, target.id);
  if (candidates.length < 3) {
    return next.copyWith(
      coalitions: [
        for (final coalition in next.coalitions)
          if (coalition.targetId == target.id)
            coalition.copyWith(active: false)
          else
            coalition,
      ],
    );
  }
  final members = candidates.take(6).map((country) => country.id).toList();
  if (existing.isNotEmpty) {
    next = next.copyWith(
      coalitions: [
        for (final coalition in next.coalitions)
          if (coalition.targetId == target.id)
            coalition.copyWith(members: members, active: true)
          else
            coalition,
      ],
    );
  } else {
    final coalition = Coalition(
      id: 'coalition|${target.id}|${state.day}',
      name: 'Коалиция против ${target.name}',
      leaderId: members.first,
      members: members,
      targetId: target.id,
      createdDay: state.day,
      goal: 'contain',
    );
    next = next.copyWith(
      coalitions: [coalition, ...next.coalitions].take(20).toList(),
    );
    next = next.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: 'Коалиция против гегемона',
          body:
              '${members.length} стран объединились против '
              '${target.name}.',
          type: 'diplomacy',
          importance: NewsImportance.major,
        ),
        ...next.news,
      ].take(80).toList(growable: false),
    );
  }
  return next;
}
