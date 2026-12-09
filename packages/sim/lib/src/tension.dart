import 'dart:math' as math;

import 'alliances.dart';
import 'army_orders.dart';
import 'decisions.dart';
import 'diplomacy.dart';
import 'mobilization.dart';
import 'models.dart';
import 'notes.dart';
import 'rng.dart';
import 'war.dart';

/// Уровень, с которого сосредоточение войск у границы считается угрозой.
const int tensionThreatThreshold = 35;

/// Уровень, с которого страна присылает официальное письмо и начинает
/// следить за сосредоточением, ещё до объявления войны.
const int tensionAlertThreshold = 28;

/// Во сколько раз войска у границы должны превышать равномерное
/// распределение, чтобы страна встревожилась даже после собственной
/// мобилизации, которая меняет абсолютные уровни.
const double tensionAlertConcentration = 1.15;

/// Концентрация, с которой сосредоточение считается угрозой.
const double tensionThreatConcentration = 1.4;

/// Сколько дней должно пройти между первым предупреждением и эскалацией.
const int tensionEscalationDelayDays = 1;

/// Минимальная группировка у границы, которая вообще может быть угрозой, тыс.
const double tensionMinTroops = 5;

/// Во сколько раз войска у границы должны превышать равномерное
/// распределение, чтобы это считалось сосредоточением, а не гарнизоном.
const double tensionMinConcentration = 1.5;

/// Сколько дней между предупреждениями одной и той же стране.
const int troopWarningCooldownDays = 14;

/// Общий лимит писем игроку: даже разные соседи не должны присылать
/// требования каждый день.
const int troopWarningGlobalCooldownDays = 3;

/// Сколько дней между новостями о напряжённости между странами ИИ.
/// Сводка не должна превращаться в ежедневную ленту тревог.
const int aiTensionNewsCooldownDays = 180;

/// Общий лимит новостей о напряжённости в мире.
const int aiTensionGlobalCooldownDays = 30;

/// Какая доля войск уходит с границы при отводе.
const double withdrawShare = 0.7;

/// Сосредоточение войск одной страны у границы другой.
class BorderTension {
  const BorderTension({
    required this.fromId,
    required this.toId,
    required this.troops,
    required this.opposing,
    required this.share,
    required this.concentration,
    required this.level,
  });

  /// Кто стягивает войска.
  final String fromId;

  /// У чьей границы они стоят.
  final String toId;

  /// Войска у границы, тыс.
  final double troops;

  /// Войска другой стороны на том же участке, тыс.
  final double opposing;

  /// Доля армии, выдвинутая к границе, 0–1.
  final double share;

  /// Во сколько раз войска у границы превышают равномерное распределение.
  final double concentration;

  /// Уровень напряжённости, 0–100.
  final int level;

  /// Сосед уже должен обратить внимание на такое сосредоточение.
  bool get isAlert =>
      troops >= tensionMinTroops &&
      (level >= tensionAlertThreshold ||
          concentration >= tensionAlertConcentration);

  bool get isThreat =>
      troops >= tensionMinTroops &&
      troops >= opposing * 1.25 &&
      (level >= tensionThreatThreshold ||
          concentration >= tensionThreatConcentration);
}

/// Снимок войск на общих границах: считается одним проходом по регионам.
class BorderPicture {
  const BorderPicture(this._troops, this._borderRegions, this._regions);

  final Map<String, double> _troops;
  final Map<String, int> _borderRegions;
  final Map<String, int> _regions;

  /// Войска страны [a] в регионах, граничащих со страной [b].
  double troopsAt(String a, String b) => _troops['$a>$b'] ?? 0;

  /// Сколько регионов страны [a] граничат со страной [b].
  int borderRegionsOf(String a, String b) => _borderRegions['$a>$b'] ?? 0;

  /// Сколько регионов контролирует страна [countryId].
  int regionsOf(String countryId) => _regions[countryId] ?? 0;

  /// Страны, имеющие общую границу с [countryId].
  Set<String> neighborsOf(String countryId) {
    final result = <String>{};
    for (final key in _borderRegions.keys) {
      final separator = key.indexOf('>');
      if (separator < 0) continue;
      if (key.substring(0, separator) == countryId) {
        result.add(key.substring(separator + 1));
      }
    }
    return result;
  }
}

