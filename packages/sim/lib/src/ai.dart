import 'dart:math' as math;

import 'ai_log.dart';
import 'alliances.dart';
import 'diplomacy.dart';
import 'economy.dart';
import 'events.dart';
import 'geography.dart';
import 'intel.dart';
import 'memory.dart';
import 'mobilization.dart';
import 'models.dart';
import 'politics.dart';
import 'resources.dart';
import 'rng.dart';
import 'tension.dart';
import 'war.dart';
import 'war_politics.dart';

AiProfile aiProfileFor(int seed, String countryId) {
  var hash = seed & 0x7fffffff;
  for (final code in countryId.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return AiProfile.values[hash % AiProfile.values.length];
}

/// Уточняет профиль страны по её положению, экономике и угрозам.
///
/// Хеш остаётся только стартовой точкой и источником небольшого разброса:
/// агрессором становится милитаризованная страна с высоким реваншизмом,
/// торговцем — богатая прибрежная экономика, изоляционистом — небольшая
/// страна без соседей и ресурсных интересов.
WorldState refineAiProfiles(WorldState state) {
  final picture = borderPicture(state);
  final countries = <String, CountryState>{...state.countries};
  var changed = false;
  for (final entry in state.countries.entries) {
    final country = entry.value;
    if (!country.sovereign || country.collapsed) continue;
    final interests = nationalInterestsFor(
      state,
      country.id,
      picture: picture,
    );
    final threats = threatsTo(state, country.id, picture: picture).length;
    final neighbors = picture.neighborsOf(country.id).length;
    final armyShare = country.population > 0
        ? country.army / (country.population * 1000)
        : 0.0;
    final atWar = state.wars.any((war) => war.involves(country.id));
    final influenceDominant =
        interests.dominant == NationalInterest.influence;
    final securityDominant =
        interests.dominant == NationalInterest.security;
    final island = neighbors == 0;
    final majorPower = country.gdp >= 1200;
    final middlePower = country.gdp >= 300;
    AiProfile best;
    if (atWar) {
      best = country.army >= country.population * 1.5
          ? AiProfile.aggressor
          : AiProfile.defender;
    } else if (country.revanchism >= 25 ||
        country.militaryShare >= 0.03 ||
        (influenceDominant && majorPower) ||
        (country.government == GovernmentType.authoritarian &&
            middlePower &&
            country.militaryShare >= 0.02)) {
      best = AiProfile.aggressor;
    } else if (threats > 0) {
      best = AiProfile.defender;
    } else if (country.corruption >= 11 ||
        country.debtRatio >= 0.5 ||
        (influenceDominant && !majorPower)) {
      best = AiProfile.opportunist;
    } else if ((securityDominant && country.gdp < 500) ||
        country.stability < 40) {
      best = AiProfile.defender;
    } else if ((island && country.population < 8) ||
        country.population < 1.5 ||
        (country.population < 4 && armyShare < 0.0015)) {
      best = AiProfile.isolationist;
    } else {
      best = AiProfile.trader;
    }
    if (country.aiProfile != best) {
      countries[country.id] = country.copyWith(aiProfile: best);
      changed = true;
    }
  }
  return changed ? state.copyWith(countries: countries) : state;
}

enum NationalInterest { security, prosperity, influence, ideology }

class NationalInterestProfile {
  const NationalInterestProfile(this.weights);

  final Map<NationalInterest, double> weights;

  double operator [](NationalInterest interest) => weights[interest] ?? 0;

  NationalInterest get dominant {
    var best = NationalInterest.security;
    var bestValue = -1.0;
    for (final entry in weights.entries) {
      if (entry.value > bestValue) {
        bestValue = entry.value;
        best = entry.key;
      }
    }
    return best;
  }
}

/// Долгосрочная цель страны. План не хранится в сейве: он выводится из
/// положения страны и памяти, поэтому всегда объясним и не устаревает.
enum AiGoal {
  survive,
  secureBorder,
  secureResources,
  recoverTerritory,
  developEconomy,
  expandInfluence,
  containRival,
}

class AiNationalPlan {
  const AiNationalPlan({
    required this.goal,
    required this.targetId,
    required this.aggression,
    required this.diplomacy,
    required this.military,
    required this.reason,
  });

  final AiGoal goal;
  final String targetId;
  final double aggression;
  final double diplomacy;
  final double military;
  final String reason;
}

AiNationalPlan nationalPlanFor(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
  NationalInterestProfile? interests,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed) {
    return const AiNationalPlan(
      goal: AiGoal.survive,
      targetId: '',
      aggression: 0,
      diplomacy: 0,
      military: 1,
      reason: 'Страна потеряла регионы',
    );
  }
  final profile = interests ?? nationalInterestsFor(
    state,
    countryId,
    picture: picture,
  );
  War? war;
  for (final item in state.wars) {
    if (item.involves(countryId)) {
      war = item;
      break;
    }
  }
  if (war != null) {
    return AiNationalPlan(
      goal: AiGoal.survive,
      targetId: war.opponentLeaderOf(countryId),
      aggression: 0.8,
      diplomacy: 0.2,
      military: 1,
      reason: 'Идёт война',
    );
  }
  final threats = threatsTo(state, countryId, picture: picture);
  if (country.revanchism >= 45) {
    String target = '';
    var best = 0;
    for (final entry in country.memory.grudges.entries) {
      if (entry.value > best && state.countries[entry.key] != null) {
        best = entry.value;
        target = entry.key;
      }
    }
    if (target.isNotEmpty) {
      return AiNationalPlan(
        goal: AiGoal.recoverTerritory,
        targetId: target,
        aggression: 0.9,
        diplomacy: 0.2,
        military: 0.9,
        reason: 'Реваншизм и обида',
      );
    }
  }
  if (threats.isNotEmpty) {
    return AiNationalPlan(
      goal: AiGoal.secureBorder,
      targetId: threats.first.fromId,
      aggression: 0.35,
      diplomacy: 0.6,
      military: 0.8,
      reason: 'Угроза на границе',
    );
  }
  final dependence = resourceDependence(countryId, state: state);
  if (dependence >= 0.5) {
    final neighbors = picture?.neighborsOf(countryId) ?? const <String>{};
    String target = '';
    var best = 0.0;
    for (final otherId in neighbors) {
      final other = state.countries[otherId];
      if (other == null || other.collapsed || !other.sovereign) continue;
      final complement = resourceComplementarity(
        countryId,
        otherId,
        state: state,
      );
      if (complement > best) {
        best = complement;
        target = otherId;
      }
    }
    return AiNationalPlan(
      goal: AiGoal.secureResources,
      targetId: target,
      aggression: 0.6,
      diplomacy: 0.6,
      military: 0.5,
      reason: 'Зависимость от импорта ресурсов',
    );
  }
  if (profile[NationalInterest.prosperity] >=
      profile[NationalInterest.security]) {
    return AiNationalPlan(
      goal: AiGoal.developEconomy,
      targetId: '',
      aggression: 0.25,
      diplomacy: 0.9,
      military: 0.35,
      reason: 'Процветание важнее экспансии',
    );
  }
  if (profile[NationalInterest.influence] >=
      profile[NationalInterest.security]) {
    String target = '';
    var best = -1.0;
    final neighbors = picture?.neighborsOf(countryId) ?? const <String>{};
    for (final otherId in neighbors) {
      final other = state.countries[otherId];
      if (other == null || other.collapsed || !other.sovereign) continue;
      final score = other.gdp / math.max(1, country.gdp);
      if (score > best) {
        best = score;
        target = otherId;
      }
    }
    return AiNationalPlan(
      goal: target.isEmpty ? AiGoal.expandInfluence : AiGoal.containRival,
      targetId: target,
      aggression: 0.6,
      diplomacy: 0.55,
      military: 0.65,
      reason: 'Борьба за влияние',
    );
  }
  return AiNationalPlan(
    goal: AiGoal.developEconomy,
    targetId: '',
    aggression: 0.2,
    diplomacy: 0.8,
    military: 0.4,
    reason: 'Внутреннее развитие',
  );
}

/// Национальные интересы страны: не хеш, а производная её положения.
///
/// Они не заменяют профиль, но дают ИИ причину: богатая торговая страна
/// осторожнее начинает войны, а страна у границы с угрозой — наоборот.
NationalInterestProfile nationalInterestsFor(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) {
  final country = state.countries[countryId];
  if (country == null) {
    return const NationalInterestProfile({
      NationalInterest.security: 0.25,
      NationalInterest.prosperity: 0.25,
      NationalInterest.influence: 0.25,
      NationalInterest.ideology: 0.25,
    });
  }
  final atWar = state.wars.any((war) => war.involves(countryId));
  final threats = threatsTo(state, countryId, picture: picture).length;
  final worldGdp = state.countries.values
      .where((other) => !other.collapsed && other.sovereign)
      .fold<double>(0, (sum, other) => sum + other.gdp);
  final gdpShare = worldGdp > 0 ? country.gdp / worldGdp : 0.0;
  final dependence = resourceDependence(countryId, state: state);

  final security =
      0.20 +
      (atWar ? 0.35 : 0.0) +
      math.min(0.35, threats * 0.12) +
      ((50 - country.stability).clamp(0.0, 50.0) / 100) * 0.25;
  final prosperity =
      0.20 +
      dependence * 0.25 +
      (country.infrastructure / 100) * 0.15 +
      (country.tech - 5).clamp(-5.0, 5.0) * 0.02;
  final influence =
      0.20 +
      math.min(0.35, gdpShare * 1.5) +
      math.min(0.20, country.revanchism / 250) +
      (country.army / math.max(1.0, country.population * 8)) * 0.15;
  final ideology =
      0.20 +
      country.corruption / 500 +
      (country.legitimacy / 100) * 0.10 +
      (country.government == GovernmentType.democracy ? 0.05 : 0.0);
  return NationalInterestProfile({
    NationalInterest.security: security.clamp(0.0, 1.0),
    NationalInterest.prosperity: prosperity.clamp(0.0, 1.0),
    NationalInterest.influence: influence.clamp(0.0, 1.0),
    NationalInterest.ideology: ideology.clamp(0.0, 1.0),
  });
}

