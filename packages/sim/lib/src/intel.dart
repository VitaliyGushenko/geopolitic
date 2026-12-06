import 'dart:math' as math;

import 'models.dart';
import 'rng.dart';

class IntelOutcome {
  const IntelOutcome({
    required this.state,
    required this.ok,
    required this.success,
    required this.chance,
    required this.message,
  });

  final WorldState state;

  /// Операцию удалось запустить (хватило денег и не было кулдауна).
  final bool ok;

  /// Операция завершилась успехом, а не провалом.
  final bool success;

  /// Шанс успеха на момент запуска, в процентах.
  final int chance;

  final String message;
}

const int _maxNews = 80;
const int _maxMissions = 200;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

IntelOutcome _failure(WorldState state, String message, {int chance = 0}) {
  return IntelOutcome(
    state: state,
    ok: false,
    success: false,
    chance: chance,
    message: message,
  );
}

IntelOutcome _done(
  WorldState state,
  String message, {
  required bool success,
  required int chance,
}) {
  return IntelOutcome(
    state: state,
    ok: true,
    success: success,
    chance: chance,
    message: message,
  );
}

String? _targetError(WorldState state, String other) {
  if (other == state.playerCountryId) {
    return 'Нельзя проводить операцию против собственной страны';
  }
  if (!state.countries.containsKey(other)) {
    return 'Страна не найдена';
  }
  return null;
}

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  String type = 'intel',
  NewsImportance importance = NewsImportance.normal,
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: type,
    importance: importance,
  );
  return state.copyWith(
    news: [item, ...state.news].take(_maxNews).toList(growable: false),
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

WorldState _changeRelation(WorldState state, String other, int delta) {
  final key = relationKey(state.playerCountryId, other);
  final value = (relationBetween(state, state.playerCountryId, other) + delta)
      .clamp(-100, 100)
      .toInt();
  return state.copyWith(relations: {...state.relations, key: value});
}

// Импорт math используется в стоимости и эффектах ниже.

/// Стоимость операции: зависит от экономики игрока и масштаба цели.
double intelOperationCost(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  final targetGdp = state.countries[targetId]?.gdp ?? 0;
  final base = math.max(state.player.gdp, targetGdp * 0.25);
  return math.max(0.000001, base * type.moneyShare);
}

IntelMission? lastIntelMission(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  for (final mission in state.intelMissions.reversed) {
    if (mission.actorId == state.playerCountryId &&
        mission.targetId == targetId &&
        mission.type == type) {
      return mission;
    }
  }
  return null;
}

int intelCooldownRemaining(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  final mission = lastIntelMission(state, targetId, type);
  if (mission == null) return 0;
  final elapsed = state.day - mission.day;
  return math.max(0, type.cooldownDays - elapsed);
}

double _successChance(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  final player = state.player;
  final target = state.countries[targetId];
  if (target == null) return 0;

  var chance = type.baseChance;
  chance += ((player.intelShare - 0.005) / 0.005) * 0.15;
  chance -= ((target.intelShare - 0.005) / 0.005) * 0.12;
  for (final effect in state.intelEffects) {
    if (effect.type == IntelEffectType.counterintelligence &&
        effect.targetId == targetId &&
        effect.isActiveOn(state.day)) {
      chance -= effect.magnitude * 0.5;
    }
  }

  switch (type) {
    case IntelOperationType.reconnaissance:
      break;
    case IntelOperationType.techTheft:
      chance += (player.tech - target.tech) * 0.04;
    case IntelOperationType.sabotage:
      chance += (player.tech - target.tech) * 0.03;
      chance -= (target.stability - 60) * 0.001;
    case IntelOperationType.destabilization:
      chance -= (target.stability - 60) * 0.003;
  }

  return chance.clamp(0.10, 0.90);
}

/// Шанс успеха операции в процентах.
int intelSuccessChance(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  return (_successChance(state, targetId, type) * 100).round();
}

IntelReveal? activeIntelReveal(
  WorldState state,
  String actorId,
  String targetId,
) {
  for (final reveal in state.intelReveals) {
    if (reveal.actorId == actorId &&
        reveal.targetId == targetId &&
        reveal.isActiveOn(state.day)) {
      return reveal;
    }
  }
  return null;
}

bool isIntelRevealed(WorldState state, String targetId) {
  return activeIntelReveal(state, state.playerCountryId, targetId) != null;
}

List<IntelEffect> activeIntelEffectsAgainst(WorldState state, String targetId) {
  return state.intelEffects
      .where(
        (effect) => effect.targetId == targetId && effect.isActiveOn(state.day),
      )
      .toList(growable: false);
}

List<IntelEffect> intelEffectsCausedBy(WorldState state, String actorId) {
  return state.intelEffects
      .where(
        (effect) => effect.actorId == actorId && effect.isActiveOn(state.day),
      )
      .toList(growable: false);
}

List<IntelMission> recentIntelMissions(WorldState state, {int limit = 10}) {
  final missions = state.intelMissions.reversed
      .where(
        (mission) =>
            mission.actorId == state.playerCountryId ||
            mission.targetId == state.playerCountryId,
      )
      .take(limit)
      .toList(growable: false);
  return missions;
}

/// Годовой штраф к росту ВВП от саботажа.
double intelGrowthPenalty(WorldState state, String countryId) {
  var penalty = 0.0;
  for (final effect in state.intelEffects) {
    if (effect.type != IntelEffectType.sabotage ||
        effect.targetId != countryId ||
        !effect.isActiveOn(state.day)) {
      continue;
    }
    penalty += effect.magnitude;
  }
  return penalty.clamp(0.0, 0.06);
}

/// Дневной штраф к стабильности от дестабилизации.
double intelStabilityPenalty(WorldState state, String countryId) {
  var penalty = 0.0;
  for (final effect in state.intelEffects) {
    if (effect.type != IntelEffectType.destabilization ||
        effect.targetId != countryId ||
        !effect.isActiveOn(state.day)) {
      continue;
    }
    penalty += effect.magnitude;
  }
  return penalty.clamp(0.0, 0.20);
}

bool _hasSanctions(WorldState state, String sender, String target) {
  return state.sanctions.any(
    (sanction) =>
        sanction.senderId == sender &&
        sanction.targetId == target &&
        sanction.isActiveOn(state.day),
  );
}

/// Стоимость контрразведывательной проверки для страны.
double counterIntelCostFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  return math.max(0.001, country.gdp * 0.0004);
}

