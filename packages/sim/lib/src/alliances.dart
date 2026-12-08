import 'ai_log.dart';
import 'decisions.dart';
import 'models.dart';
import 'rng.dart';
import 'world_blocs.dart';

const int allianceRequestDays = 14;
const int maxAllianceRequests = 5;
const int maxWorldAlliances = 40;
const int maxActiveRequestsPerCountry = 4;
const int allianceApplicationCooldownDays = 90;

String _allianceCooldownKey(String countryId, String allianceId) =>
    'alliance|$countryId|$allianceId';

bool _allianceCooldownActive(
  WorldState state,
  String countryId,
  String allianceId,
) {
  final day = state.warningDays[_allianceCooldownKey(countryId, allianceId)];
  if (day == null) return false;
  return state.day - day < allianceApplicationCooldownDays;
}

class AllianceOutcome {
  const AllianceOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.decision,
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
  final DiplomaticDecision? decision;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.major,
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: 'alliance',
    importance: importance,
  );
  return state.copyWith(
    news: [item, ...state.news].take(_maxNews).toList(growable: false),
  );
}

WorldState _replaceAlliance(WorldState state, Alliance alliance) {
  return state.copyWith(
    alliances: [
      for (final existing in state.alliances)
        if (existing.id == alliance.id) alliance else existing,
    ],
  );
}

WorldState _removeAlliance(WorldState state, String allianceId) {
  return state.copyWith(
    alliances: state.alliances
        .where((alliance) => alliance.id != allianceId)
        .toList(growable: false),
  );
}

Alliance? allianceById(WorldState state, String id) {
  for (final alliance in state.alliances) {
    if (alliance.id == id) return alliance;
  }
  return null;
}

AllianceRequest? _requestById(Alliance alliance, String requestId) {
  for (final request in alliance.requests) {
    if (request.id == requestId) return request;
  }
  return null;
}

List<Alliance> alliancesOf(WorldState state, String countryId) {
  return state.alliances
      .where((alliance) => alliance.involves(countryId))
      .toList(growable: false);
}

Alliance? allianceOf(WorldState state, String countryId, AllianceType type) {
  for (final alliance in state.alliances) {
    if (alliance.type == type && alliance.involves(countryId)) {
      return alliance;
    }
  }
  return null;
}

Alliance? militaryAllianceOf(WorldState state, String countryId) {
  return allianceOf(state, countryId, AllianceType.military);
}

bool isInMilitaryAlliance(WorldState state, String countryId) {
  return militaryAllianceOf(state, countryId) != null;
}

bool sameMilitaryAlliance(WorldState state, String a, String b) {
  if (a == b) return true;
  final alliance = militaryAllianceOf(state, a);
  return alliance != null && alliance.involves(b);
}

List<String> militaryAllianceMembers(WorldState state, String countryId) {
  return militaryAllianceOf(state, countryId)?.members ?? const [];
}

int allianceThreshold(AllianceType type) {
  return type == AllianceType.military ? 40 : 25;
}

bool _atWar(WorldState state, String a, String b) {
  return state.wars.any((war) => war.involves(a) && war.involves(b));
}

bool _sharesBorder(WorldState state, String a, String b) {
  for (final region in state.regions.values) {
    if (region.controllerId != a) continue;
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && neighbor.controllerId == b) return true;
    }
  }
  return false;
}

int _averageRelation(WorldState state, String countryId, List<String> others) {
  if (others.isEmpty) return 0;
  var total = 0;
  for (final other in others) {
    total += relationBetween(state, countryId, other);
  }
  return (total / others.length).round();
}

bool _hasActiveRequest(
  WorldState state,
  String countryId,
  String allianceId, {
  String ignoreRequestId = '',
}) {
  for (final alliance in state.alliances) {
    for (final request in alliance.requests) {
      if (request.countryId != countryId) continue;
      if (request.id == ignoreRequestId) continue;
      if (request.kind == AllianceRequestKind.warJoin) continue;
      if (alliance.id == allianceId ||
          request.kind == AllianceRequestKind.application) {
        return true;
      }
    }
  }
  return false;
}

String? allianceJoinBlock(
  WorldState state,
  String allianceId,
  String countryId, {
  String ignoreRequestId = '',
}) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return 'Союз не найден';
  final country = state.countries[countryId];
  if (country == null) return 'Страна не найдена';
  if (!country.sovereign) {
    return 'Несуверенная территория не вступает в союзы';
  }
  if (country.collapsed || !isCountryActive(state, countryId)) {
    return 'Страна потеряла все регионы';
  }
  if (alliance.involves(countryId)) return 'Страна уже в союзе';
  if (_hasActiveRequest(
    state,
    countryId,
    allianceId,
    ignoreRequestId: ignoreRequestId,
  )) {
    return 'Заявка уже отправлена';
  }
  if (_atWar(state, countryId, alliance.founderId) ||
      alliance.members.any((member) => _atWar(state, countryId, member))) {
    return 'Идёт война с участником союза';
  }
  if (alliance.type == AllianceType.military &&
      isInMilitaryAlliance(state, countryId)) {
    return 'Страна уже в другом военном союзе';
  }
  final avg = _averageRelation(state, countryId, alliance.members);
  if (avg < allianceThreshold(alliance.type) - 10) {
    return 'Недостаточно хорошие отношения с участниками';
  }
  final requests = state.alliances.fold<int>(
    0,
    (sum, item) => sum + item.requests.length,
  );
  if (requests >= maxAllianceRequests) {
    return 'Слишком много активных заявок в мире';
  }
  return null;
}

