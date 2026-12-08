import 'alliances.dart';
import 'initiative.dart';
import 'memory.dart';
import 'models.dart';
import 'rng.dart';
import 'war.dart';

String _name(WorldState state, String id) =>
    state.countries[id]?.name ?? id;

WarCouncil? councilForWar(WorldState state, String warId) {
  for (final council in state.warCouncils) {
    if (council.warId == warId) return council;
  }
  return null;
}

/// Создаёт военные советы для идущих войн и убирает советы завершённых.
WorldState ensureWarCouncils(WorldState state) {
  var next = state;
  final activeWarIds = state.wars.map((war) => war.id).toSet();
  final kept = next.warCouncils
      .where((council) => activeWarIds.contains(council.warId))
      .toList(growable: true);
  for (final war in state.wars) {
    if (kept.any((council) => council.warId == war.id)) continue;
    final playerInvolved = war.involves(state.playerCountryId);
    final leaderId = playerInvolved
        ? state.playerCountryId
        : war.attackerId;
    final members = war.sideOf(leaderId);
    if (members.isEmpty) continue;
    final goal = war.goal;
    kept.add(
      WarCouncil(
        id: 'council|${war.id}',
        warId: war.id,
        leaderId: leaderId,
        members: members,
        createdDay: state.day,
        goalType: goal?.type ?? WarGoalType.territory,
        goalRegionId: goal?.regionId ?? '',
        goalText: goal?.text ?? '',
        goalApproved: goal != null,
        lastVoteDay: state.day,
      ),
    );
  }
  next = next.copyWith(
    warCouncils: kept.take(50).toList(growable: false),
  );
  return next;
}

/// Предлагает совместную цель войны. Голоса сбрасываются.
WorldState proposeWarGoal(
  WorldState state,
  String councilId,
  WarGoalType type, {
  String regionId = '',
  String? text,
}) {
  final council = _councilById(state, councilId);
  if (council == null) return state;
  final goalText = text ?? _goalText(state, council, type, regionId);
  var next = _replaceCouncil(
    state,
    council.copyWith(
      goalType: type,
      goalRegionId: regionId,
      goalText: goalText,
      goalVotes: {council.leaderId: true},
      goalApproved: false,
      lastVoteDay: state.day,
    ),
  );
  next = _autoVoteGoal(next, councilId);
  return _finalizeGoal(next, councilId);
}

WorldState voteWarGoal(
  WorldState state,
  String councilId,
  String memberId,
  bool approve,
) {
  final council = _councilById(state, councilId);
  if (council == null || !council.members.contains(memberId)) return state;
  var next = _replaceCouncil(
    state,
    council.copyWith(
      goalVotes: {...council.goalVotes, memberId: approve},
      lastVoteDay: state.day,
    ),
  );
  next = _autoVoteGoal(next, councilId);
  return _finalizeGoal(next, councilId);
}

/// ИИ-участники совета голосуют за цель по отношениям и вкладу.
WorldState _autoVoteGoal(WorldState state, String councilId) {
  var next = state;
  var council = _councilById(next, councilId);
  if (council == null) return next;
  for (final member in council.members) {
    if (member == state.playerCountryId) continue;
    final active = council!;
    if (active.goalVotes.containsKey(member)) continue;
    final relation = relationBetween(next, member, active.leaderId);
    final vote =
        relation >= -35 || _contribution(next, active.warId, member) > 0;
    council = active.copyWith(
      goalVotes: {...active.goalVotes, member: vote},
    );
    next = _replaceCouncil(next, council);
  }
  return next;
}

WorldState _finalizeGoal(WorldState state, String councilId) {
  final council = _councilById(state, councilId);
  if (council == null || council.goalApproved) return state;
  final yes = council.goalVotes.values.where((value) => value).length;
  final required = (council.members.length / 2).ceil();
  if (yes < required + 1) return state;
  final war = warById(state, council.warId);
  if (war == null) return state;
  final goal = WarGoal(
    type: council.goalType,
    regionId: council.goalRegionId,
    regionName: state.regions[council.goalRegionId]?.name ?? '',
    text: council.goalText,
  );
  var next = _replaceWar(state, war.copyWith(goal: goal));
  next = _replaceCouncil(
    next,
    council.copyWith(goalApproved: true),
  );
  return next;
}