/// Базовый шанс контрразведки в процентах.
int counterIntelChanceFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  return (35 +
          (country.intelShare - 0.005) / 0.005 * 15 +
          (country.tech - 5) * 2)
      .clamp(10, 90)
      .round();
}

bool hasActiveCounterintel(WorldState state, String countryId) {
  return state.intelEffects.any(
    (effect) =>
        effect.type == IntelEffectType.counterintelligence &&
        effect.targetId == countryId &&
        effect.isActiveOn(state.day),
  );
}

/// Последняя раскрытая операция против страны за последние [days] дней.
IntelMission? recentExposedMissionAgainst(
  WorldState state,
  String countryId, {
  int days = 30,
}) {
  for (final mission in state.intelMissions.reversed) {
    if (mission.targetId == countryId &&
        mission.actorId != countryId &&
        mission.exposed &&
        state.day - mission.day <= days) {
      return mission;
    }
  }
  return null;
}

/// Обновить защитный эффект контрразведки страны.
WorldState applyCounterIntelEffect(
  WorldState state,
  String countryId, {
  double magnitude = 0.5,
}) {
  final effects = state.intelEffects
      .where(
        (effect) =>
            !(effect.type == IntelEffectType.counterintelligence &&
                effect.targetId == countryId),
      )
      .toList(growable: true);
  effects.insert(
    0,
    IntelEffect(
      type: IntelEffectType.counterintelligence,
      actorId: countryId,
      targetId: countryId,
      startDay: state.day,
      expiresDay: state.day + 30,
      magnitude: magnitude,
    ),
  );
  return state.copyWith(
    intelEffects: effects.take(40).toList(growable: false),
  );
}