DiplomaticDecision allianceDecision(
  WorldState state,
  String targetId,
  List<String> members,
  AllianceType type,
) {
  final target = state.countries[targetId];
  final threshold = allianceThreshold(type);
  if (target == null) {
    return DiplomaticDecision(
      accepted: false,
      score: 0,
      threshold: threshold,
      factors: const [DecisionFactor('Страна не найдена', -100)],
    );
  }
  final avg = _averageRelation(state, targetId, members);
  final factors = <DecisionFactor>[
    DecisionFactor('Отношения с участниками', avg),
  ];

  final profile = switch (target.aiProfile) {
    AiProfile.defender => DecisionFactor(
      type == AllianceType.military
          ? 'Оборонный профиль государства'
          : 'Осторожность во внешней политике',
      type == AllianceType.military ? 12 : 2,
    ),
    AiProfile.trader => DecisionFactor(
      type == AllianceType.trade
          ? 'Торговые интересы'
          : 'Приоритет торговли над армией',
      type == AllianceType.trade ? 18 : -4,
    ),
    AiProfile.opportunist => const DecisionFactor('Поиск выгоды', 4),
    AiProfile.aggressor => const DecisionFactor(
      'Нежелание связывать себя союзом',
      -10,
    ),
    AiProfile.isolationist => const DecisionFactor(
      'Изоляционистский курс',
      -30,
    ),
  };
  factors.add(profile);

  if (type == AllianceType.military) {
    final needsProtection = target.army < 80;
    factors.add(
      DecisionFactor(
        needsProtection
            ? 'Потребность в защите'
            : 'Собственная армия достаточна',
        needsProtection ? 8 : -4,
      ),
    );
  }

  final atWarWithMember = members.any(
    (member) => _atWar(state, targetId, member),
  );
  if (atWarWithMember) {
    factors.add(const DecisionFactor('Война с участником союза', -100));
  }

  final mood = randomInt(
    state.seed,
    state.day,
    'alliance-decision|$targetId|${members.join(',')}|${type.code}',
    -4,
    4,
  );
  factors.add(DecisionFactor('Внутренние политические колебания', mood));

  final score = factors.fold<int>(0, (sum, factor) => sum + factor.weight);
  return DiplomaticDecision(
    accepted: score >= threshold,
    score: score,
    threshold: threshold,
    factors: factors,
  );
}

int allianceAcceptanceChance(
  WorldState state,
  String targetId,
  List<String> members,
  AllianceType type,
) {
  return allianceDecision(state, targetId, members, type).confidence;
}

String _twoMemberName(WorldState state, String a, String b) {
  return 'Союз ${_countryName(state, a)} и ${_countryName(state, b)}';
}

String _regionAdjective(WorldState state, List<String> members) {
  final continents = <String, int>{};
  for (final id in members) {
    final continent = state.countries[id]?.continent ?? '';
    if (continent.isEmpty) continue;
    continents[continent] = (continents[continent] ?? 0) + 1;
  }
  if (continents.isEmpty) return '';
  final dominant = continents.entries
      .reduce((a, b) => a.value >= b.value ? a : b)
      .key;
  return switch (dominant) {
    'Europe' => 'Европейский',
    'Asia' => 'Азиатский',
    'Africa' => 'Африканский',
    'North America' => 'Североамериканский',
    'South America' => 'Латиноамериканский',
    'Oceania' => 'Тихоокеанский',
    _ => 'Международный',
  };
}

String generateAllianceName(
  WorldState state,
  AllianceType type,
  List<String> members,
) {
  final region = _regionAdjective(state, members);
  final prefix = type == AllianceType.military
      ? (region.isEmpty ? 'Оборонный' : '$region оборонительный')
      : (region.isEmpty ? 'Торговый' : '$region торговый');
  final noun = type == AllianceType.military ? 'союз' : 'союз';
  final base = '$prefix $noun';
  var name = base;
  var suffix = 2;
  while (state.alliances.any((alliance) => alliance.name == name)) {
    name = '$base $suffix';
    suffix += 1;
  }
  return name;
}

String _normalizeName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');

bool _nameTaken(WorldState state, String name) {
  return state.alliances.any(
    (alliance) => alliance.name.toLowerCase() == name.toLowerCase(),
  );
}

String _newAllianceId(WorldState state) {
  var index = state.alliances.length + 1;
  while (state.alliances.any((alliance) => alliance.id == 'AL-$index')) {
    index += 1;
  }
  return 'AL-$index';
}

AllianceOutcome _failure(WorldState state, String message) {
  return AllianceOutcome(
    state: state,
    ok: false,
    accepted: false,
    message: message,
  );
}

AllianceOutcome _success(
  WorldState state,
  String message, {
  bool accepted = true,
  DiplomaticDecision? decision,
}) {
  return AllianceOutcome(
    state: state,
    ok: true,
    accepted: accepted,
    message: message,
    decision: decision,
  );
}