class _WarCandidate {
  const _WarCandidate(
    this.attackerId,
    this.defenderId, {
    this.factors = const [],
  });

  final String attackerId;
  final String defenderId;
  final List<AiDecisionFactor> factors;
}

class _AiAttack {
  const _AiAttack(this.source, this.target, {this.naval = false});

  final RegionState source;
  final RegionState target;

  /// Атака через море: источник и цель не являются соседями.
  final bool naval;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

/// Оценка чужой армии глазами страны ИИ.
///
/// ИИ не видит точную численность: ошибка зависит от его разведки
/// и контрразведки цели. Активные разведданные резко повышают точность.
double aiArmyEstimate(
  WorldState state,
  String observerId,
  String targetId,
  double actual,
) {
  if (actual <= 0) return 0;
  final observer = state.countries[observerId];
  final target = state.countries[targetId];
  if (observer == null || target == null) return actual;

  final hasReveal = state.intelReveals.any(
    (reveal) =>
        reveal.actorId == observerId &&
        reveal.targetId == targetId &&
        reveal.isActiveOn(state.day),
  );
  if (hasReveal) return actual;

  final uncertainty = (0.30 - observer.intelShare * 20 + target.intelShare * 8)
      .clamp(0.06, 0.35);
  final noise =
      (random01(
                state.seed,
                state.day,
                'ai-army-estimate|$observerId|$targetId',
              ) *
              2 -
          1) *
      uncertainty;
  return math.max(0.1, actual * (1 + noise));
}

/// Единая оценка чужого показателя глазами ИИ.
///
/// ИИ не должен видеть точный ВВП, технологии и стабильность без разведки.
/// Ошибка зависит от бюджета разведки наблюдателя и контрразведки цели;
/// активные разведданные дают точное значение.
double aiKnowledgeEstimate(
  WorldState state,
  String observerId,
  String targetId,
  double actual, {
  required String key,
  double baseUncertainty = 0.25,
}) {
  if (actual <= 0) return 0;
  final observer = state.countries[observerId];
  final target = state.countries[targetId];
  if (observer == null || target == null) return actual;

  final hasReveal = state.intelReveals.any(
    (reveal) =>
        reveal.actorId == observerId &&
        reveal.targetId == targetId &&
        reveal.isActiveOn(state.day),
  );
  if (hasReveal) return actual;

  final uncertainty =
      (baseUncertainty - observer.intelShare * 15 + target.intelShare * 6)
          .clamp(0.05, 0.40);
  final noise =
      (random01(
                state.seed,
                state.day,
                'ai-knowledge|$key|$observerId|$targetId',
              ) *
              2 -
          1) *
      uncertainty;
  return math.max(0.01, actual * (1 + noise));
}

double aiGdpEstimate(
  WorldState state,
  String observerId,
  String targetId,
  double actual,
) => aiKnowledgeEstimate(
  state,
  observerId,
  targetId,
  actual,
  key: 'gdp',
  baseUncertainty: 0.22,
);

double aiTechEstimate(
  WorldState state,
  String observerId,
  String targetId,
  double actual,
) => aiKnowledgeEstimate(
  state,
  observerId,
  targetId,
  actual,
  key: 'tech',
  baseUncertainty: 0.25,
);

double aiStabilityEstimate(
  WorldState state,
  String observerId,
  String targetId,
  double actual,
) => aiKnowledgeEstimate(
  state,
  observerId,
  targetId,
  actual,
  key: 'stability',
  baseUncertainty: 0.30,
);

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  String type = 'war',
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

WorldState _updateRegion(
  WorldState state,
  String regionId,
  RegionState Function(RegionState region) update,
) {
  final region = state.regions[regionId];
  if (region == null) return state;
  return state.copyWith(regions: {...state.regions, regionId: update(region)});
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

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final existing in state.wars)
        if (existing.id == war.id) war else existing,
    ],
  );
}

WorldState _removeWar(WorldState state, War war) {
  return state.copyWith(
    wars: state.wars.where((item) => item.id != war.id).toList(growable: false),
  );
}

/// Ежедневный шаг стратегического ИИ.
WorldState advanceAi(WorldState state) {
  var next = state;
  final countries = state.countries.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final active = activeCountryIds(state);
  final smallWorld = countries.length <= 32;
  final offset = state.day % (smallWorld ? 1 : 7);
  final step = smallWorld ? 1 : 7;
  final candidates = <_WarCandidate>[];
  // Один снимок границ на день: без него проверка фронта для каждой пары
  // стран сканирует все регионы и превращает ход в квадратичную задачу.
  final picture = borderPicture(state);

  // Страны в войне обрабатываются каждый день, а не раз в три дня: иначе
  // ИИ может неделями не замечать, что его фронт рушится.
  final atWarIds = <String>{
    for (final war in state.wars)
      ...war.attackerSide.where((id) => id != state.playerCountryId),
    for (final war in state.wars)
      ...war.defenderSide.where((id) => id != state.playerCountryId),
  };
  // Санкции, эмбарго и только что подписанные договоры — это события,
  // на которые страна должна отреагировать сразу, а не через три дня.
  for (final sanction in state.sanctions) {
    if (state.day - sanction.startDay > 1) continue;
    if (sanction.senderId != state.playerCountryId) {
      atWarIds.add(sanction.senderId);
    }
    if (sanction.targetId != state.playerCountryId) {
      atWarIds.add(sanction.targetId);
    }
  }
  for (final embargo in state.embargoes) {
    if (state.day - embargo.startDay > 1) continue;
    if (embargo.senderId != state.playerCountryId) {
      atWarIds.add(embargo.senderId);
    }
    if (embargo.targetId != state.playerCountryId) {
      atWarIds.add(embargo.targetId);
    }
  }
  for (final treaty in state.treaties) {
    if (state.day - treaty.startDay > 1) continue;
    if (treaty.a != state.playerCountryId) atWarIds.add(treaty.a);
    if (treaty.b != state.playerCountryId) atWarIds.add(treaty.b);
  }
  final orderedIds = <String>[];
  for (var index = offset; index < countries.length; index += step) {
    orderedIds.add(countries[index].id);
  }
  for (final id in atWarIds) {
    if (!orderedIds.contains(id)) orderedIds.add(id);
  }

  for (final id in orderedIds) {
    final current = next.countries[id];
    if (current == null ||
        current.collapsed ||
        !current.sovereign ||
        !active.contains(current.id)) {
      continue;
    }
    // ИИ не управляет страной игрока: бюджет, дипломатия и войны — его решения.
    if (current.id == state.playerCountryId) continue;
    final atWar = state.wars.any((war) => war.involves(current.id));

    // «Кабинет» страны собирается раз в неделю: бюджет и дипломатия
    // обновляются каждую седьмую итерацию, а не раз в 21 день, как было
    // при пересечении day % 3 и (day + index) % 7. Воюющие страны
    // обрабатываются ежедневно, чтобы не пропускать обвал фронта.
    next = _aiBudget(next, current.id, picture: picture);
    next = aiFortify(next, current.id, picture: picture);
    next = _aiDiplomacy(next, current.id, picture: picture, active: active);
    next = _aiAidAllies(next, current.id);
    if (!atWar && state.day % 30 == 0) {
      next = _aiInvestInRegion(next, current.id);
    }
    next = aiMobilizeIfLosing(next, current.id);
    next = _maybeAiIntel(next, current.id);
    next = _maybeAiCounterintel(next, current.id);

    final candidate = _aiWarCandidate(next, current.id, active, picture);
    if (candidate != null) candidates.add(candidate);
  }

  if (candidates.isNotEmpty) {
    final chosen =
        candidates[randomInt(
          state.seed,
          state.day,
          'ai-war-pick',
          0,
          candidates.length - 1,
        )];
    final result = declareWarBetween(
      next,
      chosen.attackerId,
      chosen.defenderId,
    );
    if (result.ok) {
      next = result.state;
      next = recordAiDecision(
        next,
        countryId: chosen.attackerId,
        action: 'war',
        targetId: chosen.defenderId,
        summary:
            '${_countryName(next, chosen.attackerId)} объявила войну '
            '${_countryName(next, chosen.defenderId)}.',
        factors: chosen.factors,
      );
      if (result.warId != null) {
        next = reactToNewWar(next, result.warId!);
      }
    }
  }

  // Перед боями подтягиваем резервы всех воюющих стран к линии фронта.
  // Делаем это после объявления новых войн, чтобы переброска на старый
  // фронт не обнулила корпус, на котором строился расчёт новой войны.
  next = _deployWarArmies(next);

  next = _aiBattles(next);
  next = _aiPeace(next);
  next = aiMediateWars(next);
  next = maybeAiPeaceOffer(next);
  next = maybeAiMediation(next);
  next = advanceWarPolitics(next);
  next = advanceTension(next);
  next = _maybeAiEvent(next);
  return next;
}

WorldState _deployWarArmies(WorldState state) {
  var next = state;
  final ids = <String>{};
  for (final war in state.wars) {
    ids.addAll(war.attackerSide);
    ids.addAll(war.defenderSide);
  }
  ids.remove(state.playerCountryId);
  for (final id in ids) {
    next = deployArmyToWarFronts(next, id);
  }
  return next;
}

