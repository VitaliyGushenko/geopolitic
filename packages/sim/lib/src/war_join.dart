import 'models.dart';
import 'alliances.dart';
import 'ai_log.dart';
import 'diplomacy.dart';
import 'rng.dart';
import 'war.dart';

/// Страны ИИ вступают в наступательные войны союзников, если отношения
/// достаточно близкие, а сама страна не истощена. Это делает военные союзы
/// не только оборонительными.
WorldState maybeAiOffensiveAllianceJoins(WorldState state) {
  if (state.wars.isEmpty) return state;
  var next = state;
  for (final war in state.wars) {
    if (war.involves(state.playerCountryId)) continue;
    if (war.attackerAllies.length >= 5) continue;
    final alliance = militaryAllianceOf(next, war.attackerId);
    if (alliance == null) continue;
    for (final memberId in alliance.members) {
      if (war.involves(memberId) || memberId == state.playerCountryId) {
        continue;
      }
      final member = next.countries[memberId];
      if (member == null || member.collapsed || !member.sovereign) continue;
      if (member.army < 30 || member.stability < 40) continue;
      final relation = relationBetween(next, memberId, war.attackerId);
      if (relation < 45) continue;
      final chance = (0.01 + relation / 5000).clamp(0.01, 0.03);
      if (random01(
            next.seed,
            next.day,
            'ai-join|${war.id}|$memberId',
          ) >=
          chance) {
        continue;
      }
      final updatedWar = war.copyWith(
        attackerAllies: [...war.attackerAllies, memberId],
      );
      next = next.copyWith(
        wars: [
          for (final item in next.wars)
            item.id == war.id ? updatedWar : item,
        ],
      );
      next = recordAiDecision(
        next,
        countryId: memberId,
        action: 'war_join',
        targetId: war.attackerId,
        summary:
            '${next.countries[memberId]?.name ?? memberId} вступила в войну '
            'на стороне ${next.countries[war.attackerId]?.name ?? war.attackerId}.',
        factors: [
          const AiDecisionFactor('Союз', 1),
          AiDecisionFactor('Отношения', relation ~/ 5),
        ],
      );
      break;
    }
  }
  return next;
}

class WarJoinOutcome {
  const WarJoinOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
}

const int _maxNews = 80;

String _name(WorldState state, String id) => state.countries[id]?.name ?? id;

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.major,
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

List<String> _sideCountries(War war, WarSide side) =>
    side == WarSide.attacker ? war.attackerSide : war.defenderSide;

String _sideLeader(War war, WarSide side) =>
    side == WarSide.attacker ? war.attackerId : war.defenderId;

String _oppositeLeader(War war, WarSide side) =>
    side == WarSide.attacker ? war.defenderId : war.attackerId;

WarSide _opposite(WarSide side) =>
    side == WarSide.attacker ? WarSide.defender : WarSide.attacker;

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final existing in state.wars)
        if (existing.id == war.id) war else existing,
    ],
  );
}

String? warJoinBlock(
  WorldState state,
  String warId,
  String countryId,
  WarSide side,
) {
  final war = warById(state, warId);
  if (war == null) return 'Война не найдена';
  if (!state.countries.containsKey(countryId)) return 'Страна не найдена';
  if (war.involves(countryId)) return 'Страна уже участвует в этой войне';

  final chosenSide = _sideCountries(war, side).toSet();
  final oppositeSide = _sideCountries(war, _opposite(side)).toSet();
  for (final other in chosenSide) {
    if (warBetween(state, countryId, other) != null) {
      return 'Вы уже воюете со стороной ${_name(state, _sideLeader(war, side))}';
    }
  }

  final alliance = militaryAllianceOf(state, countryId);
  if (alliance != null) {
    for (final member in alliance.members) {
      if (member == countryId) continue;
      if (oppositeSide.contains(member)) {
        return 'Ваш военный союзник ${_name(state, member)} на другой стороне';
      }
    }
  }

  if (hasTreaty(
    state,
    countryId,
    _oppositeLeader(war, side),
    TreatyType.nonAggressionPact,
  )) {
    return 'Пакт о ненападении с ${_name(state, _oppositeLeader(war, side))}';
  }

  return null;
}

WorldState _addToWarSide(
  WorldState state,
  War war,
  WarSide side,
  String countryId,
) {
  if (side == WarSide.attacker) {
    if (war.attackerAllies.contains(countryId)) return state;
    return _replaceWar(
      state,
      war.copyWith(attackerAllies: [...war.attackerAllies, countryId]),
    );
  }
  if (war.defenderAllies.contains(countryId)) return state;
  return _replaceWar(
    state,
    war.copyWith(defenderAllies: [...war.defenderAllies, countryId]),
  );
}