String _goalText(
  WorldState state,
  WarCouncil council,
  WarGoalType type,
  String regionId,
) {
  final war = warById(state, council.warId);
  final enemy = war == null
      ? ''
      : _name(state, war.opponentLeaderOf(council.leaderId));
  return switch (type) {
    WarGoalType.territory =>
      'Установить контроль над регионом '
          '${state.regions[regionId]?.name ?? regionId}.',
    WarGoalType.reparations => 'Добиться репараций с $enemy.',
    WarGoalType.demilitarization =>
      'Заставить $enemy свернуть военный потенциал.',
    WarGoalType.regimeChange => 'Добиться смены режима в $enemy.',
  };
}

WarCouncil? _councilById(WorldState state, String id) {
  for (final council in state.warCouncils) {
    if (council.id == id) return council;
  }
  return null;
}

WorldState _replaceCouncil(WorldState state, WarCouncil council) {
  return state.copyWith(
    warCouncils: [
      for (final item in state.warCouncils)
        if (item.id == council.id) council else item,
    ],
  );
}

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final item in state.wars)
        if (item.id == war.id) war else item,
    ],
  );
}

double _contribution(WorldState state, String warId, String countryId) {
  final war = warById(state, warId);
  if (war == null) return 0;
  return warContribution(state, war, countryId);
}

/// Вклад страны в войну: нанесённые потери и успешные бои.
double warContribution(WorldState state, War war, String countryId) {
  if (!war.involves(countryId)) return 0;
  final isAttacker = war.isAttackerSide(countryId);
  var value = 0.0;
  for (final battle in war.battles) {
    final battleAttacker = war.isAttackerSide(battle.attackerId);
    if (battleAttacker == isAttacker) {
      value += battle.defenderLoss;
      if (battle.success) value += 1;
    } else {
      value += battle.attackerLoss;
      if (!battle.success) value += 1;
    }
  }
  return value;
}

/// Доли вклада участников войны. Сумма — 1.
Map<String, double> warContributionShares(WorldState state, War war) {
  final values = <String, double>{
    for (final id in war.attackerSide) id: warContribution(state, war, id),
    for (final id in war.defenderSide) id: warContribution(state, war, id),
  };
  final total = values.values.fold<double>(0, (sum, value) => sum + value);
  if (total <= 0) {
    final ids = values.keys.toList(growable: false);
    return {for (final id in ids) id: 1 / ids.length};
  }
  return {for (final entry in values.entries) entry.key: entry.value / total};
}

/// Голосование совета за мир. Игрок голосует отдельно.
WorldState voteCouncilPeace(
  WorldState state,
  String councilId,
  String memberId,
  bool approve,
) {
  final council = _councilById(state, councilId);
  if (council == null || !council.members.contains(memberId)) return state;
  var next = _replaceCouncil(
    state,
    council.copyWith(
      peaceVotes: {...council.peaceVotes, memberId: approve},
      lastVoteDay: state.day,
    ),
  );
  return _autoVotePeace(next, councilId);
}

WorldState _autoVotePeace(WorldState state, String councilId) {
  var next = state;
  var council = _councilById(next, councilId);
  if (council == null) return next;
  for (final member in council.members) {
    if (member == state.playerCountryId) continue;
    final active = council!;
    if (active.peaceVotes.containsKey(member)) continue;
    final war = warById(next, active.warId);
    final exhausted =
        war != null && warExhaustion(next, war, member) >= 0.45;
    final approve =
        exhausted ||
        relationBetween(next, member, active.leaderId) >= 0 ||
        _contribution(next, active.warId, member) <= 0;
    council = active.copyWith(
      peaceVotes: {...active.peaceVotes, member: approve},
    );
    next = _replaceCouncil(next, council);
  }
  return next;
}

bool councilPeaceApproved(WorldState state, String warId) {
  final council = councilForWar(state, warId);
  if (council == null || council.members.length <= 1) return true;
  final yes = council.peaceVotes.values.where((value) => value).length;
  return yes >= (council.members.length / 2).ceil();
}