WorldState _maybeAiEvent(WorldState state) {
  final countries = state.countries.values
      .where(
        (country) =>
            country.id != state.playerCountryId &&
            country.sovereign &&
            isCountryActive(state, country.id),
      )
      .toList(growable: false)
    ..sort((a, b) => a.id.compareTo(b.id));
  if (countries.isEmpty) return state;
  // В маленьких тестовых/сценарных мирах не засоряем ход случайными
  // событиями: там важна проверяемая механика, а не поток новостей.
  if (countries.length < 8) return state;

  // Событие — не глобальная лотерея, а поток по странам: каждый день
  // несколько стран получают свою ситуацию, поэтому мир живёт сам,
  // а не только вокруг игрока.
  final eventsPerDay = countries.length <= 32 ? 1 : 2;
  var next = state;
  final touched = <String>{};
  for (var index = 0; index < eventsPerDay; index += 1) {
    final offset = (state.day * 7 + index * 43) % countries.length;
    final country = countries[offset];
    if (!touched.add(country.id)) continue;
    final trigger = pickEventFor(next, country.id);
    if (trigger == null) continue;
    final choice = _chooseAiEventChoice(next, trigger.event, country);
    next = applyEventChoice(
      next,
      country.id,
      choice,
      trigger.targetCountryId,
    );
    next = recordAiDecision(
      next,
      countryId: country.id,
      action: 'event',
      targetId: trigger.targetCountryId,
      summary: '${trigger.event.title}: ${choice.label}.',
      factors: [
        AiDecisionFactor(
          'Стабильность',
          (choice.effects.stability * 2).round(),
        ),
        AiDecisionFactor(
          'Экономика',
          (choice.effects.gdpShare * 250 + choice.effects.treasuryShare * 120)
              .round(),
        ),
        AiDecisionFactor('Решение профиля', country.aiProfile.index),
      ],
    );
    if (trigger.targetCountryId == state.playerCountryId) {
      next = _withNews(
        next,
        title: 'Мировое событие',
        body:
            '${_countryName(next, country.id)}: ${trigger.event.title}. '
            '${choice.label}.',
        type: 'event',
        importance: NewsImportance.major,
      );
    } else {
      next = _withNews(
        next,
        title: trigger.event.title,
        body:
            '${_countryName(next, country.id)}: ${choice.label}. '
            '${choice.description}',
        type: 'event',
        importance: trigger.event.weight >= 15
            ? NewsImportance.major
            : NewsImportance.normal,
      );
    }
  }
  return next;
}

EventChoice _chooseAiEventChoice(
  WorldState state,
  GameEvent event,
  CountryState country,
) {
  var best = event.choices.first;
  var bestScore = -1e9;
  final interests = nationalInterestsFor(state, country.id);
  for (final choice in event.choices) {
    final effects = choice.effects;
    var score =
        effects.stability * 2 +
        effects.gdpShare * 100 +
        effects.treasuryShare * 80 +
        effects.socialShare * 60 +
        effects.armyShare * 40 +
        effects.influence * 3 +
        effects.relationDelta +
        effects.legitimacy +
        effects.eliteSupport * 0.5 -
        effects.corruption * 0.5;
    score +=
        interests[NationalInterest.security] * effects.armyShare * 120 +
        interests[NationalInterest.prosperity] * effects.gdpShare * 80 +
        interests[NationalInterest.influence] * effects.influence * 2 +
        interests[NationalInterest.ideology] * effects.legitimacy;
    score += switch (country.aiProfile) {
      AiProfile.aggressor =>
        effects.armyShare * 300 - effects.relationDelta * 2,
      AiProfile.defender => effects.stability * 3 + effects.socialShare * 80,
      AiProfile.trader => effects.gdpShare * 250 + effects.treasuryShare * 120,
      AiProfile.isolationist => -effects.influence * 5,
      AiProfile.opportunist => 0,
    };
    // Страна в войне ценит стабильность и армию выше экономики.
    if (country.stability < 40) score += effects.stability * 3;
    if (country.treasury < country.gdp * 0.01) {
      score += effects.treasuryShare * 200;
    }
    if (score > bestScore) {
      bestScore = score;
      best = choice;
    }
  }
  return best;
}

WorldState aiFortify(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) return state;
  final threats = threatsTo(state, countryId, picture: picture);
  final atWar = state.wars.any((war) => war.involves(countryId));
  if (threats.isEmpty && !atWar) return state;

  final threatIds = threats.map((threat) => threat.fromId).toSet();
  RegionState? target;
  for (final region in state.regions.values) {
    if (region.controllerId != countryId) continue;
    if (region.fortification >= maxFortification) continue;
    final bordersThreat = region.neighbors.any((neighborId) {
      final neighbor = state.regions[neighborId];
      if (neighbor == null) return false;
      return threatIds.contains(neighbor.controllerId) ||
          (atWar && neighbor.controllerId != countryId);
    });
    if (!bordersThreat) continue;
    if (target == null || region.fortification < target.fortification) {
      target = region;
    }
  }
  if (target == null) return state;
  final cost = fortificationCost(
    state,
    target.id,
    amount: 2,
    countryId: countryId,
  );
  if (country.treasury < cost) return state;

  final outcome = buildFortificationFor(
    state,
    countryId,
    target.id,
    amount: 2,
    withNews: false,
  );
  if (!outcome.ok) return state;
  return recordAiDecision(
    outcome.state,
    countryId: countryId,
    action: 'fortification',
    targetId: target.id,
    summary:
        '${country.name} укрепила ${target.name} перед угрозой '
        '${threatIds.isEmpty ? 'фронта' : 'соседей'}.',
    factors: [
      AiDecisionFactor('Угроза у границы', threats.length),
      AiDecisionFactor('Текущие укрепления', target.fortification.round()),
    ],
  );
}

WorldState _aiInvestInRegion(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) return state;
  if (country.treasury < country.gdp * 0.03) return state;
  final owned =
      state.regions.values
          .where((region) => region.controllerId == countryId)
          .toList(growable: false)
        ..sort((a, b) {
          final byDevelopment = a.development.compareTo(b.development);
          if (byDevelopment != 0) return byDevelopment;
          return a.gdp.compareTo(b.gdp);
        });
  if (owned.isEmpty) return state;
  final target = owned.first;
  final outcome = investInRegionFor(
    state,
    countryId,
    target.id,
    amount: 3,
    withNews: false,
  );
  if (!outcome.ok) return state;
  return recordAiDecision(
    outcome.state,
    countryId: countryId,
    action: 'economy',
    targetId: target.id,
    summary: '${country.name} вложила средства в развитие ${target.name}.',
    factors: [
      AiDecisionFactor('Развитие региона', (target.development - 50).round()),
      AiDecisionFactor(
        'Запас казны',
        (country.treasury / country.gdp * 100).round(),
      ),
    ],
  );
}

WorldState _aiBudget(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
}) {
  final country = state.countries[countryId];
  if (country == null) return state;

  var tax = 0.28;
  var military = 0.02;
  var social = 0.12;
  var intel = 0.005;
  var infra = 0.03;
  var research = 0.01;

  switch (country.aiProfile) {
    case AiProfile.aggressor:
      tax = 0.30;
      military = 0.035;
      social = 0.10;
      intel = 0.010;
      infra = 0.02;
      research = 0.012;
    case AiProfile.defender:
      tax = 0.28;
      military = 0.030;
      social = 0.12;
      intel = 0.006;
      infra = 0.03;
      research = 0.015;
    case AiProfile.trader:
      tax = 0.25;
      military = 0.015;
      social = 0.13;
      intel = 0.004;
      infra = 0.05;
      research = 0.02;
    case AiProfile.opportunist:
      tax = 0.27;
      military = 0.025;
      social = 0.11;
      intel = 0.008;
      infra = 0.03;
      research = 0.01;
    case AiProfile.isolationist:
      tax = 0.30;
      military = 0.020;
      social = 0.14;
      intel = 0.003;
      infra = 0.02;
      research = 0.006;
  }

  if (state.wars.any((war) => war.involves(countryId))) {
    military = math.max(military, 0.045);
    intel = math.max(intel, 0.010);
    social = math.max(0.08, social - 0.01);
    // Проигрывающая сторона переводит экономику на военные рельсы.
    for (final war in state.wars) {
      if (!war.involves(countryId)) continue;
      if (warScoreFor(state, war, countryId) <= -25) {
        military = math.max(military, 0.06);
        tax += 0.02;
        break;
      }
    }
  }
  // Войска соседа у границы — повод усилить оборону и разведку.
  if (threatsTo(state, countryId, picture: picture).isNotEmpty) {
    military += 0.015;
    intel += 0.002;
  }
  if (country.stability < 45) {
    social += 0.03;
    tax -= 0.03;
  }
  if (country.debtRatio > 0.8) {
    tax += 0.03;
    social -= 0.02;
  }
  if (country.treasury < country.gdp * 0.005) {
    tax += 0.02;
    social -= 0.01;
  }

  return _updateCountry(
    state,
    countryId,
    (current) => current.copyWith(
      taxRate: tax.clamp(0.15, 0.45),
      militaryShare: military.clamp(0.01, 0.10),
      socialShare: social.clamp(0.05, 0.25),
      intelShare: intel.clamp(0.002, 0.02),
      infraShare: infra.clamp(0.01, 0.08),
      researchShare: research.clamp(0.002, 0.03),
    ),
  );
}