AllianceOutcome createAlliance(
  WorldState state,
  String founderId,
  String initialCountryId,
  AllianceType type,
  String name,
) {
  if (founderId == initialCountryId) {
    return _failure(state, 'Нужна другая страна');
  }
  if (!state.countries.containsKey(founderId) ||
      !state.countries.containsKey(initialCountryId)) {
    return _failure(state, 'Страна не найдена');
  }
  if (state.alliances.length >= maxWorldAlliances) {
    return _failure(state, 'В мире уже слишком много союзов');
  }
  if (type == AllianceType.military) {
    if (isInMilitaryAlliance(state, founderId) ||
        isInMilitaryAlliance(state, initialCountryId)) {
      return _failure(state, 'У страны уже есть военный союз');
    }
    if (_atWar(state, founderId, initialCountryId)) {
      return _failure(state, 'Нельзя создать союз со страной на войне');
    }
  }
  final relation = relationBetween(state, founderId, initialCountryId);
  if (relation < allianceThreshold(type)) {
    return _failure(
      state,
      'Нужны отношения не ниже ${allianceThreshold(type)}',
    );
  }
  if (initialCountryId == state.playerCountryId) {
    return _failure(state, 'Игрок должен сам отправить заявку или приглашение');
  }

  final target = state.countries[initialCountryId]!;
  final decision = allianceDecision(state, initialCountryId, [founderId], type);
  if (!decision.accepted) {
    return _success(
      state,
      '${target.name} отклонила создание союза.',
      accepted: false,
      decision: decision,
    );
  }

  var allianceName = _normalizeName(name);
  if (allianceName.isEmpty) {
    allianceName = _twoMemberName(state, founderId, initialCountryId);
  }
  if (_nameTaken(state, allianceName)) {
    return _failure(state, 'Союз с таким названием уже существует');
  }

  final alliance = Alliance(
    id: _newAllianceId(state),
    name: allianceName,
    type: type,
    members: [founderId, initialCountryId],
    founderId: founderId,
    createdDay: state.day,
    colorSeed: allianceName.codeUnits.fold(0, (a, b) => a + b),
  );
  var next = state.copyWith(alliances: [...state.alliances, alliance]);
  next = _withNews(
    next,
    title: 'Новый союз',
    body:
        '${_countryName(next, founderId)} и '
        '${_countryName(next, initialCountryId)} создали '
        '${type.label.toLowerCase()} «$allianceName».',
  );
  return _success(next, 'Создан союз «$allianceName».', decision: decision);
}

AllianceOutcome inviteToAlliance(
  WorldState state,
  String allianceId,
  String inviterId,
  String targetCountryId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  if (!alliance.involves(inviterId)) {
    return _failure(state, 'Вы не участник этого союза');
  }
  final block = allianceJoinBlock(state, allianceId, targetCountryId);
  if (block != null) return _failure(state, block);
  final relation = relationBetween(state, inviterId, targetCountryId);
  if (relation < allianceThreshold(alliance.type)) {
    return _failure(
      state,
      'Нужны отношения не ниже ${allianceThreshold(alliance.type)}',
    );
  }
  if (alliance.requests.length >= maxAllianceRequests) {
    return _failure(state, 'В союзе слишком много активных заявок');
  }

  final request = AllianceRequest(
    id: '${alliance.id}|$targetCountryId|${state.day}',
    countryId: targetCountryId,
    initiatorId: inviterId,
    kind: AllianceRequestKind.invite,
    createdDay: state.day,
    expiresDay: state.day + allianceRequestDays,
  );
  final updated = alliance.copyWith(requests: [...alliance.requests, request]);
  var next = _replaceAlliance(state, updated);

  if (targetCountryId == state.playerCountryId) {
    next = _withNews(
      next,
      title: 'Приглашение в союз',
      body:
          '${alliance.name} приглашает вас вступить. '
          'Решение можно принять во вкладке «Союзы».',
    );
    return _success(next, 'Приглашение отправлено.');
  }

  final decision = allianceDecision(
    next,
    targetCountryId,
    alliance.members,
    alliance.type,
  );
  if (!decision.accepted) {
    next = _removeRequest(next, allianceId, request.id);
    next = next.copyWith(
      warningDays: {
        ...next.warningDays,
        _allianceCooldownKey(targetCountryId, allianceId): next.day,
      },
    );
    return _success(
      next,
      '${_countryName(next, targetCountryId)} отклонила приглашение.',
      accepted: false,
      decision: decision,
    );
  }
  return _joinAlliance(
    next,
    allianceId,
    targetCountryId,
    '${_countryName(next, targetCountryId)} вступила в союз '
    '«${alliance.name}».',
    decision: decision,
  );
}

AllianceOutcome applyToAlliance(
  WorldState state,
  String allianceId,
  String countryId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  final block = allianceJoinBlock(state, allianceId, countryId);
  if (block != null) return _failure(state, block);
  if (alliance.requests.length >= maxAllianceRequests) {
    return _failure(state, 'В союзе слишком много активных заявок');
  }

  final request = AllianceRequest(
    id: '${alliance.id}|$countryId|${state.day}',
    countryId: countryId,
    initiatorId: countryId,
    kind: AllianceRequestKind.application,
    createdDay: state.day,
    expiresDay: state.day + allianceRequestDays,
  );
  final updated = alliance.copyWith(requests: [...alliance.requests, request]);
  var next = _replaceAlliance(state, updated);
  next = _withNews(
    next,
    title: 'Заявка в союз',
    body:
        '${_countryName(next, countryId)} подала заявку в '
        '«${alliance.name}».',
  );
  next = _autoVoteAiMembers(next, allianceId, request.id, countryId);
  return _finalizeRequest(next, allianceId, request.id);
}

AllianceOutcome voteAllianceRequest(
  WorldState state,
  String allianceId,
  String requestId,
  String voterId,
  bool approve,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  if (!alliance.involves(voterId)) {
    return _failure(state, 'Вы не участник союза');
  }
  final request = _requestById(alliance, requestId);
  if (request == null) return _failure(state, 'Заявка уже закрыта');
  if (request.countryId == voterId) {
    return _failure(state, 'Нельзя голосовать по своей заявке');
  }
  if (request.hasVote(voterId)) {
    return _failure(state, 'Вы уже проголосовали');
  }
  final updatedRequest = request.copyWith(
    votes: {...request.votes, voterId: approve},
  );
  var next = _replaceAlliance(
    state,
    alliance.copyWith(
      requests: [
        for (final item in alliance.requests)
          if (item.id == requestId) updatedRequest else item,
      ],
    ),
  );
  return _finalizeRequest(next, allianceId, requestId);
}

AllianceOutcome acceptAllianceInvite(
  WorldState state,
  String allianceId,
  String requestId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  final request = _requestById(alliance, requestId);
  if (request == null || request.kind != AllianceRequestKind.invite) {
    return _failure(state, 'Приглашение не найдено');
  }
  if (request.countryId != state.playerCountryId) {
    return _failure(state, 'Это приглашение не для вас');
  }
  final block = allianceJoinBlock(
    state,
    allianceId,
    request.countryId,
    ignoreRequestId: request.id,
  );
  if (block != null) return _failure(state, block);
  return _joinAlliance(
    state,
    allianceId,
    request.countryId,
    '${_countryName(state, request.countryId)} вступила в союз '
    '«${alliance.name}».',
  );
}