WarJoinOutcome joinWar(
  WorldState state,
  String warId,
  WarSide side, {
  bool playerInitiated = false,
}) {
  final countryId = state.playerCountryId;
  final block = warJoinBlock(state, warId, countryId, side);
  if (block != null) {
    return WarJoinOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: block,
    );
  }
  final war = warById(state, warId)!;
  if (playerInitiated && state.influence < 1) {
    return WarJoinOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Нужно 1 очко влияния',
    );
  }

  var next = state;
  if (playerInitiated) {
    next = next.copyWith(influence: next.influence - 1);
  }
  next = _addToWarSide(next, war, side, countryId);
  final allyLeader = _sideLeader(war, side);
  final enemyLeader = _oppositeLeader(war, side);
  next = _changeRelationBetween(next, countryId, allyLeader, 10);
  next = _changeRelationBetween(next, countryId, enemyLeader, -25);
  next = _withNews(
    next,
    title: 'Вступление в войну',
    body:
        '${_name(next, countryId)} вступает в войну на стороне '
        '${_name(next, allyLeader)} против ${_name(next, enemyLeader)}.',
    importance: NewsImportance.breaking,
  );
  return WarJoinOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: 'Вы вступили в войну на стороне ${_name(next, allyLeader)}.',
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

AllianceOutcome requestAllianceWarJoin(
  WorldState state,
  String warId,
  WarSide side,
) {
  final playerId = state.playerCountryId;
  final alliance = militaryAllianceOf(state, playerId);
  if (alliance == null) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'У вас нет военного союза',
    );
  }
  if (state.influence < 1) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Нужно 1 очко влияния',
    );
  }
  for (final member in alliance.members) {
    final block = warJoinBlock(state, warId, member, side);
    if (block != null) {
      return AllianceOutcome(
        state: state,
        ok: false,
        accepted: false,
        message:
            '${_name(state, member)} не может вступить: '
            '${block.toLowerCase()}',
      );
    }
  }
  final existing = alliance.requests.any(
    (request) =>
        request.kind == AllianceRequestKind.warJoin &&
        request.warId == warId &&
        request.warSide == side,
  );
  if (existing) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Голосование по этой войне уже идёт',
    );
  }

  final war = warById(state, warId);
  if (war == null) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Война не найдена',
    );
  }
  final request = AllianceRequest(
    id: '${alliance.id}|war|$warId|${side.code}|${state.day}',
    countryId: playerId,
    initiatorId: playerId,
    kind: AllianceRequestKind.warJoin,
    createdDay: state.day,
    expiresDay: state.day + 7,
    votes: {playerId: true},
    warId: warId,
    warSide: side,
  );
  final updated = alliance.copyWith(requests: [...alliance.requests, request]);
  var next = state.copyWith(influence: state.influence - 1);
  next = _replaceAlliance(next, updated);
  next = _withNews(
    next,
    title: 'Голосование союза',
    body:
        '${alliance.name} решает, вступать ли в войну на стороне '
        '${_name(next, _sideLeader(war, side))}.',
    importance: NewsImportance.major,
  );
  return AllianceOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: 'Заявка на вступление отправлена на голосование союза.',
  );
}

AllianceOutcome voteAllianceWarJoin(
  WorldState state,
  String allianceId,
  String requestId,
  String voterId,
  bool approve,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Союз не найден',
    );
  }
  if (!alliance.involves(voterId)) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Вы не участник союза',
    );
  }
  final request = _request(alliance, requestId);
  if (request == null || request.kind != AllianceRequestKind.warJoin) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Голосование не найдено',
    );
  }
  if (request.hasVote(voterId)) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Вы уже проголосовали',
    );
  }
  final updated = request.copyWith(votes: {...request.votes, voterId: approve});
  var next = _replaceAlliance(
    state,
    alliance.copyWith(
      requests: [
        for (final item in alliance.requests)
          if (item.id == requestId) updated else item,
      ],
    ),
  );
  return _finalizeWarRequest(next, allianceId, requestId);
}

AllianceRequest? _request(Alliance alliance, String requestId) {
  for (final request in alliance.requests) {
    if (request.id == requestId) return request;
  }
  return null;
}

WorldState _replaceAlliance(WorldState state, Alliance alliance) {
  return state.copyWith(
    alliances: [
      for (final existing in state.alliances)
        if (existing.id == alliance.id) alliance else existing,
    ],
  );
}