WorldState _aiAidAllies(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) return state;
  if (country.treasury < country.gdp * 0.02) return state;
  final alliance = militaryAllianceOf(state, countryId);
  if (alliance == null) return state;
  for (final memberId in alliance.members) {
    if (memberId == countryId) continue;
    final member = state.countries[memberId];
    if (member == null || member.collapsed) continue;
    final atWar = state.wars.any((war) => war.involves(memberId));
    if (!atWar && member.treasury >= member.gdp * 0.02) continue;
    final amount = math.min(country.treasury * 0.03, country.gdp * 0.002);
    if (amount <= 0) continue;
    var next = _updateCountry(
      state,
      countryId,
      (current) => current.copyWith(treasury: current.treasury - amount),
    );
    next = _updateCountry(
      next,
      memberId,
      (current) => current.copyWith(treasury: current.treasury + amount),
    );
    next = _changeRelationBetween(next, countryId, memberId, 2);
    if (memberId == state.playerCountryId) {
      next = _withNews(
        next,
        title: 'Помощь союзника',
        body:
            '${_countryName(next, countryId)} направила вам '
            '${amount.toStringAsFixed(2)} млрд.',
        type: 'diplomacy',
        importance: NewsImportance.major,
      );
    }
    return recordAiDecision(
      next,
      countryId: countryId,
      action: 'aid',
      targetId: memberId,
      summary:
          '${country.name} помогла союзнику '
          '${_countryName(next, memberId)} на ${amount.toStringAsFixed(2)} млрд.',
      factors: [
        AiDecisionFactor(
          'Казна',
          (country.treasury / country.gdp * 100).round(),
        ),
        AiDecisionFactor('Союз', 1),
      ],
    );
  }
  return state;
}

WorldState _aiDiplomacy(
  WorldState state,
  String countryId, {
  BorderPicture? picture,
  Set<String>? active,
}) {
  final country = state.countries[countryId];
  if (country == null) return state;
  if (country.aiProfile == AiProfile.isolationist) return state;
  final interests = nationalInterestsFor(state, countryId, picture: picture);
  final TreatyType treatyType =
      interests[NationalInterest.prosperity] >=
          interests[NationalInterest.security]
      ? TreatyType.tradeAgreement
      : TreatyType.nonAggressionPact;

  // Сосредоточение войск у границы портит отношения с источником угрозы.
  final threats = threatsTo(state, countryId, picture: picture);
  if (threats.isNotEmpty) {
    final threat = threats.first.fromId;
    final delta = country.aiProfile == AiProfile.aggressor ? -2 : -4;
    var next = _changeRelationBetween(state, countryId, threat, delta);
    if (threat == state.playerCountryId) {
      next = _withNews(
        next,
        title: 'Дипломатия',
        body:
            '${_countryName(next, countryId)} обеспокоена вашими войсками '
            'у границы ($delta).',
        type: 'diplomacy',
      );
    }
    return next;
  }

  final partnerIds = <String>{};
  final borderNeighbors = picture?.neighborsOf(countryId);
  for (final other in state.countries.keys) {
    if (other == countryId) continue;
    if (state.countries[other]?.sovereign != true) continue;
    if (active != null
        ? !active.contains(other)
        : !isCountryActive(state, other)) {
      continue;
    }
    if (borderNeighbors != null
        ? borderNeighbors.contains(other)
        : sharesBorder(state, countryId, other)) {
      partnerIds.add(other);
    }
  }
  // Санкции и эмбарго — тоже дипломатия. Страна должна реагировать на
  // того, кто её ограничил, даже если это не сосед.
  for (final sanction in state.sanctions) {
    if (!sanction.isActiveOn(state.day)) continue;
    if (sanction.targetId == countryId) partnerIds.add(sanction.senderId);
    if (sanction.senderId == countryId) partnerIds.add(sanction.targetId);
  }
  for (final embargo in state.embargoes) {
    if (!embargo.isActiveOn(state.day)) continue;
    if (embargo.targetId == countryId) partnerIds.add(embargo.senderId);
    if (embargo.senderId == countryId) partnerIds.add(embargo.targetId);
  }
  // Договоры создают постоянный канал дипломатии.
  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    final other = treaty.other(countryId);
    if (state.countries[other]?.sovereign == true &&
        isCountryActive(state, other)) {
      partnerIds.add(other);
    }
  }
  partnerIds.removeWhere(
    (id) =>
        id == countryId ||
        state.countries[id]?.sovereign != true ||
        (active != null ? !active.contains(id) : !isCountryActive(state, id)),
  );
  final partners = partnerIds.toList(growable: false);
  if (partners.isEmpty) return state;

  final plan = nationalPlanFor(
    state,
    countryId,
    picture: picture,
    interests: interests,
  );
  final delta = switch (country.aiProfile) {
    AiProfile.aggressor => -3,
    AiProfile.opportunist => -2,
    AiProfile.defender => 2,
    AiProfile.trader => 2,
    AiProfile.isolationist => 0,
  };
  if (delta == 0) return state;

  double partnerScore(String other) {
    final relation = relationWithMemory(
      state,
      countryId,
      other,
      relationBetween(state, countryId, other),
    );
    final complement = resourceComplementarity(
      countryId,
      other,
      state: state,
    );
    final border = (borderNeighbors?.contains(other) ??
            sharesBorder(state, countryId, other))
        ? 0.5
        : 0.0;
    final planBonus = plan.targetId == other ? plan.diplomacy * 6 : 0.0;
    final economyBonus = plan.goal == AiGoal.developEconomy
        ? complement * 1.5 + relation / 15
        : 0.0;
    return relation / 20 +
        complement * 1.2 +
        border +
        planBonus +
        economyBonus;
  }

  var target = partners.first;
  var bestScore = partnerScore(target);
  for (final other in partners.skip(1)) {
    final score = partnerScore(other);
    final better = delta > 0 ? score > bestScore : score < bestScore;
    if (better) {
      bestScore = score;
      target = other;
    }
  }
  // Агрессор ухудшает отношения прежде всего с целью своего плана,
  // даже если формально худшие отношения у другого соседа.
  if (delta < 0 &&
      plan.targetId.isNotEmpty &&
      partners.contains(plan.targetId)) {
    target = plan.targetId;
  }

  var next = _changeRelationBetween(state, countryId, target, delta);
  if (target == state.playerCountryId) {
    next = _withNews(
      next,
      title: 'Дипломатия',
      body:
          '${_countryName(next, countryId)} '
          '${delta < 0 ? 'ухудшила' : 'улучшила'} отношения с вами '
          '(${delta > 0 ? '+' : ''}$delta).',
      type: 'diplomacy',
    );
  }

  // Санкции и эмбарго — не вечные: при восстановлении отношений ИИ
  // снимает ограничения, а не держит их до конца партии.
  if (relationBetween(next, countryId, target) >= 0 &&
      hasSanctionsBy(next, countryId, target) &&
      random01(next.seed, next.day, 'ai-lift-sanction|$countryId|$target') <
          0.18) {
    next = liftSanctionsBetween(next, countryId, target);
    next = recordAiDecision(
      next,
      countryId: countryId,
      action: 'diplomacy',
      targetId: target,
      summary:
          '${_countryName(next, countryId)} сняла санкции против '
          '${_countryName(next, target)}.',
      factors: [
        AiDecisionFactor(
          'Отношения',
          relationBetween(next, countryId, target) ~/ 5,
        ),
      ],
    );
  }
  if (relationBetween(next, countryId, target) >= 0 &&
      hasEmbargoBy(next, countryId, target) &&
      random01(next.seed, next.day, 'ai-lift-embargo|$countryId|$target') <
          0.18) {
    next = liftEmbargoBetween(next, countryId, target);
    next = recordAiDecision(
      next,
      countryId: countryId,
      action: 'diplomacy',
      targetId: target,
      summary:
          '${_countryName(next, countryId)} сняла эмбарго против '
          '${_countryName(next, target)}.',
      factors: [
        AiDecisionFactor(
          'Отношения',
          relationBetween(next, countryId, target) ~/ 5,
        ),
      ],
    );
  }

  // Эмбарго — дешёвый способ надавить на соседа при плохих отношениях.
  if (relationBetween(next, countryId, target) <= -25 &&
      !hasEmbargoBy(next, countryId, target) &&
      resourceExports(countryId, state: state).isNotEmpty) {
    final chance = switch (country.aiProfile) {
      AiProfile.aggressor => 0.22,
      AiProfile.opportunist => 0.16,
      AiProfile.defender => 0.05,
      AiProfile.trader => 0.03,
      AiProfile.isolationist => 0.0,
    };
    if (random01(next.seed, next.day, 'ai-embargo|$countryId|$target') <
        chance) {
      final outcome = imposeEmbargoBetween(next, countryId, target);
      if (outcome.ok) {
        next = recordAiDecision(
          outcome.state,
          countryId: countryId,
          action: 'embargo',
          targetId: target,
          summary:
              '${_countryName(next, countryId)} ввела эмбарго против '
              '${_countryName(next, target)}.',
          factors: [
            AiDecisionFactor(
              'Отношения',
              relationBetween(next, countryId, target) ~/ 10,
            ),
            AiDecisionFactor('Профиль', country.aiProfile.index),
          ],
        );
      }
    }
  }

  // Продлеваем истекающие договоры с другими странами ИИ: иначе через
  // год-два дипломатический слой пустеет.
  if (target != state.playerCountryId) {
    final expiring = state.treaties.where((treaty) {
      if (!treaty.involves(countryId)) return false;
      final other = treaty.other(countryId);
      if (other == state.playerCountryId) return false;
      final expires = treaty.expiresDay;
      if (expires == null) return false;
      return expires - state.day <= 45 &&
          expires >= state.day &&
          relationBetween(state, countryId, other) >=
              treaty.type.relationThreshold;
    }).toList(growable: false);
    if (expiring.isNotEmpty &&
        random01(
              state.seed,
              state.day,
              'ai-renew|$countryId',
            ) <
            0.35) {
      final treaty = expiring.first;
      final other = treaty.other(countryId);
      final outcome = renewTreatyBetween(next, countryId, other, treaty.type);
      if (outcome.ok) next = outcome.state;
    }
  }

  // Страны ИИ иногда сами предлагают торговое соглашение или пакт.
  if (target != state.playerCountryId &&
      !state.wars.any(
        (war) => war.involves(countryId) && war.involves(target),
      )) {
    if (relationBetween(next, countryId, target) >=
            treatyType.relationThreshold &&
        random01(
              state.seed,
              state.day,
              'ai-treaty|$countryId|$target|${treatyType.code}',
            ) <
            0.22) {
      final outcome = proposeTreatyBetween(next, countryId, target, treatyType);
      if (outcome.ok) next = outcome.state;
    }
  }

  // Предложение игроку приходит официальным письмом и требует ответа.
  if (target == state.playerCountryId &&
      next.pendingNote == null &&
      next.pendingPeace == null &&
      next.pendingEvent == null) {
    if (relationBetween(next, countryId, target) >=
            treatyType.relationThreshold &&
        !hasTreaty(next, countryId, target, treatyType) &&
        !hasSanctionsBy(next, countryId, target) &&
        !hasSanctionsBy(next, target, countryId) &&
        random01(
              next.seed,
              next.day,
              'ai-treaty-offer|$countryId|${treatyType.code}',
            ) <
            0.18) {
      final note = PendingNote(
        id: 'treaty|$countryId|${next.day}',
        kind: NoteKind.treatyOffer,
        fromCountryId: countryId,
        day: next.day,
        treatyCode: treatyType.code,
        text:
            'Мы предлагаем заключить ${treatyType.label.toLowerCase()}. '
            'Это укрепит наши отношения и снизит риск конфликта.',
      );
      next = next.copyWith(pendingNote: note);
      next = _withNews(
        next,
        title: 'Предложение договора',
        body:
            '${_countryName(next, countryId)} предлагает '
            '${treatyType.label.toLowerCase()}.',
        type: 'diplomacy',
      );
      final decision = treatyDecisionBetween(
        next,
        countryId,
        target,
        treatyType,
      );
      next = recordAiDecision(
        next,
        countryId: countryId,
        action: 'treaty',
        targetId: target,
        summary:
            '${_countryName(next, countryId)} предлагает '
            '${treatyType.label.toLowerCase()} игроку.',
        factors: [
          for (final factor in decision.factors.take(4))
            AiDecisionFactor(factor.label, factor.weight),
        ],
      );
    }

    // ИИ может предложить игроку новый военный союз.
    if (next.pendingNote == null &&
        !isInMilitaryAlliance(next, countryId) &&
        !isInMilitaryAlliance(next, target) &&
        relationBetween(next, countryId, target) >= 60 &&
        random01(next.seed, next.day, 'ai-alliance-offer|$countryId') < 0.06) {
      final note = PendingNote(
        id: 'alliance|$countryId|${next.day}',
        kind: NoteKind.allianceOffer,
        fromCountryId: countryId,
        day: next.day,
        treatyCode: AllianceType.military.code,
        text:
            'Мы предлагаем заключить военный союз. '
            'Это укрепит нашу безопасность и даст взаимные гарантии.',
      );
      next = next.copyWith(pendingNote: note);
      next = _withNews(
        next,
        title: 'Предложение союза',
        body: '${_countryName(next, countryId)} предлагает военный союз.',
        type: 'diplomacy',
      );
      next = recordAiDecision(
        next,
        countryId: countryId,
        action: 'alliance',
        targetId: target,
        summary: '${_countryName(next, countryId)} предлагает союз игроку.',
        factors: [
          AiDecisionFactor(
            'Отношения',
            relationBetween(next, countryId, target) ~/ 5,
          ),
          const AiDecisionFactor('Тип', 1),
        ],
      );
    }
  }
  return next;
}