BorderPicture borderPicture(WorldState state) {
  final troops = <String, double>{};
  final borderRegions = <String, int>{};
  final regions = <String, int>{};
  for (final region in state.regions.values) {
    final controller = region.controllerId;
    regions[controller] = (regions[controller] ?? 0) + 1;
    final seen = <String>{};
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor == null || neighbor.controllerId == controller) continue;
      final other = neighbor.controllerId;
      if (!seen.add(other)) continue;
      final key = '$controller>$other';
      troops[key] = (troops[key] ?? 0) + region.troops;
      borderRegions[key] = (borderRegions[key] ?? 0) + 1;
    }
  }
  return BorderPicture(troops, borderRegions, regions);
}

/// Войска страны [a] в регионах, граничащих со страной [b].
double borderTroops(WorldState state, String a, String b) =>
    borderPicture(state).troopsAt(a, b);

/// Регионы страны [a], которые граничат со страной [b].
Set<String> borderRegionIdsBetween(WorldState state, String a, String b) {
  final result = <String>{};
  for (final region in state.regions.values) {
    if (region.controllerId != a) continue;
    for (final neighborId in region.neighbors) {
      if (state.regions[neighborId]?.controllerId == b) {
        result.add(region.id);
        break;
      }
    }
  }
  return result;
}

BorderTension borderTension(
  WorldState state,
  String from,
  String to, {
  BorderPicture? picture,
}) {
  final snapshot = picture ?? borderPicture(state);
  final troops = snapshot.troopsAt(from, to);
  final opposing = snapshot.troopsAt(to, from);
  final fromCountry = state.countries[from];
  final toCountry = state.countries[to];
  if (fromCountry == null || toCountry == null || troops <= 0) {
    return BorderTension(
      fromId: from,
      toId: to,
      troops: troops,
      opposing: opposing,
      share: 0,
      concentration: 0,
      level: 0,
    );
  }

  final share = (troops / math.max(fromCountry.army, 0.1)).clamp(0.0, 1.0);
  // Сколько войск стояло бы у границы при равномерном распределении.
  final expected =
      fromCountry.army *
      snapshot.borderRegionsOf(from, to) /
      math.max(snapshot.regionsOf(from), 1);
  final concentration = troops / math.max(expected, 0.1);
  // Масса группировки относительно половины армии соседа.
  final mass = (troops / math.max(toCountry.army * 0.5, 1)).clamp(0.0, 1.0);
  // Перевес над собственным заслоном соседа.
  final surplus = ((troops - opposing) / math.max(toCountry.army * 0.25, 1))
      .clamp(0.0, 1.0);
  var level = ((mass + surplus) * 50).round();
  if (concentration < tensionMinConcentration) {
    level = math.min(
      level,
      (concentration / tensionMinConcentration * 40).round(),
    );
  }
  return BorderTension(
    fromId: from,
    toId: to,
    troops: troops,
    opposing: opposing,
    share: share,
    concentration: concentration,
    level: level.clamp(0, 100),
  );
}

/// Кто угрожает стране [countryId] сосредоточением войск у её границ.
List<BorderTension> threatsTo(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) => _tensionsTo(
  state,
  countryId,
  picture: picture,
  test: (tension) => tension.isThreat,
);

/// Кому страна [countryId] угрожает сосредоточением войск.
List<BorderTension> threatsFrom(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) => _tensionsFrom(
  state,
  countryId,
  picture: picture,
  test: (tension) => tension.isThreat,
);

/// Кто уже заметно стянул войска к границе [countryId], даже если это
/// пока не полноценная угроза.
List<BorderTension> alertsTo(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) => _tensionsTo(
  state,
  countryId,
  picture: picture,
  test: (tension) => tension.isAlert,
);

/// Кого страна [countryId] встревожила своим сосредоточением.
List<BorderTension> alertsFrom(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) => _tensionsFrom(
  state,
  countryId,
  picture: picture,
  test: (tension) => tension.isAlert,
);

List<BorderTension> _tensionsTo(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
  required bool Function(BorderTension tension) test,
}) {
  final snapshot = picture ?? borderPicture(state);
  final result = <BorderTension>[];
  for (final other in snapshot.neighborsOf(countryId)) {
    if (other == countryId) continue;
    if (warBetween(state, countryId, other) != null) continue;
    if (sameMilitaryAlliance(state, countryId, other)) continue;
    final tension = borderTension(state, other, countryId, picture: snapshot);
    if (test(tension)) result.add(tension);
  }
  result.sort((a, b) => b.level.compareTo(a.level));
  return result;
}