AllianceOutcome declineAllianceInvite(
  WorldState state,
  String allianceId,
  String requestId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  final request = _requestById(alliance, requestId);
  if (request == null || request.kind != AllianceRequestKind.invite) {
    return _failure(state, 'Приглашение не найдено');
  }
  var next = _removeRequest(state, allianceId, request.id);
  next = _withNews(
    next,
    title: 'Приглашение отклонено',
    body:
        '${_countryName(next, request.countryId)} отклонила приглашение в '
        '«${alliance.name}».',
    importance: NewsImportance.normal,
  );
  return _success(next, 'Приглашение отклонено.', accepted: false);
}

AllianceOutcome leaveAlliance(
  WorldState state,
  String allianceId,
  String countryId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  if (!alliance.involves(countryId)) {
    return _failure(state, 'Вы не участник союза');
  }
  if (alliance.type == AllianceType.military) {
    final atWarWithMember = alliance.members.any(
      (member) => member != countryId && _atWar(state, countryId, member),
    );
    if (atWarWithMember) {
      return _failure(
        state,
        'Нельзя выйти из военного союза во время войны с его участником',
      );
    }
  }

  final remaining = alliance.members
      .where((member) => member != countryId)
      .toList(growable: false);
  var next = state;
  if (remaining.length < 2) {
    next = _removeAlliance(next, alliance.id);
    next = _withNews(
      next,
      title: 'Союз распущен',
      body: '«${alliance.name}» прекратил существование.',
    );
    return _success(next, 'Союз распущен.');
  }
  final founderId = alliance.founderId == countryId
      ? remaining.first
      : alliance.founderId;
  next = _replaceAlliance(
    next,
    alliance.copyWith(members: remaining, founderId: founderId),
  );
  next = _withNews(
    next,
    title: 'Выход из союза',
    body:
        '${_countryName(next, countryId)} вышла из союза '
        '«${alliance.name}».',
  );
  return _success(next, 'Вы вышли из союза «${alliance.name}».');
}

/// Разрывает союзы, в которых состоят одновременно [a] и [b].
///
/// Нужно для санкций и эмбарго: нельзя одновременно быть в военном блоке
/// и вводить против партнёра ограничения.
/// Игрок принимает предложение союза от ИИ.
AllianceOutcome acceptAllianceOffer(WorldState state) {
  final note = state.pendingNote;
  if (note == null || note.kind != NoteKind.allianceOffer) {
    return _failure(state, 'Нет предложения союза');
  }
  final type = AllianceType.fromCode(note.treatyCode) ?? AllianceType.military;
  final cleared = state.copyWith(clearPendingNote: true);
  final outcome = createAlliance(
    cleared,
    state.playerCountryId,
    note.fromCountryId,
    type,
    _twoMemberName(cleared, state.playerCountryId, note.fromCountryId),
  );
  if (!outcome.ok) {
    return _failure(outcome.state, outcome.message);
  }
  return _success(outcome.state, outcome.message);
}

/// Игрок отклоняет предложение союза от ИИ.
AllianceOutcome declineAllianceOffer(WorldState state) {
  final note = state.pendingNote;
  if (note == null || note.kind != NoteKind.allianceOffer) {
    return _failure(state, 'Нет предложения союза');
  }
  final next = state.copyWith(clearPendingNote: true);
  return _success(
    next,
    'Предложение союза от ${_countryName(next, note.fromCountryId)} отклонено.',
    accepted: false,
  );
}

WorldState breakAllianceBetween(WorldState state, String a, String b) {
  var next = state;
  for (final alliance in [...state.alliances]) {
    if (!alliance.involves(a) || !alliance.involves(b)) continue;
    final remaining = alliance.members
        .where((member) => member != a && member != b)
        .toList(growable: false);
    if (remaining.length < 2) {
      next = _removeAlliance(next, alliance.id);
      next = _withNews(
        next,
        title: 'Союз распущен',
        body:
            '«${alliance.name}» прекратил существование после разрыва '
            'между ${_countryName(next, a)} и ${_countryName(next, b)}.',
      );
      continue;
    }
    final founderId = remaining.contains(alliance.founderId)
        ? alliance.founderId
        : remaining.first;
    next = _replaceAlliance(
      next,
      alliance.copyWith(members: remaining, founderId: founderId),
    );
    next = _withNews(
      next,
      title: 'Разрыв в союзе',
      body:
          '${_countryName(next, a)} и ${_countryName(next, b)} вышли из '
          '«${alliance.name}» из-за санкций.',
    );
  }
  return next;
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

AllianceOutcome _joinAlliance(
  WorldState state,
  String allianceId,
  String countryId,
  String newsBody, {
  DiplomaticDecision? decision,
}) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  if (alliance.involves(countryId)) {
    return _failure(state, 'Страна уже в союзе');
  }
  if (alliance.type == AllianceType.military &&
      isInMilitaryAlliance(state, countryId)) {
    return _failure(state, 'Страна уже в другом военном союзе');
  }
  final members = [...alliance.members, countryId];
  var name = alliance.name;
  if (members.length >= 3 && alliance.name.startsWith('Союз ')) {
    name = generateAllianceName(state, alliance.type, members);
  }
  var next = _replaceAlliance(
    state,
    alliance.copyWith(
      members: members,
      name: name,
      requests: alliance.requests
          .where((request) => request.countryId != countryId)
          .toList(growable: false),
    ),
  );
  next = _withNews(
    next,
    title: members.length == 2 ? 'Новый союз' : 'Расширение союза',
    body: newsBody,
  );
  return _success(next, 'Страна вступила в союз «$name».', decision: decision);
}