double aiIntelChance(
  WorldState state,
  String actorId,
  String targetId,
  IntelOperationType type,
) {
  final actor = state.countries[actorId];
  final target = state.countries[targetId];
  if (actor == null || target == null) return 0;
  var chance = type.baseChance;
  chance += ((actor.intelShare - 0.005) / 0.005) * 0.15;
  chance -= ((target.intelShare - 0.005) / 0.005) * 0.12;
  chance +=
      (actor.tech - aiTechEstimate(state, actorId, targetId, target.tech)) *
      0.03;
  for (final effect in state.intelEffects) {
    if (effect.type == IntelEffectType.counterintelligence &&
        effect.targetId == targetId &&
        effect.isActiveOn(state.day)) {
      chance -= effect.magnitude * 0.5;
    }
  }
  return chance.clamp(0.10, 0.90);
}

/// Сколько дней осталось до следующей операции ИИ того же типа.
int aiIntelCooldownRemaining(
  WorldState state,
  String actorId,
  String targetId,
  IntelOperationType type,
) {
  for (final mission in state.intelMissions.reversed) {
    if (mission.actorId == actorId &&
        mission.targetId == targetId &&
        mission.type == type) {
      return math.max(0, type.cooldownDays - (state.day - mission.day));
    }
  }
  return 0;
}

/// Стоимость операции ИИ: та же логика, что у игрока, но от ВВП актора.
double aiIntelCost(
  WorldState state,
  String actorId,
  String targetId,
  IntelOperationType type,
) {
  final actor = state.countries[actorId];
  final target = state.countries[targetId];
  if (actor == null || target == null) return 0;
  final base = math.max(actor.gdp, target.gdp * 0.25);
  return math.max(0.000001, base * type.moneyShare);
}

/// Разовая разведывательная операция страны ИИ.
WorldState runAiIntelOperation(
  WorldState state,
  String actorId,
  String targetId,
  IntelOperationType type,
) {
  final actor = state.countries[actorId];
  final target = state.countries[targetId];
  if (actor == null || target == null || actorId == targetId) return state;
  if (aiIntelCooldownRemaining(state, actorId, targetId, type) > 0) {
    return state;
  }
  final cost = aiIntelCost(state, actorId, targetId, type);
  if (actor.treasury < cost) return state;

  final chance = aiIntelChance(state, actorId, targetId, type);
  final success =
      random01(
        state.seed,
        state.day,
        'ai-intel|$actorId|$targetId|${type.code}',
      ) <
      chance;

  final mission = IntelMission(
    actorId: actorId,
    targetId: targetId,
    type: type,
    day: state.day,
    success: success,
    exposed: !success,
  );
  var next = state.copyWith(
    countries: {
      ...state.countries,
      actorId: actor.copyWith(treasury: math.max(0, actor.treasury - cost)),
    },
    intelMissions: [...state.intelMissions, mission].take(60).toList(),
  );

  if (!success) {
    next = _changeRelationBetween(next, actorId, targetId, -12);
    if (targetId == state.playerCountryId) {
      next = _withNews(
        next,
        title: 'Провал разведки',
        body:
            '${_countryName(next, actorId)} пыталась провести операцию '
            'против вас. Исполнитель раскрыт.',
        type: 'intel',
        importance: NewsImportance.major,
      );
    }
    return next;
  }

  switch (type) {
    case IntelOperationType.reconnaissance:
      next = next.copyWith(
        intelReveals: [
          IntelReveal(
            actorId: actorId,
            targetId: targetId,
            startDay: state.day,
            expiresDay: state.day + 30,
          ),
          ...next.intelReveals,
        ].take(40).toList(),
      );
    case IntelOperationType.techTheft:
      next = _updateCountry(
        next,
        actorId,
        (country) =>
            country.copyWith(tech: (country.tech + 0.15).clamp(1.0, 10.0)),
      );
    case IntelOperationType.sabotage:
      next = _updateCountry(
        next,
        targetId,
        (country) => country.copyWith(
          treasury: math.max(0, country.treasury - country.gdp * 0.002),
        ),
      );
      next = next.copyWith(
        intelEffects: [
          IntelEffect(
            type: IntelEffectType.sabotage,
            actorId: actorId,
            targetId: targetId,
            startDay: state.day,
            expiresDay: state.day + type.effectDays,
            magnitude: 0.01,
          ),
          ...next.intelEffects,
        ].take(40).toList(),
      );
    case IntelOperationType.destabilization:
      next = _updateCountry(
        next,
        targetId,
        (country) => country.copyWith(
          stability: (country.stability - 4).clamp(0.0, 100.0),
        ),
      );
      next = next.copyWith(
        regions: {
          ...next.regions,
          for (final entry in next.regions.entries)
            entry.key: entry.value.ownerId == targetId
                ? entry.value.copyWith(
                    unrest: (entry.value.unrest + 10).clamp(0.0, 100.0),
                  )
                : entry.value,
        },
        intelEffects: [
          IntelEffect(
            type: IntelEffectType.destabilization,
            actorId: actorId,
            targetId: targetId,
            startDay: state.day,
            expiresDay: state.day + type.effectDays,
            magnitude: 0.05,
          ),
          ...next.intelEffects,
        ].take(40).toList(),
      );
  }

  if (targetId == state.playerCountryId) {
    next = _withNews(
      next,
      title: 'Разведка против вас',
      body:
          '${_countryName(next, actorId)} провела операцию '
          '«${type.label}» против вашей страны.',
      type: 'intel',
      importance: NewsImportance.major,
    );
  }
  final actorNow = next.countries[actorId];
  return recordAiDecision(
    next,
    countryId: actorId,
    action: 'intel',
    targetId: targetId,
    summary:
        '${success ? 'Успешная' : 'Проваленная'} операция '
        '«${type.label}» против ${_countryName(next, targetId)}.',
    factors: [
      AiDecisionFactor(
        'Бюджет разведки',
        ((actorNow?.intelShare ?? 0) * 1000).round(),
      ),
      AiDecisionFactor('Успех', success ? 1 : -1),
    ],
  );
}