List<BorderTension> _tensionsFrom(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
  required bool Function(BorderTension tension) test,
}) {
  final snapshot = picture ?? borderPicture(state);
  final result = <BorderTension>[];
  for (final other in snapshot.neighborsOf(countryId)) {
    if (other == countryId) continue;
    if (warBetween(state, countryId, other) != null) continue;
    if (sameMilitaryAlliance(state, countryId, other)) continue;
    final tension = borderTension(state, countryId, other, picture: snapshot);
    if (test(tension)) result.add(tension);
  }
  result.sort((a, b) => b.level.compareTo(a.level));
  return result;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) =>
    state.countries[id]?.name ?? id;

String _troops(double value) => '${value.toStringAsFixed(1)} тыс.';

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
        type: 'diplomacy',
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

/// Ежедневная реакция ИИ на сосредоточение войск у границ.
WorldState advanceTension(WorldState state) {
  var next = state;
  final picture = borderPicture(state);
  final active = activeCountryIds(state);
  final ids =
      state.countries.keys
          .where(
            (id) =>
                state.countries[id]?.sovereign == true &&
                state.countries[id]?.collapsed != true &&
                active.contains(id),
          )
          .toList()
        ..sort();
  final offset = state.day % 3;
  final alerted = <String>{};
  for (final id in ids) {
    if (alertsTo(state, id, picture: picture).isNotEmpty) alerted.add(id);
  }
  final previousThreatDays = <String, int>{
    for (final id in alerted)
      id: state.countries[id]?.lastThreatDay ?? neverThreatenedDay,
  };
  for (final id in alerted) {
    final country = next.countries[id];
    if (country == null) continue;
    next = next.copyWith(
      countries: {
        ...next.countries,
        id: country.copyWith(lastThreatDay: state.day),
      },
    );
  }

  for (var index = offset; index < ids.length; index += 3) {
    final id = ids[index];
    if (id == state.playerCountryId) continue;
    final alerts = alertsTo(next, id, picture: picture);
    if (alerts.isEmpty) continue;
    final top = alerts.first;

    final previousThreatDay = previousThreatDays[id] ?? neverThreatenedDay;

    // Первое обнаружение — только письмо. Если сосредоточение сохраняется
    // на следующей проверке, ИИ стягивает войска и начинает частичную
    // мобилизацию.
    final escalate =
        top.isThreat &&
        previousThreatDay != neverThreatenedDay &&
        state.day - previousThreatDay >= tensionEscalationDelayDays;
    if (escalate) {
      next = aiConcentrateAgainst(next, id, top.fromId);
      if (!next.wars.any((war) => war.involves(id))) {
        next = aiPartlyMobilizeIfThreatened(next, id);
      }
    }

    if (top.fromId == state.playerCountryId) {
      next = maybeWarnPlayer(next, id, top);
    } else {
      next = _noteAiTension(next, id, top);
    }
  }

  // Если угроза спала и войны нет, мобилизация ИИ сворачивается.
  // Игрок отменяет свою мобилизацию сам.
  for (final id in ids) {
    if (id == state.playerCountryId) continue;
    next = demobilizeIfCalm(next, id, threatened: alerted.contains(id));
  }
  return next;
}

/// Стягивает войска страны [countryId] к границе с [threatId].
WorldState aiConcentrateAgainst(
  WorldState state,
  String countryId,
  String threatId,
) {
  final country = state.countries[countryId];
  if (country == null || countryId == threatId) return state;
  if (country.lastFrontDay >= 0 &&
      state.day - country.lastFrontDay < frontFormationCooldownDays) {
    return state;
  }

  final border = <String>[];
  for (final region in state.regions.values) {
    if (region.controllerId != countryId) continue;
    for (final neighborId in region.neighbors) {
      if (state.regions[neighborId]?.controllerId == threatId) {
        border.add(region.id);
        break;
      }
    }
  }
  if (border.isEmpty) return state;

  // Сосредоточение идёт теми же колоннами, что и у игрока: без телепорта.
  // 35% армии на границу — это угроза, а не всеобщая война.
  return formFront(
    state,
    countryId: countryId,
    targetRegionIds: border.take(8).toList(growable: false),
    share: 0.35,
  ).state;
}