WorldState _autoVoteAiMembers(
  WorldState state,
  String allianceId,
  String requestId,
  String applicantId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return state;
  var next = state;
  for (final member in alliance.members) {
    if (member == state.playerCountryId) continue;
    final memberCountry = state.countries[member];
    if (memberCountry == null ||
        !memberCountry.sovereign ||
        !isCountryActive(state, member)) {
      continue;
    }
    final currentAlliance = allianceById(next, allianceId);
    final request = currentAlliance == null
        ? null
        : _requestById(currentAlliance, requestId);
    if (currentAlliance == null || request == null) break;
    if (request.hasVote(member)) continue;
    final approved = _aiVote(
      next,
      currentAlliance,
      request,
      applicantId,
      member,
    );
    final updatedRequest = request.copyWith(
      votes: {...request.votes, member: approved},
    );
    next = _replaceAlliance(
      next,
      currentAlliance.copyWith(
        requests: [
          for (final item in currentAlliance.requests)
            if (item.id == requestId) updatedRequest else item,
        ],
      ),
    );
    if (!approved) break;
  }
  return next;
}

bool _aiVote(
  WorldState state,
  Alliance alliance,
  AllianceRequest request,
  String applicantId,
  String memberId,
) {
  final member = state.countries[memberId];
  if (member == null) return false;
  final relation = relationBetween(state, memberId, applicantId);
  final avg = _averageRelation(state, applicantId, alliance.members);
  final threshold = allianceThreshold(alliance.type);
  if (relation < threshold - 10 || avg < threshold - 10) return false;
  if (state.wars.any(
    (war) => war.involves(applicantId) && war.involves(memberId),
  )) {
    return false;
  }
  if (alliance.type == AllianceType.military) {
    if (isInMilitaryAlliance(state, applicantId)) return false;
  }
  var score = relation + avg / 2;
  score += switch (member.aiProfile) {
    AiProfile.defender => alliance.type == AllianceType.military ? 10 : 0,
    AiProfile.trader => alliance.type == AllianceType.trade ? 12 : -4,
    AiProfile.opportunist => 4,
    AiProfile.aggressor => -8,
    AiProfile.isolationist => -20,
  };
  return score >= threshold;
}

AllianceOutcome _finalizeRequest(
  WorldState state,
  String allianceId,
  String requestId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null) return _failure(state, 'Союз не найден');
  final request = _requestById(alliance, requestId);
  if (request == null) {
    return _failure(state, 'Заявка уже закрыта');
  }
  if (request.votes.values.any((value) => !value)) {
    var next = _removeRequest(state, allianceId, requestId);
    next = next.copyWith(
      warningDays: {
        ...next.warningDays,
        _allianceCooldownKey(request.countryId, allianceId): next.day,
      },
    );
    next = _withNews(
      next,
      title: 'Заявка отклонена',
      body:
          '«${alliance.name}» отклонил заявку '
          '${_countryName(next, request.countryId)}.',
      importance: NewsImportance.normal,
    );
    return _success(next, 'Заявка отклонена.', accepted: false);
  }
  final allVoted = alliance.members.every((member) => request.hasVote(member));
  if (!allVoted) {
    return _success(state, 'Ожидаем голоса участников.', accepted: false);
  }
  return _joinAlliance(
    state,
    allianceId,
    request.countryId,
    '${_countryName(state, request.countryId)} вступила в союз '
    '«${alliance.name}» после голосования.',
  );
}

WorldState advanceAlliances(
  WorldState state, {
  Set<String> threatenedIds = const {},
}) {
  var next = _expireAllianceRequests(state);
  next = _autoVotePending(next);
  next = _aiAllianceActions(next, threatenedIds);
  return next;
}

WorldState _expireAllianceRequests(WorldState state) {
  var next = state;
  for (final alliance in state.alliances) {
    final active = <AllianceRequest>[];
    var changed = false;
    for (final request in alliance.requests) {
      if (request.kind == AllianceRequestKind.application &&
          request.expiresDay <= state.day) {
        changed = true;
        next = next.copyWith(
          warningDays: {
            ...next.warningDays,
            _allianceCooldownKey(request.countryId, alliance.id): next.day,
          },
        );
        if (request.countryId == state.playerCountryId ||
            alliance.involves(state.playerCountryId)) {
          next = _withNews(
            next,
            title: 'Заявка истекла',
            body:
                'Заявка ${_countryName(next, request.countryId)} в '
                '«${alliance.name}» истекла.',
            importance: NewsImportance.normal,
          );
        }
        continue;
      }
      if (request.kind == AllianceRequestKind.invite &&
          request.expiresDay <= state.day) {
        changed = true;
        continue;
      }
      if (request.kind == AllianceRequestKind.warJoin &&
          request.expiresDay <= state.day) {
        changed = true;
        if (alliance.involves(state.playerCountryId)) {
          next = _withNews(
            next,
            title: 'Голосование по войне истекло',
            body:
                'Союз «${alliance.name}» не успел проголосовать за вступление '
                'в войну.',
            importance: NewsImportance.normal,
          );
        }
        continue;
      }
      active.add(request);
    }
    if (changed) {
      final latest = allianceById(next, alliance.id);
      if (latest != null) {
        next = _replaceAlliance(next, latest.copyWith(requests: active));
      }
    }
  }
  return next;
}

WorldState _autoVotePending(WorldState state) {
  var next = state;
  for (final alliance in state.alliances) {
    for (final request in alliance.requests) {
      if (request.kind != AllianceRequestKind.application) continue;
      next = _autoVoteAiMembers(
        next,
        alliance.id,
        request.id,
        request.countryId,
      );
      final result = _finalizeRequest(next, alliance.id, request.id);
      if (result.ok) next = result.state;
    }
  }
  return next;
}