/// Контрразведывательная операция страны ИИ.
///
/// ИИ тратит казну, получает защитный эффект на 30 дней и, если недавно
/// была раскрыта операция против него, ухудшает отношения с исполнителем.
WorldState runAiCounterintelligence(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) {
    return state;
  }
  final cost = counterIntelCostFor(state, countryId);
  if (country.treasury < cost) return state;

  final exposed = recentExposedMissionAgainst(state, countryId);
  final baseChance = counterIntelChanceFor(state, countryId) / 100;
  final chance = (baseChance + (exposed != null ? 0.2 : 0))
      .clamp(0.10, 0.90)
      .toDouble();
  final success =
      random01(state.seed, state.day, 'ai-counterintel|$countryId') < chance;

  var next = _updateCountry(
    state,
    countryId,
    (current) => current.copyWith(treasury: current.treasury - cost),
  );
  if (!success) return next;

  final magnitude = (0.45 + ((country.intelShare - 0.005) / 0.005) * 0.1)
      .clamp(0.3, 0.7)
      .toDouble();
  next = applyCounterIntelEffect(next, countryId, magnitude: magnitude);

  if (exposed != null) {
    next = _changeRelationBetween(next, countryId, exposed.actorId, -10);
    if (exposed.actorId == state.playerCountryId) {
      next = _withNews(
        next,
        title: 'Контрразведка',
        body:
            '${_countryName(next, countryId)} раскрыла вашу операцию '
            '«${exposed.type.label}». Отношения −10.',
        type: 'intel',
        importance: NewsImportance.major,
      );
    }
  }
  return next;
}

WorldState _maybeAiCounterintel(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null ||
      country.collapsed ||
      !country.sovereign ||
      state.day < 20 ||
      country.intelShare < 0.004) {
    return state;
  }
  if (hasActiveCounterintel(state, countryId)) return state;

  final exposed = recentExposedMissionAgainst(state, countryId);
  final underAttack = state.intelEffects.any(
    (effect) =>
        effect.targetId == countryId &&
        effect.isActiveOn(state.day) &&
        (effect.type == IntelEffectType.sabotage ||
            effect.type == IntelEffectType.destabilization),
  );
  final baseChance = switch (country.aiProfile) {
    AiProfile.aggressor => 0.02,
    AiProfile.opportunist => 0.035,
    AiProfile.defender => 0.07,
    AiProfile.trader => 0.05,
    AiProfile.isolationist => 0.015,
  };
  final chance = exposed != null
      ? 0.30
      : underAttack
      ? 0.15
      : baseChance;
  if (random01(state.seed, state.day, 'ai-counterintel-trigger|$countryId') >=
      chance) {
    return state;
  }
  return runAiCounterintelligence(state, countryId);
}

WorldState _maybeAiIntel(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null ||
      country.collapsed ||
      !country.sovereign ||
      state.day < 20 ||
      country.intelShare < 0.004) {
    return state;
  }

  final chance = switch (country.aiProfile) {
    AiProfile.aggressor => 0.08,
    AiProfile.opportunist => 0.06,
    AiProfile.defender => 0.025,
    AiProfile.trader => 0.02,
    AiProfile.isolationist => 0.0,
  };
  if (chance <= 0 ||
      random01(state.seed, state.day, 'ai-intel-trigger|$countryId') >=
          chance) {
    return state;
  }

  final targets = state.countries.keys
      .where(
        (id) =>
            id != countryId &&
            state.countries[id]?.sovereign == true &&
            isCountryActive(state, id) &&
            sharesBorder(state, countryId, id),
      )
      .toList(growable: false);
  if (targets.isEmpty) return state;
  targets.sort((a, b) {
    final relationA = relationBetween(state, countryId, a);
    final relationB = relationBetween(state, countryId, b);
    return relationA.compareTo(relationB);
  });
  final target =
      targets[randomInt(
        state.seed,
        state.day,
        'ai-intel-target|$countryId',
        0,
        math.min(2, targets.length - 1),
      )];
  final type = switch (country.aiProfile) {
    AiProfile.aggressor => IntelOperationType.sabotage,
    AiProfile.opportunist => IntelOperationType.destabilization,
    AiProfile.defender => IntelOperationType.reconnaissance,
    AiProfile.trader => IntelOperationType.techTheft,
    AiProfile.isolationist => IntelOperationType.reconnaissance,
  };
  return runAiIntelOperation(state, countryId, target, type);
}

_WarCandidate? _aiWarCandidate(
  WorldState state,
  String countryId,
  Set<String> active,
  BorderPicture picture,
) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) return null;
  if (country.civilWar) return null;
  if (state.day < 30) return null;
  if (state.wars.length >= 15) return null;
  if (state.wars.any((war) => war.involves(countryId))) return null;
  final lastWar = country.memory.lastWarDay;
  if (lastWar >= 0 && state.day - lastWar < 180) return null;
  // Страна в тяжёлом политическом кризисе не начинает новые войны.
  if (politicalCrisisSeverity(state, countryId) >= 45) return null;

  final plan = nationalPlanFor(state, countryId, picture: picture);
  if (plan.goal == AiGoal.developEconomy || plan.goal == AiGoal.secureBorder) {
    return null;
  }
  if (country.aiProfile == AiProfile.defender ||
      country.aiProfile == AiProfile.isolationist) {
    return null;
  }
  if (country.aiProfile == AiProfile.trader &&
      plan.goal != AiGoal.recoverTerritory) {
    return null;
  }
  if (plan.targetId.isEmpty &&
      country.revanchism < 10 &&
      country.aiProfile != AiProfile.aggressor) {
    return null;
  }
  // Война — дорогое решение: нужна казна, устойчивость и армия.
  if (country.treasury < country.gdp * 0.002) return null;
  if (country.stability < 30 || country.legitimacy < 22) return null;

  final relationThreshold = switch (country.aiProfile) {
    AiProfile.aggressor => -12,
    AiProfile.opportunist => -18,
    AiProfile.defender => -45,
    AiProfile.trader => -50,
    AiProfile.isolationist => -100,
  };
  final threshold = switch (plan.goal) {
    AiGoal.recoverTerritory => math.max(relationThreshold, 25),
    AiGoal.secureResources => math.max(relationThreshold, 5),
    AiGoal.containRival => math.max(relationThreshold, 0),
    _ => relationThreshold,
  };
  final interests = nationalInterestsFor(state, countryId, picture: picture);
  final interestScore =
      interests[NationalInterest.influence] * 4 +
      interests[NationalInterest.security] * 3 -
      interests[NationalInterest.prosperity] * 5;

  _WarCandidate? best;
  var bestScore = -1e9;
  for (final target in state.countries.values) {
    if (target.id == countryId) continue;
    if (target.collapsed || !target.sovereign || !active.contains(target.id)) {
      continue;
    }
    final relation = relationWithMemory(
      state,
      countryId,
      target.id,
      relationBetween(state, countryId, target.id),
    );
    if (relation > threshold) continue;
    final targetAlliance = militaryAllianceOf(state, target.id);
    var targetPower = aiArmyEstimate(state, countryId, target.id, target.army);
    if (targetAlliance != null) {
      for (final member in targetAlliance.members) {
        if (member == target.id) continue;
        final ally = state.countries[member];
        if (ally == null) continue;
        targetPower += aiArmyEstimate(state, countryId, member, ally.army);
      }
    }
    final ratio = country.army / math.max(targetPower, 0.1);
    if (ratio < 1.3) continue;
    if (warDeclarationBlockBetween(state, countryId, target.id) != null) {
      continue;
    }

    // Война без общей границы возможна только как морская проекция:
    // нужен выход к морю, флот/резерв и явный перевес.
    final hasBorder = picture.borderRegionsOf(countryId, target.id) > 0;
    if (!hasBorder) {
      if (isLandlockedCountry(state, countryId) ||
          isLandlockedCountry(state, target.id)) {
        continue;
      }
      if (country.army < 40 || ratio < 1.8) continue;
      if (armyReserve(state, countryId) < 10) continue;
      if (!countryHasPort(state, countryId)) continue;
      final reachable = state.regions.values.any(
        (region) =>
            region.controllerId == target.id &&
            canProjectNavalPower(state, countryId, region),
      );
      if (!reachable) continue;
    }

    var frontRatio = 1.0;
    if (hasBorder) {
      // Война без войск на границе — это фикция. ИИ должен иметь реальный
      // корпус у границы, иначе он объявит войну и не сможет наступать.
      final attackerFront = picture.troopsAt(countryId, target.id);
      final defenderFront = picture.troopsAt(target.id, countryId);
      // Не отправляем в наступление символический гарнизон: нужен хотя бы
      // минимальный корпус и перевес над заслоном противника.
      if (attackerFront < 3) continue;
      if (attackerFront < math.max(3.0, defenderFront * 1.15)) continue;
      frontRatio = attackerFront / math.max(defenderFront, 1.0);
    }

    final planBonus = plan.targetId == target.id ? 10.0 : 0.0;
    final resourceBonus = plan.goal == AiGoal.secureResources
        ? resourceComplementarity(countryId, target.id, state: state) * 2
        : 0.0;
    final alliancePenalty = targetAlliance == null ? 0.0 : 3.0;
    final debtPenalty = country.debtRatio > 1.0 ? 3.0 : 0.0;
    final jitter = random01(
      state.seed,
      state.day,
      'war-utility|$countryId|${target.id}',
    );
    final utility =
        (ratio * 5 +
                (hasBorder ? frontRatio * 4 : -12) -
                relation * 0.15 +
                politicalCrisisSeverity(state, target.id) * 0.12 +
                interestScore +
                planBonus +
                resourceBonus -
                alliancePenalty -
                debtPenalty +
                (jitter * 2 - 1)) *
            state.aiDifficulty.aggression *
            plan.aggression;
    if (utility <= 0) continue;
    if (utility > bestScore) {
      bestScore = utility;
      best = _WarCandidate(
        countryId,
        target.id,
        factors: [
          AiDecisionFactor('Перевес армий', ratio.round()),
          if (hasBorder)
            AiDecisionFactor('Перевес у границы', frontRatio.round()),
          if (!hasBorder) const AiDecisionFactor('Морская проекция', 1),
          AiDecisionFactor('Отношения', -relation ~/ 5),
          AiDecisionFactor('Интерес', interests.dominant.index),
          AiDecisionFactor('План', plan.goal.index),
          if (plan.targetId == target.id) const AiDecisionFactor('Цель плана', 1),
          if (politicalCrisisSeverity(state, target.id) > 0)
            AiDecisionFactor(
              'Кризис в стране-цели',
              (politicalCrisisSeverity(state, target.id) * 0.2).round(),
            ),
        ],
      );
    }
  }
  return best;
}