/// Официальное письмо игроку с требованием отвести войска от границы.
WorldState maybeWarnPlayer(
  WorldState state,
  String countryId,
  BorderTension tension,
) {
  if (state.pendingPeace != null || state.pendingEvent != null) {
    return state;
  }
  if (state.day < 3) return state;
  final playerId = state.playerCountryId;
  if (warBetween(state, countryId, playerId) != null) return state;
  final country = state.countries[countryId];
  if (country == null) return state;

  final key = relationKey(countryId, playerId);
  final last = state.warningDays[key];
  if (last != null && state.day - last < troopWarningCooldownDays) {
    return state;
  }
  final globalLast = state.warningDays['troop-warning-global'];
  if (globalLast != null &&
      state.day - globalLast < troopWarningGlobalCooldownDays) {
    return state;
  }

  final share = (tension.share * 100).round();
  final countryMobilization = country.mobilization;
  final mobilizationText = countryMobilization == MobilizationLevel.partial
      ? ' Мы уже начали частичную мобилизацию.'
      : countryMobilization == MobilizationLevel.full
      ? ' Мы уже объявили всеобщую мобилизацию.'
      : '';
  final text =
      'Мы не хотим войны. У нашей границы сосредоточено '
      '${_troops(tension.troops)} ваших солдат — это $share% вашей армии, '
      'тогда как наши силы на этом участке — ${_troops(tension.opposing)}. '
      'Отведите войска, и мы сохраним добрососедские отношения. '
      'Если они останутся, мы будем вынуждены стянуть собственные войска к '
      'границе, повысить расходы на оборону и разведку, искать союзников и '
      'применить экономические меры.$mobilizationText';
  final note = PendingNote(
    id: 'warn|$countryId|${state.day}',
    kind: NoteKind.troopWarning,
    fromCountryId: countryId,
    day: state.day,
    troopsAtBorder: tension.troops,
    opposingTroops: tension.opposing,
    level: tension.level,
    text: text,
  );
  final next = enqueueNote(
    state.copyWith(
      warningDays: {
        ...state.warningDays,
        key: state.day,
        'troop-warning-global': state.day,
      },
    ),
    note,
  );
  return _withNews(
    next,
    title: 'Официальное письмо',
    body: '${country.name} требует отвести войска от границы.',
    importance: NewsImportance.major,
  );
}

WorldState _noteAiTension(
  WorldState state,
  String countryId,
  BorderTension tension,
) {
  final key = relationKey(countryId, tension.fromId);
  final last = state.warningDays[key];
  if (last != null && state.day - last < aiTensionNewsCooldownDays) {
    return state;
  }
  final globalLast = state.warningDays['ai-tension-global'];
  if (globalLast != null &&
      state.day - globalLast < aiTensionGlobalCooldownDays) {
    return state;
  }
  final next = state.copyWith(
    warningDays: {
      ...state.warningDays,
      key: state.day,
      'ai-tension-global': state.day,
    },
  );
  return _withNews(
    _changeRelationBetween(next, countryId, tension.fromId, -3),
    title: 'Напряжённость на границе',
    body:
        '${_countryName(state, tension.fromId)} стягивает войска к границе '
        '${_countryName(state, countryId)}: ${_troops(tension.troops)} '
        'против ${_troops(tension.opposing)}.',
    importance: NewsImportance.minor,
  );
}

/// Факторы, которые объясняют обеспокоенность страны в письме.
List<DecisionFactor> troopWarningFactors(WorldState state, PendingNote note) {
  final from = state.countries[note.fromCountryId];
  final relation = relationBetween(
    state,
    note.fromCountryId,
    state.playerCountryId,
  );
  final factors = <DecisionFactor>[
    DecisionFactor('Ваши войска у нашей границы', note.level),
  ];
  if (note.opposingTroops > 0) {
    final cover = (note.opposingTroops / math.max(note.troopsAtBorder, 1) * 20)
        .round()
        .clamp(1, 20);
    factors.add(DecisionFactor('Наши силы на этом участке', -cover));
  }
  if (relation != 0) {
    // Хорошие отношения снижают обеспокоенность, плохие — усиливают.
    factors.add(DecisionFactor('Отношения между странами', -(relation ~/ 5)));
  }
  if (from != null) {
    factors.add(
      DecisionFactor(
        'Профиль: ${from.aiProfile.label.toLowerCase()}',
        switch (from.aiProfile) {
          AiProfile.aggressor => -6,
          AiProfile.defender => 8,
          AiProfile.trader => 4,
          AiProfile.opportunist => 0,
          AiProfile.isolationist => 2,
        },
      ),
    );
  }
  return factors;
}