WorldState _aiAllianceActions(WorldState state, Set<String> threatenedIds) {
  var next = state;
  if (next.alliances.length >= maxWorldAlliances) return next;
  final active = activeCountryIds(next);
  final countries = next.countries.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final offset = next.day % 3;
  for (var index = offset; index < countries.length; index += 3) {
    final country = countries[index];
    if (country.id == next.playerCountryId) continue;
    final current = next.countries[country.id];
    if (current == null ||
        current.collapsed ||
        !current.sovereign ||
        !active.contains(current.id) ||
        current.aiProfile == AiProfile.isolationist) {
      continue;
    }
    // Страна, у границ которой стоят чужие войска, ищет защиты в союзах.
    final threatened = threatenedIds.contains(country.id);
    final type = threatened
        ? AllianceType.military
        : current.aiProfile == AiProfile.trader
        ? AllianceType.trade
        : AllianceType.military;
    final baseChance = switch (current.aiProfile) {
      AiProfile.defender => type == AllianceType.military ? 0.035 : 0.01,
      AiProfile.opportunist => type == AllianceType.military ? 0.02 : 0.01,
      AiProfile.aggressor => type == AllianceType.military ? 0.01 : 0.003,
      AiProfile.trader => type == AllianceType.trade ? 0.045 : 0.003,
      AiProfile.isolationist => 0.0,
    };
    final chance = threatened ? baseChance * 3 : baseChance;
    if (random01(next.seed, next.day, 'ai-alliance|${country.id}') >= chance) {
      continue;
    }
    final existing = allianceOf(next, country.id, type);
    if (existing != null) {
      final allies = existing.members
          .where((member) => member != country.id)
          .toList(growable: false);
      final cohesion = allies.isEmpty
          ? 0
          : _averageRelation(next, country.id, allies);
      if (allies.isNotEmpty &&
          cohesion < allianceThreshold(existing.type) - 25) {
        final left = leaveAlliance(next, existing.id, country.id);
        if (left.ok) {
          next = recordAiDecision(
            left.state,
            countryId: country.id,
            action: 'alliance',
            targetId: existing.id,
            summary:
                '${_countryName(next, country.id)} вышла из союза '
                '«${existing.name}» из-за разногласий.',
            factors: [AiDecisionFactor('Сплочённость', cohesion ~/ 5)],
          );
        }
        continue;
      }
      final invited = _aiPickInviteTarget(next, existing, country.id);
      if (invited != null) {
        final outcome = inviteToAlliance(
          next,
          existing.id,
          country.id,
          invited,
        );
        if (outcome.ok) {
          next = recordAiDecision(
            outcome.state,
            countryId: country.id,
            action: 'alliance',
            targetId: invited,
            summary:
                '${_countryName(next, country.id)} пригласила '
                '${_countryName(next, invited)} в союз «${existing.name}».',
            factors: [
              AiDecisionFactor(
                'Отношения',
                relationBetween(next, country.id, invited) ~/ 5,
              ),
              AiDecisionFactor(
                'Тип союза',
                type == AllianceType.military ? 1 : 0,
              ),
            ],
          );
        }
      }
      continue;
    }
    final applyTarget = _aiPickApplyTarget(next, country.id, type);
    if (applyTarget != null) {
      final outcome = applyToAlliance(next, applyTarget.id, country.id);
      if (outcome.ok) {
        next = recordAiDecision(
          outcome.state,
          countryId: country.id,
          action: 'alliance',
          targetId: applyTarget.id,
          summary:
              '${_countryName(next, country.id)} подала заявку в союз '
              '«${applyTarget.name}».',
          factors: [
            AiDecisionFactor(
              'Средние отношения',
              _averageRelation(next, country.id, applyTarget.members) ~/ 5,
            ),
          ],
        );
      }
      continue;
    }
    final partner = _aiPickPartner(next, country.id, type);
    if (partner == null) continue;
    final created = createAlliance(
      next,
      country.id,
      partner,
      type,
      generateAllianceName(next, type, [country.id, partner]),
    );
    if (created.ok) {
      next = recordAiDecision(
        created.state,
        countryId: country.id,
        action: 'alliance',
        targetId: partner,
        summary:
            '${_countryName(next, country.id)} создала союз с '
            '${_countryName(next, partner)}.',
        factors: [
          AiDecisionFactor(
            'Отношения',
            relationBetween(next, country.id, partner) ~/ 5,
          ),
          AiDecisionFactor('Профиль', country.aiProfile.index),
        ],
      );
    }
  }
  return next;
}

Alliance? _aiPickApplyTarget(
  WorldState state,
  String countryId,
  AllianceType type,
) {
  Alliance? best;
  var bestScore = -1e9;
  for (final alliance in state.alliances) {
    if (alliance.type != type || alliance.involves(countryId)) continue;
    if (allianceJoinBlock(state, alliance.id, countryId) != null) continue;
    if (_allianceCooldownActive(state, countryId, alliance.id)) continue;
    final avg = _averageRelation(state, countryId, alliance.members);
    if (avg < allianceThreshold(type) - 10) continue;
    final score = avg - alliance.members.length * 0.2;
    if (score > bestScore) {
      bestScore = score;
      best = alliance;
    }
  }
  return best;
}

String? _aiPickPartner(WorldState state, String countryId, AllianceType type) {
  final country = state.countries[countryId];
  if (country == null) return null;
  final threshold = allianceThreshold(type);
  String? best;
  var bestScore = -1e9;
  for (final other in state.countries.values) {
    if (other.id == countryId) continue;
    if (other.id == state.playerCountryId) continue;
    if (type == AllianceType.military &&
        isInMilitaryAlliance(state, other.id)) {
      continue;
    }
    if (_atWar(state, countryId, other.id)) continue;
    if (_allianceCooldownActive(state, countryId, other.id)) continue;
    if (type == AllianceType.military &&
        !_sharesBorder(state, countryId, other.id)) {
      continue;
    }
    final relation = relationBetween(state, countryId, other.id);
    if (relation < threshold) continue;
    final score =
        relation + (type == AllianceType.military ? other.army * 0.02 : 0.0);
    if (score > bestScore) {
      bestScore = score;
      best = other.id;
    }
  }
  return best;
}