/// Максимум ИИ-боёв за день. Это не жёсткий лимит на войну, а бюджет
/// производительности: войны обслуживаются по очереди, начиная с самой
/// «застоявшейся», поэтому поздние конфликты больше не голодают.
const int maxAiBattlesPerDay = 8;

WorldState _aiBattles(WorldState state) {
  if (state.wars.isEmpty) return state;
  var next = state;
  var battles = 0;

  final ordered = [...state.wars]
    ..sort((a, b) {
      int staleness(War war) =>
          war.lastBattleDay < 0 ? 100000 : state.day - war.lastBattleDay;
      final byStaleness = staleness(b).compareTo(staleness(a));
      if (byStaleness != 0) return byStaleness;
      return a.startDay.compareTo(b.startDay);
    });

  for (final listed in ordered) {
    if (battles >= maxAiBattlesPerDay) break;
    final current = warById(next, listed.id);
    if (current == null) continue;
    if (current.lastBattleDay == state.day) continue;

    String aiLeader;
    if (current.involves(state.playerCountryId)) {
      aiLeader = current.opponentLeaderOf(state.playerCountryId);
    } else {
      // В AI-войне право инициативы переходит от одной стороны к другой.
      // Иначе сильнейшая сторона атакует всегда, а слабая только обороняется.
      final initiative =
          (state.day +
              current.startDay +
              current.id.codeUnits.fold<int>(0, (sum, code) => sum + code)) %
          2;
      aiLeader = initiative == 0 ? current.attackerId : current.defenderId;
    }
    if (aiLeader.isEmpty) continue;

    var attack = _bestAiAttack(next, current, aiLeader);
    if (attack == null && !current.involves(state.playerCountryId)) {
      final otherLeader = aiLeader == current.attackerId
          ? current.defenderId
          : current.attackerId;
      final otherAttack = _bestAiAttack(next, current, otherLeader);
      if (otherAttack != null) {
        aiLeader = otherLeader;
        attack = otherAttack;
      }
    }
    if (attack == null) continue;
    next = _resolveAiBattle(next, current, aiLeader, attack);
    battles += 1;
  }
  return next;
}

_AiAttack? _bestAiAttack(WorldState state, War war, String aiLeader) {
  final friendly = war.sideOf(aiLeader).toSet();
  final enemy = war.sideOf(war.opponentLeaderOf(aiLeader)).toSet();
  _AiAttack? best;
  var bestScore = -1e9;

  for (final source in state.regions.values) {
    if (!friendly.contains(source.controllerId) || source.troops <= 0) {
      continue;
    }
    for (final neighborId in source.neighbors) {
      final target = state.regions[neighborId];
      if (target == null || !enemy.contains(target.controllerId)) continue;
      final estimated = aiArmyEstimate(
        state,
        source.controllerId,
        target.controllerId,
        target.troops,
      );
      final targetGdp = aiGdpEstimate(
        state,
        source.controllerId,
        target.controllerId,
        target.gdp,
      );
      final score = source.troops - estimated * 1.5 + targetGdp * 0.001;
      if (score > bestScore) {
        bestScore = score;
        best = _AiAttack(source, target);
      }
    }
  }
  if (best != null && bestScore > 0) return best;

  // Если общей границы нет, пробуем морскую высадку. Это делает дальние
  // войны, начатые игроком, двусторонними, но только при наличии порта,
  // берега и достаточной дальности проекции.
  if (isLandlockedCountry(state, aiLeader) ||
      !countryHasPort(state, aiLeader)) {
    return null;
  }
  for (final source in state.regions.values) {
    if (!friendly.contains(source.controllerId) || source.troops <= 0) {
      continue;
    }
    for (final target in state.regions.values) {
      if (!enemy.contains(target.controllerId)) continue;
      if (!canProjectNavalPower(state, aiLeader, target)) continue;
      final estimated = aiArmyEstimate(
        state,
        source.controllerId,
        target.controllerId,
        target.troops,
      );
      final targetGdp = aiGdpEstimate(
        state,
        source.controllerId,
        target.controllerId,
        target.gdp,
      );
      final distance = countryPorts(state, aiLeader).fold<double>(
        999,
        (best, region) {
          final value = regionDistance(region, target);
          return value < best ? value : best;
        },
      );
      final score =
          source.troops -
          estimated * 1.5 +
          targetGdp * 0.001 -
          25 -
          distance * 30;
      if (score > bestScore) {
        bestScore = score;
        best = _AiAttack(source, target, naval: true);
      }
    }
  }
  return best != null && bestScore > 0 ? best : null;
}

WorldState _resolveAiBattle(
  WorldState state,
  War war,
  String aiLeader,
  _AiAttack attack,
) {
  final attacker = state.countries[attack.source.controllerId];
  final defender = state.countries[attack.target.controllerId];
  if (attacker == null || defender == null) return state;

  final attackPower =
      math.max(0.1, attack.source.troops) *
      (0.8 + attacker.stability / 250) *
      (1 + attacker.tech * 0.03) *
      (0.70 + warSupplyFor(state, war, attacker.id) / 100 * 0.30) *
      (0.75 + warMoraleFor(state, war, attacker.id) / 100 * 0.25) *
      armyCompositionBonus(attacker, attack: true) *
      (attack.naval ? 0.75 : 1.0);
  final defenderSide = war.sideOf(attack.target.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defensePower =
      math.max(0.5, attack.target.troops) *
      (0.8 + defender.stability / 250) *
      (1 + defender.tech * 0.03) *
      (1 + attack.target.fortification * 0.15) *
      (1 + attack.target.terrain.defenseBonus) *
      (1 + attack.target.development / 100 * 0.05) *
      (0.70 + warSupplyFor(state, war, defender.id) / 100 * 0.30) *
      (0.75 + warMoraleFor(state, war, defender.id) / 100 * 0.25) *
      1.1 *
      armyCompositionBonus(defender, attack: false) *
      allyBonus;

  final attackRoll =
      0.85 +
      random01(
            state.seed,
            state.day,
            'ai-atk|${war.id}|${attack.target.id}|$aiLeader',
          ) *
          0.30;
  final defenseRoll =
      0.85 +
      random01(
            state.seed,
            state.day,
            'ai-def|${war.id}|${attack.target.id}|$aiLeader',
          ) *
          0.30;
  final success = attackPower * attackRoll > defensePower * defenseRoll * 1.2;

  final attackerLossFactor = success
      ? 0.03 +
            random01(
                  state.seed,
                  state.day,
                  'ai-loss-a|${war.id}|${attack.target.id}',
                ) *
                0.07
      : 0.08 +
            random01(
                  state.seed,
                  state.day,
                  'ai-loss-b|${war.id}|${attack.target.id}',
                ) *
                0.12;
  final defenderLossFactor = success
      ? 0.08 +
            random01(
                  state.seed,
                  state.day,
                  'ai-loss-c|${war.id}|${attack.target.id}',
                ) *
                0.12
      : 0.03 +
            random01(
                  state.seed,
                  state.day,
                  'ai-loss-d|${war.id}|${attack.target.id}',
                ) *
                0.07;

  final committed = attack.source.troops;
  final attackerLoss = committed * attackerLossFactor;
  final attackerSurvivors = math.max(0.0, committed - attackerLoss);
  final defenderCommitted = attack.target.troops;
  final defenderLoss = defenderCommitted * defenderLossFactor;
  final defenderSurvivors = math.max(0.0, defenderCommitted - defenderLoss);

  var next = _updateCountry(
    state,
    attacker.id,
    (country) =>
        country.copyWith(army: math.max(0.0, country.army - attackerLoss)),
  );
  next = _updateCountry(
    next,
    defender.id,
    (country) => country.copyWith(
      army: math.max(
        0.0,
        country.army - (success ? defenderCommitted : defenderLoss),
      ),
    ),
  );

  final aiSideIsAttacker = war.isAttackerSide(aiLeader);
  final battleDay = war.involves(state.playerCountryId)
      ? war.lastBattleDay
      : state.day;
  final updatedWar = success
      ? (aiSideIsAttacker
            ? war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: battleDay,
              )
            : war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: battleDay,
              ))
      : (aiSideIsAttacker
            ? war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: battleDay,
              )
            : war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: battleDay,
              ));
  next = _replaceWar(next, updatedWar);
  next = recordWarBattle(
    next,
    warById(next, war.id)!,
    attackerId: attacker.id,
    defenderId: defender.id,
    regionId: attack.target.id,
    regionName: attack.target.name,
    success: success,
    attackerLoss: attackerLoss,
    defenderLoss: success ? defenderCommitted : defenderLoss,
  );

  next = _updateRegion(
    next,
    attack.source.id,
    (current) => current.copyWith(troops: success ? 0 : attackerSurvivors),
  );
  if (success) {
    next = _updateRegion(
      next,
      attack.target.id,
      (current) => current.copyWith(
        occupierId: attacker.id,
        troops: attackerSurvivors,
        unrest: math.min(100.0, current.unrest + 10),
      ),
    );
  } else {
    next = _updateRegion(
      next,
      attack.target.id,
      (current) => current.copyWith(troops: defenderSurvivors),
    );
  }

  if (war.involves(state.playerCountryId)) {
    next = _withNews(
      next,
      title: success ? 'Противник выиграл бой' : 'Противник отбил атаку',
      body:
          '${_countryName(next, attacker.id)} '
          '${success ? 'заняла' : 'не смогла занять'} регион '
          '${attack.target.name} (${_countryName(next, defender.id)}).',
      importance: NewsImportance.major,
    );
  }
  return next;
}