/// Контрразведывательная проверка игрока: снижает шансы ИИ и ищет утечки.
IntelOutcome runCounterintelligence(WorldState state) {
  final cost = counterIntelCostFor(state, state.playerCountryId);
  if (state.player.treasury < cost) {
    return _failure(state, 'В казне недостаточно средств на контрразведку');
  }
  final chance = counterIntelChanceFor(state, state.playerCountryId);
  final roll = random01(
    state.seed,
    state.day,
    'counterintel|${state.playerCountryId}',
  );
  final success = roll * 100 < chance;
  var next = _updateCountry(
    state,
    state.playerCountryId,
    (country) => country.copyWith(treasury: country.treasury - cost),
  );

  if (!success) {
    next = _withNews(
      next,
      title: 'Контрразведка',
      body: 'Проверка не выявила утечек, но стоила денег.',
      type: 'intel',
    );
    return _done(next, 'Утечек не найдено.', success: false, chance: chance);
  }

  next = applyCounterIntelEffect(next, state.playerCountryId);
  final exposed = recentExposedMissionAgainst(next, state.playerCountryId);
  if (exposed != null) {
    next = _changeRelation(next, exposed.actorId, -10);
  }
  next = _withNews(
    next,
    title: 'Контрразведка',
    body: exposed == null
        ? 'Контрразведка усилила защиту на 30 дней.'
        : 'Контрразведка раскрыла операцию '
              '${_countryName(state, exposed.actorId)}. Отношения −10.',
    type: 'intel',
    importance: NewsImportance.major,
  );
  return _done(
    next,
    exposed == null
        ? 'Контрразведка усилена на 30 дней.'
        : 'Раскрыта операция ${_countryName(state, exposed.actorId)}.',
    success: true,
    chance: chance,
  );
}

/// Запустить разведывательную операцию против страны.
IntelOutcome runIntelOperation(
  WorldState state,
  String targetId,
  IntelOperationType type,
) {
  final error = _targetError(state, targetId);
  if (error != null) return _failure(state, error);

  final cooldown = intelCooldownRemaining(state, targetId, type);
  if (cooldown > 0) {
    return _failure(state, 'Операция ещё не готова: подожди $cooldown дн.');
  }

  if (type == IntelOperationType.reconnaissance &&
      isIntelRevealed(state, targetId)) {
    return _failure(state, 'Разведданные об этой стране ещё актуальны');
  }

  final cost = intelOperationCost(state, targetId, type);
  if (state.player.treasury < cost) {
    return _failure(state, 'В казне недостаточно средств на операцию');
  }

  final chance = intelSuccessChance(state, targetId, type);
  final roll = random01(
    state.seed,
    state.day,
    'intel|${type.code}|${state.playerCountryId}|$targetId',
  );
  final success = roll < _successChance(state, targetId, type);

  final mission = IntelMission(
    actorId: state.playerCountryId,
    targetId: targetId,
    type: type,
    day: state.day,
    success: success,
    exposed: !success,
  );

  var next = _updateCountry(
    state,
    state.playerCountryId,
    (country) => country.copyWith(treasury: country.treasury - cost),
  );

  final missions = [...next.intelMissions, mission];
  if (missions.length > _maxMissions) {
    missions.removeRange(0, missions.length - _maxMissions);
  }
  next = next.copyWith(intelMissions: missions);

  if (!success) {
    return _handleFailure(next, targetId, type, chance);
  }

  final country = _countryName(next, targetId);
  switch (type) {
    case IntelOperationType.reconnaissance:
      final reveal = IntelReveal(
        actorId: state.playerCountryId,
        targetId: targetId,
        startDay: next.day,
        expiresDay: next.day + type.effectDays,
      );
      next = next.copyWith(
        intelReveals: [
          ...next.intelReveals.where(
            (existing) =>
                !(existing.actorId == state.playerCountryId &&
                    existing.targetId == targetId),
          ),
          reveal,
        ],
      );
      next = _withNews(
        next,
        title: 'Разведка',
        body:
            'Получены данные об экономике и армии $country. '
            'Данные актуальны 30 дней.',
      );
      return _done(
        next,
        'Разведданные о $country получены на 30 дней.',
        success: true,
        chance: chance,
      );

    case IntelOperationType.techTheft:
      final player = next.player;
      final tech = math.min(10.0, player.tech + 0.2);
      next = _updateCountry(
        next,
        state.playerCountryId,
        (country) => country.copyWith(tech: tech),
      );
      next = _withNews(
        next,
        title: 'Кража технологий',
        body:
            'Агенты добыли технологии $country. '
            'Технологии: ${tech.toStringAsFixed(1)}.',
      );
      return _done(
        next,
        'Технологии улучшены до ${tech.toStringAsFixed(1)}.',
        success: true,
        chance: chance,
      );

    case IntelOperationType.sabotage:
      final target = next.countries[targetId]!;
      final loss = math.min(target.treasury, target.gdp * 0.004);
      next = _updateCountry(
        next,
        targetId,
        (country) =>
            country.copyWith(treasury: math.max(0.0, country.treasury - loss)),
      );
      next = next.copyWith(
        intelEffects: [
          ...next.intelEffects,
          IntelEffect(
            type: IntelEffectType.sabotage,
            actorId: state.playerCountryId,
            targetId: targetId,
            startDay: next.day,
            expiresDay: next.day + type.effectDays,
            magnitude: 0.03,
          ),
        ],
      );
      next = _withNews(
        next,
        title: 'Экономический саботаж',
        body:
            'Диверсия против $country: казна потеряла '
            '${loss.toStringAsFixed(2)} млрд, рост ВВП снижен на 3% '
            'на 90 дней.',
      );
      return _done(
        next,
        'Саботаж удался: цель потеряла ${loss.toStringAsFixed(2)} млрд.',
        success: true,
        chance: chance,
      );

    case IntelOperationType.destabilization:
      final target = next.countries[targetId]!;
      final stability = (target.stability - 8).clamp(0.0, 100.0);
      next = _updateCountry(
        next,
        targetId,
        (country) => country.copyWith(stability: stability),
      );
      next = next.copyWith(
        intelEffects: [
          ...next.intelEffects,
          IntelEffect(
            type: IntelEffectType.destabilization,
            actorId: state.playerCountryId,
            targetId: targetId,
            startDay: next.day,
            expiresDay: next.day + type.effectDays,
            magnitude: 0.05,
          ),
        ],
        regions: {
          ...next.regions,
          for (final entry in next.regions.entries)
            entry.key: entry.value.countryId == targetId
                ? entry.value.copyWith(
                    unrest: (entry.value.unrest + 15).clamp(0.0, 100.0),
                  )
                : entry.value,
        },
      );
      next = _withNews(
        next,
        title: 'Дестабилизация',
        body:
            'Операция против $country: стабильность −8, '
            'недовольство в регионах растёт.',
      );
      return _done(
        next,
        'Стабильность $country снижена на 8.',
        success: true,
        chance: chance,
      );
  }
}