String? _aiPickInviteTarget(
  WorldState state,
  Alliance alliance,
  String inviterId,
) {
  final threshold = allianceThreshold(alliance.type);
  String? best;
  var bestRelation = -100;
  for (final other in state.countries.values) {
    if (other.id == inviterId || alliance.involves(other.id)) continue;
    if (allianceJoinBlock(state, alliance.id, other.id) != null) continue;
    if (relationBetween(state, inviterId, other.id) < threshold) continue;
    final relation = relationBetween(state, inviterId, other.id);
    if (relation > bestRelation) {
      bestRelation = relation;
      best = other.id;
    }
  }
  return best;
}

WorldState seedInitialAlliances(WorldState state) {
  if (state.alliances.isNotEmpty) return state;
  final alliances = <Alliance>[];
  const founders = {
    'nato': 'USA',
    'eu': 'DEU',
    'csto': 'RUS',
    'gcc': 'SAU',
    'asean': 'IDN',
    'mercosur': 'BRA',
    'au': 'NGA',
  };
  for (final bloc in initialWorldAlliances) {
    final members = bloc.members
        .where(state.countries.containsKey)
        .toList(growable: false);
    if (members.length < 2) continue;
    final founder = members.contains(founders[bloc.code])
        ? founders[bloc.code]!
        : members.first;
    final ordered = [founder, ...members.where((id) => id != founder)];
    alliances.add(
      Alliance(
        id: 'AL-SEED-${bloc.code.toUpperCase()}',
        name: bloc.name,
        type: bloc.type,
        members: ordered,
        founderId: founder,
        createdDay: 0,
        colorSeed: bloc.code.codeUnits.fold(0, (a, b) => a + b),
        institution: bloc.code,
      ),
    );
  }
  return state.copyWith(alliances: alliances);
}

WorldState migrateLegacyTreaties(WorldState state) {
  if (state.alliances.isNotEmpty) return state;
  final militaryPairs = state.treaties
      .where(
        (treaty) =>
            treaty.type == TreatyType.militaryAlliance &&
            treaty.isActiveOn(state.day),
      )
      .toList(growable: false);
  final tradePairs = state.treaties
      .where(
        (treaty) =>
            treaty.type == TreatyType.economicUnion &&
            treaty.isActiveOn(state.day),
      )
      .toList(growable: false);
  if (militaryPairs.isEmpty && tradePairs.isEmpty) return state;

  final migratedTypes = {TreatyType.militaryAlliance, TreatyType.economicUnion};
  var next = state.copyWith(
    treaties: state.treaties
        .where((treaty) => !migratedTypes.contains(treaty.type))
        .toList(growable: false),
  );
  var alliances = [...next.alliances];

  List<Alliance> build(List<Treaty> pairs, AllianceType type) {
    final adjacency = <String, Set<String>>{};
    for (final pair in pairs) {
      adjacency.putIfAbsent(pair.a, () => {}).add(pair.b);
      adjacency.putIfAbsent(pair.b, () => {}).add(pair.a);
    }
    final visited = <String>{};
    final result = <Alliance>[];
    for (final start in adjacency.keys) {
      if (visited.contains(start)) continue;
      final component = <String>[];
      final stack = [start];
      while (stack.isNotEmpty) {
        final id = stack.removeLast();
        if (!visited.add(id)) continue;
        component.add(id);
        stack.addAll(adjacency[id] ?? const {});
      }
      if (component.length < 2) continue;
      component.sort();
      final founder = component.first;
      final name = type == AllianceType.military
          ? 'Союз ${component.map((id) => _countryName(next, id)).join(', ')}'
          : 'Торговый союз ${component.map((id) => _countryName(next, id)).join(', ')}';
      result.add(
        Alliance(
          id: 'AL-${alliances.length + result.length + 1}',
          name: name,
          type: type,
          members: component,
          founderId: founder,
          createdDay: next.day,
          colorSeed: name.codeUnits.fold(0, (a, b) => a + b),
        ),
      );
    }
    return result;
  }

  alliances.addAll(build(militaryPairs, AllianceType.military));
  alliances.addAll(build(tradePairs, AllianceType.trade));
  return next.copyWith(alliances: alliances);
}

/// Название института/блока для интерфейса.
String institutionLabel(String code) {
  return switch (code) {
    'nato' => 'НАТО',
    'eu' => 'Европейский союз',
    'csto' => 'ОДКБ',
    'gcc' => 'Совет сотрудничества арабских государств',
    'asean' => 'АСЕАН',
    'mercosur' => 'МЕРКОСУР',
    'au' => 'Африканский союз',
    _ => '',
  };
}

/// Ключевые правила института для интерфейса.
String institutionRules(String code) {
  return switch (code) {
    'nato' => 'Совместная оборона: нападение на участника втягивает союз.',
    'eu' => 'Общий рынок: торговый рост и координация санкций.',
    'csto' => 'Военная помощь участникам и общие учения.',
    'gcc' => 'Энергетическая координация и совместная безопасность.',
    'asean' => 'Нейтралитет, консультации и экономическое сотрудничество.',
    'mercosur' => 'Таможенный союз и торговые преференции.',
    'au' => 'Коллективная безопасность и миротворчество.',
    _ => '',
  };
}