WorldState _aiPeace(WorldState state) {
  var next = state;
  for (final war in state.wars) {
    if (war.involves(state.playerCountryId)) continue;
    final current = warById(next, war.id);
    if (current == null) continue;
    final days = state.day - current.startDay;
    final attackerScore = warScoreFor(next, current, current.attackerId);
    final defenderScore = warScoreFor(next, current, current.defenderId);
    final attackerExhaustion = warExhaustion(next, current, current.attackerId);
    final defenderExhaustion = warExhaustion(next, current, current.defenderId);
    final fullyOccupied =
        current.fullOccupationSince != null &&
        state.day - current.fullOccupationSince! >= 30;
    // Даже убедительная победа не подписывается в первый же день: армии
    // нужно время закрепиться, а новость — время стать историей.
    if (days < 21 && !fullyOccupied) continue;

    // Война без боёв — это не война, а ошибка планирования. Закрываем её
    // белым миром, чтобы она не висела в списке годами и не выглядела
    // «мёртвым конфликтом» на карте.
    final noBattleStalemate = current.battles.isEmpty && days >= 14;
    final staleBattleStalemate =
        current.lastBattleDay >= 0 &&
        state.day - current.lastBattleDay >= 14 &&
        days >= 14;
    final exhaustedStalemate =
        days >= 90 && attackerExhaustion >= 0.5 && defenderExhaustion >= 0.5;
    final hardStalemate = days >= 365;
    final noProgressStalemate =
        days >= 60 && attackerScore.abs() < 10 && defenderScore.abs() < 10;

    final attackerWins = attackerScore >= 30 || fullyOccupied;
    final defenderWins = defenderScore >= 30;
    if (!attackerWins &&
        !defenderWins &&
        !noBattleStalemate &&
        !staleBattleStalemate &&
        !exhaustedStalemate &&
        !noProgressStalemate &&
        !hardStalemate) {
      continue;
    }

    if (attackerWins && !defenderWins) {
      next = _applyAiPeaceTerms(
        next,
        current,
        winnerId: current.attackerId,
        score: attackerScore,
        days: days,
      );
      continue;
    }

    // Победа обороняющейся стороны или истощение: белый мир и возврат
    // оккупированных территорий. Захватывать чужое она не пытается.
    next = _whitePeaceAi(
      next,
      current,
      reason: defenderWins
          ? 'Оборона выстояла, стороны вернулись к довоенным границам.'
          : 'Война истощила обе стороны, заключён белый мир.',
      score: defenderWins ? defenderScore : 0,
      days: days,
    );
  }
  return next;
}

WorldState _whitePeaceAi(
  WorldState state,
  War war, {
  String reason = '',
  int score = 0,
  int days = 0,
}) {
  var next = _clearCrossOccupations(state, war);
  next = _removeWar(next, war);
  next = recordAiDecision(
    next,
    countryId: war.attackerId,
    action: 'peace',
    targetId: war.defenderId,
    summary:
        '${_countryName(next, war.attackerId)} и '
        '${_countryName(next, war.defenderId)} заключили мир.',
    factors: [
      if (days > 0) AiDecisionFactor('Длительность войны, дней', days ~/ 30),
      if (score != 0) AiDecisionFactor('Военный счёт', score ~/ 10),
      if (reason.isNotEmpty) AiDecisionFactor(reason, 0),
    ],
  );
  return _withNews(
    next,
    title: 'Мир',
    body:
        '${_countryName(next, war.attackerId)} и '
        '${_countryName(next, war.defenderId)} заключили мир.'
        '${reason.isEmpty ? '' : ' $reason'}',
  );
}

WorldState _applyAiPeaceTerms(
  WorldState state,
  War war, {
  required String winnerId,
  required int score,
  required int days,
}) {
  final loserId = war.opponentLeaderOf(winnerId);
  final winnerSide = war.sideOf(winnerId).toSet();
  final loserSide = war.sideOf(loserId).toSet();
  final goal = war.goal;
  final goalType = goal?.type ?? WarGoalType.territory;
  var next = state;
  var terms = '';

  switch (goalType) {
    case WarGoalType.territory:
      var transferred = 0;
      for (final region in state.regions.values) {
        if (!loserSide.contains(region.ownerId)) continue;
        if (!winnerSide.contains(region.controllerId)) continue;
        next = _transferRegion(next, region, region.controllerId);
        transferred += 1;
      }
      if (transferred == 0) {
        return _whitePeaceAi(
          next,
          war,
          reason: 'Цель войны не была достигнута.',
          score: score,
          days: days,
        );
      }
      terms =
          'Победитель закрепил за собой и союзниками '
          '$transferred регион(ов).';
      break;
    case WarGoalType.reparations:
      final loser = next.countries[loserId];
      final winner = next.countries[winnerId];
      if (loser != null && winner != null) {
        final amount = loser.gdp * 0.03;
        final paid = math.min(amount, loser.treasury);
        final debt = amount - paid;
        next = _updateCountry(
          next,
          loserId,
          (country) => country.copyWith(
            treasury: math.max(0, country.treasury - paid),
            debt: country.debt + debt,
            stability: (country.stability - 3).clamp(0.0, 100.0),
          ),
        );
        next = _updateCountry(
          next,
          winnerId,
          (country) => country.copyWith(
            treasury: country.treasury + paid,
            stability: (country.stability + 2).clamp(0.0, 100.0),
          ),
        );
        terms =
            '${_countryName(next, loserId)} выплатила '
            '${amount.toStringAsFixed(1)} млрд репараций.';
      }
      break;
    case WarGoalType.demilitarization:
      final loser = next.countries[loserId];
      if (loser != null) {
        next = _updateCountry(
          next,
          loserId,
          (country) => country.copyWith(
            militaryShare: (country.militaryShare * 0.5).clamp(0.01, 0.10),
            army: math.max(0, country.army * 0.7),
            stability: (country.stability - 5).clamp(0.0, 100.0),
          ),
        );
        next = normalizeArmyDeployment(next, loserId);
        terms =
            '${_countryName(next, loserId)} согласилась на демилитаризацию.';
      }
      break;
    case WarGoalType.regimeChange:
      final loser = next.countries[loserId];
      if (loser != null) {
        next = _updateCountry(
          next,
          loserId,
          (country) => country.copyWith(
            government: GovernmentType.hybrid,
            lastElectionDay: 0,
            leader: leaderFor(
              loserId,
              GovernmentType.hybrid,
              day: state.day,
              salt: state.day + 1,
              previous: country.leader,
            ),
            stability: (country.stability - 15).clamp(0.0, 100.0),
            legitimacy: (country.legitimacy - 20).clamp(0.0, 100.0),
            eliteSupport: (country.eliteSupport - 20).clamp(0.0, 100.0),
            corruption: (country.corruption + 10).clamp(0.0, 100.0),
          ),
        );
        terms = 'В ${_countryName(next, loserId)} сменился политический режим.';
      }
      break;
  }

  next = rememberWarEnd(next, winnerId, loserId);
  next = _clearCrossOccupations(next, war);
  next = _removeWar(next, war);
  next = recordAiDecision(
    next,
    countryId: winnerId,
    action: 'peace',
    targetId: loserId,
    summary:
        '${_countryName(next, winnerId)} завершила войну с '
        '${_countryName(next, loserId)} на своих условиях.',
    factors: [
      AiDecisionFactor('Военный счёт', score ~/ 10),
      AiDecisionFactor('Длительность войны, дней', days ~/ 30),
      AiDecisionFactor(goal?.text ?? 'Территориальные требования', 0),
    ],
  );
  return _withNews(
    next,
    title: 'Мир',
    body:
        '${_countryName(next, winnerId)} победила '
        '${_countryName(next, loserId)}. $terms',
    importance: NewsImportance.major,
  );
}

WorldState _clearCrossOccupations(WorldState state, War war) {
  final attackerSide = war.attackerSide.toSet();
  final defenderSide = war.defenderSide.toSet();
  final regions = <String, RegionState>{};
  for (final entry in state.regions.entries) {
    final region = entry.value;
    final cross =
        (attackerSide.contains(region.ownerId) &&
            defenderSide.contains(region.controllerId)) ||
        (defenderSide.contains(region.ownerId) &&
            attackerSide.contains(region.controllerId));
    regions[entry.key] = cross
        ? region.copyWith(occupierId: '', troops: 0)
        : region;
  }
  return state.copyWith(regions: regions);
}

WorldState _transferRegion(
  WorldState state,
  RegionState region,
  String newOwnerId,
) {
  final oldOwner = state.countries[region.ownerId];
  final newOwner = state.countries[newOwnerId];
  if (newOwner == null) return state;

  final countries = {...state.countries};
  if (oldOwner != null) {
    countries[oldOwner.id] = oldOwner.copyWith(
      gdp: math.max(0.1, oldOwner.gdp - region.gdp),
      population: math.max(0.01, oldOwner.population - region.population),
      manpower: math.max(0.0, oldOwner.manpower - region.population * 0.005),
      revanchism: (oldOwner.revanchism + 8).clamp(0.0, 100.0),
    );
  }
  countries[newOwnerId] = newOwner.copyWith(
    gdp: newOwner.gdp + region.gdp,
    population: newOwner.population + region.population,
    manpower: newOwner.manpower + region.population * 0.005,
  );

  return state.copyWith(
    countries: countries,
    regions: {
      ...state.regions,
      region.id: region.copyWith(
        ownerId: newOwnerId,
        occupierId: '',
        troops: region.controllerId == newOwnerId ? region.troops : 0,
        unrest: math.min(100.0, region.unrest + 10),
      ),
    },
  );
}