/// Штраф за сепаратный мир без согласия совета.
WorldState separatePeacePenalty(
  WorldState state,
  War war,
  String countryId,
) {
  final council = councilForWar(state, war.id);
  if (council == null || councilPeaceApproved(state, war.id)) return state;
  var next = state;
  for (final member in council.members) {
    if (member == countryId) continue;
    next = _changeRelation(next, countryId, member, -12);
    next = adjustTrust(next, member, countryId, -6);
    next = adjustGrudge(next, member, countryId, 8);
    if (relationBetween(next, countryId, member) < -25) {
      next = breakAllianceBetween(next, countryId, member);
    }
  }
  return next.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Сепаратный мир',
        body:
            '${_name(state, countryId)} заключила мир без согласия '
            'военного совета. Союзники недовольны.',
        type: 'diplomacy',
        importance: NewsImportance.major,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
}

/// Ежедневное обновление советов: AI-лидеры сами предлагают цели.
WorldState advanceWarCouncils(WorldState state) {
  var next = ensureWarCouncils(state);
  for (final council in next.warCouncils) {
    if (council.leaderId == state.playerCountryId) continue;
    if (council.goalApproved) continue;
    if (state.day - council.lastVoteDay < 3) continue;
    final war = warById(next, council.warId);
    if (war == null) continue;
    next = proposeWarGoal(
      next,
      council.id,
      war.goal?.type ?? WarGoalType.territory,
      regionId: war.goal?.regionId ?? '',
    );
  }
  return next;
}

/// Коалиция может перейти от давления к войне.
WorldState maybeCoalitionWar(WorldState state) {
  if (state.day < 60 || state.gameEnd != null) return state;
  final playerId = state.playerCountryId;
  final player = state.countries[playerId];
  if (player == null) return state;
  final coalitions = activeCoalitionsAgainst(state, playerId);
  if (coalitions.isEmpty) return state;
  final coalition = coalitions.first;
  if (state.wars.any(
    (war) => war.involves(coalition.leaderId) && war.involves(playerId),
  )) {
    return state;
  }
  var coalitionArmy = 0.0;
  for (final member in coalition.members) {
    coalitionArmy += state.countries[member]?.army ?? 0;
  }
  if (coalitionArmy < player.army * 1.35) return state;
  final leader = state.countries[coalition.leaderId];
  if (leader == null) return state;
  if (relationBetween(state, leader.id, playerId) > -35) return state;
  if (random01(state.seed, state.day, 'coalition-war|${coalition.id}') >= 0.02) {
    return state;
  }
  final goal = warGoalForSelection(
    state,
    leader.id,
    playerId,
    WarGoalType.demilitarization,
  );
  final result = declareWarBetween(
    state,
    leader.id,
    playerId,
    goal: goal,
  );
  if (!result.ok || result.warId == null) return state;
  var war = warById(result.state, result.warId!);
  if (war == null) return result.state;
  final allies = coalition.members
      .where((id) => id != leader.id && id != playerId)
      .where(
        (id) =>
            !war!.involves(id) &&
            !sameMilitaryAlliance(result.state, id, playerId),
      )
      .toList(growable: false);
  if (allies.isEmpty) return result.state;
  war = war.copyWith(attackerAllies: [...war.attackerAllies, ...allies]);
  var next = _replaceWar(result.state, war);
  next = next.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Коалиционная война',
        body:
            '${coalition.name} объявила войну ${player.name}. '
            'Участников: ${allies.length + 1}.',
        type: 'war',
        importance: NewsImportance.breaking,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
  return next;
}

/// Удаляет устаревшие советы после мира.
WorldState pruneWarCouncils(WorldState state) {
  final active = state.wars.map((war) => war.id).toSet();
  return state.copyWith(
    warCouncils: state.warCouncils
        .where((council) => active.contains(council.warId))
        .toList(growable: false),
  );
}

double councilSupport(WorldState state, WarCouncil council) {
  if (council.members.isEmpty) return 0;
  final yes = council.goalVotes.values.where((value) => value).length;
  return yes / council.members.length;
}

int councilGoalVotes(WorldState state, WarCouncil council) {
  return council.goalVotes.values.where((value) => value).length;
}

int councilPeaceVotes(WorldState state, WarCouncil council) {
  return council.peaceVotes.values.where((value) => value).length;
}

WorldState _changeRelation(
  WorldState state,
  String a,
  String b,
  int delta,
) {
  final key = relationKey(a, b);
  final value = (relationBetween(state, a, b) + delta).clamp(-100, 100).toInt();
  return state.copyWith(relations: {...state.relations, key: value});
}