IntelOutcome _handleFailure(
  WorldState state,
  String targetId,
  IntelOperationType type,
  int chance,
) {
  final country = _countryName(state, targetId);
  final relationDelta = switch (type) {
    IntelOperationType.reconnaissance => -8,
    IntelOperationType.techTheft => -15,
    IntelOperationType.sabotage => -25,
    IntelOperationType.destabilization => -25,
  };

  var next = _changeRelation(state, targetId, relationDelta);
  final extra = <String>[];

  final hadAlliance = next.treaties.any(
    (treaty) =>
        treaty.type == TreatyType.militaryAlliance &&
        treaty.involves(state.playerCountryId) &&
        treaty.other(state.playerCountryId) == targetId &&
        treaty.isActiveOn(state.day),
  );
  if (hadAlliance) {
    next = next.copyWith(
      treaties: next.treaties
          .where(
            (treaty) =>
                !(treaty.type == TreatyType.militaryAlliance &&
                    treaty.involves(state.playerCountryId) &&
                    treaty.other(state.playerCountryId) == targetId),
          )
          .toList(growable: false),
    );
    next = _changeRelation(next, targetId, -10);
    extra.add('Военный союз разорван.');
  }

  final severe =
      type == IntelOperationType.sabotage ||
      type == IntelOperationType.destabilization;
  if (severe) {
    next = _updateCountry(
      next,
      state.playerCountryId,
      (country) => country.copyWith(
        stability: (country.stability - 1).clamp(0.0, 100.0),
        legitimacy: (country.legitimacy - 3).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport - 2).clamp(0.0, 100.0),
      ),
    );
    extra.add('Политический скандал: легитимность и элиты недовольны.');
    if (!_hasSanctions(next, targetId, state.playerCountryId)) {
      final target = next.countries[targetId]!;
      final player = next.player;
      final severity = target.gdp >= player.gdp * 2
          ? 3
          : target.gdp >= player.gdp
          ? 2
          : 1;
      next = next.copyWith(
        sanctions: [
          ...next.sanctions,
          Sanction(
            senderId: targetId,
            targetId: state.playerCountryId,
            startDay: next.day,
            expiresDay: next.day + 180,
            severity: severity,
          ),
        ],
      );
      extra.add('Введены санкции против вас (инициатор: $country).');
    }
  }

  final extraText = extra.isEmpty ? '' : ' ${extra.join(' ')}';

  next = _withNews(
    next,
    title: 'Провал операции',
    body:
        'Операция «${type.label}» против $country раскрыта. '
        'Отношения ухудшились.$extraText',
  );

  return _done(
    next,
    'Провал: операция раскрыта. Цель: $country.$extraText',
    success: false,
    chance: chance,
  );
}