/// Активный эффект института в текущей модели.
String institutionEffectLabel(String code) {
  return switch (code) {
    'nato' =>
      'Эффект: +3 % к обороне участников, совместное вступление в войну.',
    'eu' => 'Эффект: +0,25 % к росту, координация санкций.',
    'csto' => 'Эффект: +3 % к обороне участников.',
    'gcc' => 'Эффект: +0,15 % к росту, +2 % к обороне.',
    'asean' => 'Эффект: +0,10 % к росту, страна не начинает войны первой.',
    'mercosur' => 'Эффект: +0,25 % к росту.',
    'au' => 'Эффект: +3 % к обороне участников.',
    _ => '',
  };
}

/// Голосование института по коллективным санкциям.
///
/// Члены союза голосуют по своим отношениям с целью. Если большинство
/// поддерживает, санкции вводят все проголосовавшие «за».
WorldState runInstitutionSanctionVote(
  WorldState state,
  String allianceId,
  String targetId,
) {
  final alliance = allianceById(state, allianceId);
  if (alliance == null || alliance.institution.isEmpty) return state;
  final target = state.countries[targetId];
  if (target == null || target.collapsed) return state;

  final voters = <String>[];
  var eligible = 0;
  for (final memberId in alliance.members) {
    if (memberId == targetId) continue;
    final member = state.countries[memberId];
    if (member == null || member.collapsed || !member.sovereign) continue;
    if (memberId == state.playerCountryId) continue;
    eligible += 1;
    final relation = relationBetween(state, memberId, targetId);
    if (relation <= -15) voters.add(memberId);
  }
  if (eligible == 0 || voters.length * 2 < eligible) return state;

  var next = state;
  var added = 0;
  for (final memberId in voters) {
    final already = next.sanctions.any(
      (sanction) =>
          sanction.senderId == memberId &&
          sanction.targetId == targetId &&
          sanction.isActiveOn(next.day),
    );
    if (already) continue;
    next = next.copyWith(
      sanctions: [
        ...next.sanctions,
        Sanction(
          senderId: memberId,
          targetId: targetId,
          startDay: next.day,
          expiresDay: next.day + 365,
          severity: 1,
        ),
      ],
    );
    added += 1;
  }
  if (added == 0) return state;
  final label = institutionLabel(alliance.institution);
  next = recordAiDecision(
    next,
    countryId: alliance.founderId,
    action: 'institution',
    targetId: targetId,
    summary:
        '$label проголосовал за санкции против '
        '${next.countries[targetId]?.name ?? targetId}.',
    factors: [
      AiDecisionFactor('Голосов за', voters.length),
      AiDecisionFactor('Участников', eligible),
    ],
  );
  return next.copyWith(
    news: [
      NewsItem(
        day: next.day,
        title: 'Санкции института',
        body:
            '$label: ${voters.length} из $eligible участников '
            'проголосовали за санкции против '
            '${next.countries[targetId]?.name ?? targetId}.',
        type: 'diplomacy',
        importance: NewsImportance.major,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
}

double allianceGrowthBonus(WorldState state, String countryId) {
  // Торговый блок не должен быть бесплатным ускорителем: бонус небольшой
  // и отключается войной или санкциями против страны.
  if (state.wars.any((war) => war.involves(countryId))) return 0;
  if (state.sanctions.any(
    (sanction) =>
        sanction.targetId == countryId && sanction.isActiveOn(state.day),
  )) {
    return 0;
  }
  var bonus = institutionGrowthBonus(state, countryId);
  for (final alliance in state.alliances) {
    if (!alliance.involves(countryId) || alliance.type != AllianceType.trade) {
      continue;
    }
    bonus += (alliance.members.length - 1) * 0.002;
  }
  return bonus.clamp(0.0, 0.014);
}

/// Вклад конкретных институтов в экономику: общий рынок ЕС и МЕРКОСУР,
/// энергетическая координация GCC, консультации АСЕАН.
double institutionGrowthBonus(WorldState state, String countryId) {
  if (state.wars.any((war) => war.involves(countryId))) return 0;
  if (state.sanctions.any(
    (sanction) =>
        sanction.targetId == countryId && sanction.isActiveOn(state.day),
  )) {
    return 0;
  }
  var bonus = 0.0;
  for (final alliance in state.alliances) {
    if (!alliance.involves(countryId)) continue;
    switch (alliance.institution) {
      case 'eu':
      case 'mercosur':
        bonus += 0.0025;
      case 'gcc':
        bonus += 0.0015;
      case 'asean':
        bonus += 0.0010;
    }
  }
  return bonus.clamp(0.0, 0.006);
}

/// Институты коллективной обороны дают небольшую прибавку к обороне.
double institutionDefenseBonus(WorldState state, String countryId) {
  var bonus = 0.0;
  for (final alliance in state.alliances) {
    if (!alliance.involves(countryId) ||
        alliance.type != AllianceType.military) {
      continue;
    }
    switch (alliance.institution) {
      case 'nato':
      case 'csto':
      case 'au':
        bonus += 0.03;
      case 'gcc':
        bonus += 0.02;
    }
  }
  return bonus.clamp(0.0, 0.06);
}

/// АСЕАН придерживается нейтралитета: его члены не начинают новые войны
/// без прямой угрозы.
bool institutionForbidsOffensiveWar(WorldState state, String countryId) {
  return state.alliances.any(
    (alliance) =>
        alliance.institution == 'asean' && alliance.involves(countryId),
  );
}

double allianceTechBonus(WorldState state, String countryId) {
  if (state.wars.any((war) => war.involves(countryId))) return 0;
  if (state.sanctions.any(
    (sanction) =>
        sanction.targetId == countryId && sanction.isActiveOn(state.day),
  )) {
    return 0;
  }
  var bonus = 0.0;
  for (final alliance in state.alliances) {
    if (!alliance.involves(countryId) || alliance.type != AllianceType.trade) {
      continue;
    }
    bonus += (alliance.members.length - 1) * 0.0001;
  }
  return bonus.clamp(0.0, 0.001);
}