class NoteOutcome {
  const NoteOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

/// Уводит часть войск страны [fromId] от границы с [toId] в резерв.
WorldState withdrawTroopsFromBorder(
  WorldState state,
  String fromId,
  String toId, {
  double share = withdrawShare,
}) {
  final regions = <String, RegionState>{};
  for (final entry in state.regions.entries) {
    final region = entry.value;
    if (region.controllerId != fromId || region.troops <= 0) continue;
    var borders = false;
    for (final neighborId in region.neighbors) {
      if (state.regions[neighborId]?.controllerId == toId) {
        borders = true;
        break;
      }
    }
    if (!borders) continue;
    regions[entry.key] = region.copyWith(
      troops: region.troops * (1 - share.clamp(0.0, 1.0)),
    );
  }
  if (regions.isEmpty) return state;
  return state.copyWith(regions: {...state.regions, ...regions});
}

/// Игрок сам отводит войска от границы страны [otherId].
WorldState playerWithdrawsFromBorder(WorldState state, String otherId) {
  final playerId = state.playerCountryId;
  final before = borderTroops(state, playerId, otherId);
  if (before <= 0) return state;
  var next = withdrawTroopsFromBorder(state, playerId, otherId);
  next = _changeRelationBetween(next, playerId, otherId, 5);
  if (next.pendingNote?.fromCountryId == otherId) {
    next = next.copyWith(clearPendingNote: true);
  }
  return _withNews(
    next,
    title: 'Войска отведены',
    body:
        'Вы отвели войска от границы ${_countryName(state, otherId)}. '
        'Отношения улучшились.',
  );
}

/// Ответ игрока на официальное письмо ИИ.
NoteOutcome respondToNote(WorldState state, {required bool withdraw}) {
  final note = state.pendingNote;
  if (note == null) {
    return NoteOutcome(
      state: state,
      ok: false,
      message: 'Нет письма для ответа',
    );
  }
  if (note.kind != NoteKind.troopWarning) {
    return NoteOutcome(
      state: state.copyWith(clearPendingNote: true),
      ok: false,
      message: 'На это письмо нельзя ответить',
    );
  }

  final playerId = state.playerCountryId;
  final from = state.countries[note.fromCountryId];
  final fromName = _countryName(state, note.fromCountryId);
  final key = relationKey(note.fromCountryId, playerId);
  var next = state.copyWith(
    clearPendingNote: true,
    warningDays: {...state.warningDays, key: state.day},
  );

  if (withdraw) {
    next = withdrawTroopsFromBorder(next, playerId, note.fromCountryId);
    next = _changeRelationBetween(next, playerId, note.fromCountryId, 10);
    next = _withNews(
      next,
      title: 'Войска отведены',
      body:
          'Вы отвели войска от границы $fromName. Отношения улучшились, '
          'напряжённость снята.',
    );
    return NoteOutcome(
      state: next,
      ok: true,
      message: 'Войска отведены. Отношения с $fromName: +10.',
    );
  }

  next = _changeRelationBetween(next, playerId, note.fromCountryId, -8);
  var message = 'Вы оставили войска у границы. Отношения с $fromName: −8.';
  if (from != null &&
      from.gdp >= state.player.gdp * 0.8 &&
      from.aiProfile != AiProfile.trader &&
      !hasSanctionsBy(state, note.fromCountryId, playerId) &&
      random01(state.seed, state.day, 'note-ignore|${note.fromCountryId}') <
          0.35) {
    final severity = from.gdp >= state.player.gdp * 2
        ? 3
        : from.gdp >= state.player.gdp
        ? 2
        : 1;
    next = next.copyWith(
      sanctions: [
        ...next.sanctions,
        Sanction(
          senderId: note.fromCountryId,
          targetId: playerId,
          startDay: next.day,
          expiresDay: next.day + 180,
          severity: severity,
        ),
      ],
    );
    message = '$message $fromName ввела санкции.';
  }
  next = _withNews(
    next,
    title: 'Предупреждение проигнорировано',
    body: '$fromName расценила ваши войска у границы как угрозу. $message',
    importance: NewsImportance.major,
  );
  return NoteOutcome(state: next, ok: true, message: message);
}