AllianceOutcome _finalizeWarRequest(
  WorldState state,
  String allianceId,
  String requestId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Союз не найден',
    );
  }
  final request = _request(alliance, requestId);
  if (request == null) {
    return AllianceOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Голосование уже закрыто',
    );
  }
  if (request.votes.values.any((value) => !value)) {
    var next = _removeRequest(state, allianceId, requestId);
    next = _withNews(
      next,
      title: 'Союз отказался от войны',
      body: '«${alliance.name}» не вступает в войну.',
      importance: NewsImportance.normal,
    );
    return AllianceOutcome(
      state: next,
      ok: true,
      accepted: false,
      message: 'Союз отказался вступать в войну.',
    );
  }
  final allVoted = alliance.members.every((member) => request.hasVote(member));
  if (!allVoted) {
    return AllianceOutcome(
      state: state,
      ok: true,
      accepted: false,
      message: 'Ожидаем голоса участников.',
    );
  }

  final war = warById(state, request.warId);
  if (war == null || request.warSide == null) {
    final next = _removeRequest(state, allianceId, requestId);
    return AllianceOutcome(
      state: next,
      ok: true,
      accepted: false,
      message: 'Война уже закончилась.',
    );
  }
  for (final member in alliance.members) {
    final block = warJoinBlock(state, war.id, member, request.warSide!);
    if (block != null) {
      final next = _removeRequest(state, allianceId, requestId);
      return AllianceOutcome(
        state: next,
        ok: true,
        accepted: false,
        message:
            'Вступление отменено: ${_name(state, member)} — '
            '${block.toLowerCase()}.',
      );
    }
  }

  var next = state;
  for (final member in alliance.members) {
    final currentWar = warById(next, war.id);
    if (currentWar == null) break;
    next = _addToWarSide(next, currentWar, request.warSide!, member);
  }
  final allyLeader = _sideLeader(war, request.warSide!);
  final enemyLeader = _oppositeLeader(war, request.warSide!);
  for (final member in alliance.members) {
    next = _changeRelationBetween(next, member, allyLeader, 10);
    next = _changeRelationBetween(next, member, enemyLeader, -25);
  }
  next = _removeRequest(next, allianceId, requestId);
  next = _withNews(
    next,
    title: 'Союз вступает в войну',
    body:
        '${alliance.name} вступает в войну на стороне '
        '${_name(next, allyLeader)} против ${_name(next, enemyLeader)}.',
    importance: NewsImportance.breaking,
  );
  return AllianceOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: '${alliance.name} вступает в войну.',
  );
}

WorldState _removeRequest(
  WorldState state,
  String allianceId,
  String requestId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return state;
  return _replaceAlliance(
    state,
    alliance.copyWith(
      requests: alliance.requests
          .where((request) => request.id != requestId)
          .toList(growable: false),
    ),
  );
}

WorldState advanceAllianceWarJoins(WorldState state) {
  var next = state;
  for (final alliance in state.alliances) {
    for (final request in alliance.requests) {
      if (request.kind != AllianceRequestKind.warJoin) continue;
      final war = warById(next, request.warId);
      if (war == null) {
        next = _removeRequest(next, alliance.id, request.id);
        continue;
      }
      final currentAlliance = allianceById(next, alliance.id);
      if (currentAlliance == null) continue;
      final currentRequest = _request(currentAlliance, request.id);
      if (currentRequest == null) continue;

      for (final member in currentAlliance.members) {
        if (member == next.playerCountryId) continue;
        if (currentRequest.hasVote(member)) continue;
        final approve = _aiWarVote(
          next,
          currentAlliance,
          currentRequest,
          member,
        );
        final updated = currentRequest.copyWith(
          votes: {...currentRequest.votes, member: approve},
        );
        next = _replaceAlliance(
          next,
          currentAlliance.copyWith(
            requests: [
              for (final item in currentAlliance.requests)
                if (item.id == request.id) updated else item,
            ],
          ),
        );
        if (!approve) break;
      }
      final result = _finalizeWarRequest(next, alliance.id, request.id);
      if (result.ok) next = result.state;
    }
  }
  return next;
}

bool _aiWarVote(
  WorldState state,
  Alliance alliance,
  AllianceRequest request,
  String memberId,
) {
  final war = warById(state, request.warId);
  final side = request.warSide;
  if (war == null || side == null) return false;
  if (warJoinBlock(state, war.id, memberId, side) != null) return false;
  final ally = _sideLeader(war, side);
  final enemy = _oppositeLeader(war, side);
  final relationAlly = relationBetween(state, memberId, ally);
  final relationEnemy = relationBetween(state, memberId, enemy);
  final member = state.countries[memberId];
  if (member == null) return false;
  var score = relationAlly - relationEnemy;
  score += switch (member.aiProfile) {
    AiProfile.aggressor => 12,
    AiProfile.opportunist => 6,
    AiProfile.defender => side == WarSide.defender ? 8 : -4,
    AiProfile.trader => -8,
    AiProfile.isolationist => -30,
  };
  return score >= 10;
}
