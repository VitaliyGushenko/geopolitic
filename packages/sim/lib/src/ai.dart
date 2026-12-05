import 'dart:math' as math;

import 'alliances.dart';
import 'events.dart';
import 'mobilization.dart';
import 'models.dart';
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

class _WarCandidate {
  const _WarCandidate(this.attackerId, this.defenderId);

  final String attackerId;
  final String defenderId;
}

class _AiAttack {
  const _AiAttack(this.source, this.target);

  final RegionState source;
  final RegionState target;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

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
  final offset = state.day % 3;
  final candidates = <_WarCandidate>[];

  for (var index = offset; index < countries.length; index += 3) {
    final base = countries[index];
    if (base.id == state.playerCountryId) continue;
    final current = next.countries[base.id];
    if (current == null) continue;

    if ((state.day + index) % 7 == 0) {
      next = _aiBudget(next, current.id);
    }
    if ((state.day + index) % 7 == 3) {
      next = _aiDiplomacy(next, current.id);
    }
    next = aiMobilizeIfLosing(next, current.id);

    final candidate = _aiWarCandidate(next, current.id);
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
      if (result.warId != null) {
        next = reactToNewWar(next, result.warId!);
      }
    }
  }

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

WorldState _maybeAiEvent(WorldState state) {
  if (random01(state.seed, state.day, 'ai-event-trigger') >= 0.06) {
    return state;
  }
  final countries = state.countries.values
      .where((country) => country.id != state.playerCountryId)
      .toList(growable: false);
  if (countries.isEmpty) return state;

  final country =
      countries[randomInt(
        state.seed,
        state.day,
        'ai-event-country',
        0,
        countries.length - 1,
      )];
  final trigger = pickEventFor(state, country.id);
  if (trigger == null) return state;
  final choice =
      trigger.event.choices[randomInt(
        state.seed,
        state.day,
        'ai-event-choice|${country.id}|${trigger.event.id}',
        0,
        trigger.event.choices.length - 1,
      )];
  var next = applyEventChoice(
    state,
    country.id,
    choice,
    trigger.targetCountryId,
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
  }
  return next;
}

WorldState _aiBudget(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return state;

  var tax = 0.28;
  var military = 0.02;
  var social = 0.12;
  var intel = 0.005;
  var infra = 0.03;

  switch (country.aiProfile) {
    case AiProfile.aggressor:
      tax = 0.30;
      military = 0.035;
      social = 0.10;
      intel = 0.010;
      infra = 0.02;
    case AiProfile.defender:
      tax = 0.28;
      military = 0.030;
      social = 0.12;
      intel = 0.006;
      infra = 0.03;
    case AiProfile.trader:
      tax = 0.25;
      military = 0.015;
      social = 0.13;
      intel = 0.004;
      infra = 0.05;
    case AiProfile.opportunist:
      tax = 0.27;
      military = 0.025;
      social = 0.11;
      intel = 0.008;
      infra = 0.03;
    case AiProfile.isolationist:
      tax = 0.30;
      military = 0.020;
      social = 0.14;
      intel = 0.003;
      infra = 0.02;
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
  if (threatsTo(state, countryId).isNotEmpty) {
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
    ),
  );
}

WorldState _aiDiplomacy(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return state;
  if (country.aiProfile == AiProfile.isolationist) return state;

  // Сосредоточение войск у границы портит отношения с источником угрозы.
  final threats = threatsTo(state, countryId);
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

  final neighbors = state.countries.keys
      .where(
        (other) => other != countryId && sharesBorder(state, countryId, other),
      )
      .toList(growable: false);
  if (neighbors.isEmpty) return state;

  String target = neighbors.first;
  var bestRelation = relationBetween(state, countryId, target);
  for (final other in neighbors.skip(1)) {
    final relation = relationBetween(state, countryId, other);
    if (relation < bestRelation) {
      bestRelation = relation;
      target = other;
    }
  }

  final delta = switch (country.aiProfile) {
    AiProfile.aggressor => -3,
    AiProfile.opportunist => -2,
    AiProfile.defender => 2,
    AiProfile.trader => 2,
    AiProfile.isolationist => 0,
  };
  if (delta == 0) return state;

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
  return next;
}

_WarCandidate? _aiWarCandidate(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return null;
  if (state.day < 30) return null;
  if (state.wars.length >= 15) return null;
  if (state.wars.any((war) => war.involves(countryId))) return null;

  final baseChance = switch (country.aiProfile) {
    AiProfile.aggressor => 0.10,
    AiProfile.opportunist => 0.055,
    AiProfile.defender => 0.008,
    AiProfile.trader => 0.003,
    AiProfile.isolationist => 0.0,
  };
  if (baseChance <= 0) return null;
  final chance = (baseChance * state.aiDifficulty.aggression).clamp(0.0, 1.0);
  if (random01(state.seed, state.day, 'ai-war|$countryId') >= chance) {
    return null;
  }

  final relationThreshold = switch (country.aiProfile) {
    AiProfile.aggressor => -12,
    AiProfile.opportunist => -18,
    AiProfile.defender => -45,
    AiProfile.trader => -50,
    AiProfile.isolationist => -100,
  };

  _WarCandidate? best;
  var bestScore = -1e9;
  for (final target in state.countries.values) {
    if (target.id == countryId) continue;
    final relation = relationBetween(state, countryId, target.id);
    if (relation > relationThreshold) continue;
    final targetAlliance = militaryAllianceOf(state, target.id);
    var targetPower = target.army;
    if (targetAlliance != null) {
      for (final member in targetAlliance.members) {
        if (member != target.id) {
          targetPower += state.countries[member]?.army ?? 0;
        }
      }
    }
    final ratio = country.army / math.max(targetPower, 0.1);
    if (ratio < 1.3) continue;
    if (warDeclarationBlockBetween(state, countryId, target.id) != null) {
      continue;
    }
    final score = ratio * 8 - relation;
    if (score > bestScore) {
      bestScore = score;
      best = _WarCandidate(countryId, target.id);
    }
  }
  return best;
}

WorldState _aiBattles(WorldState state) {
  var next = state;
  var battles = 0;
  for (final war in state.wars) {
    if (battles >= 2) break;
    final current = warById(next, war.id);
    if (current == null) continue;
    if (current.lastBattleDay == state.day) continue;

    final String aiLeader;
    if (current.involves(state.playerCountryId)) {
      aiLeader = current.opponentLeaderOf(state.playerCountryId);
    } else {
      aiLeader = _strongerSideLeader(current, next);
    }
    if (aiLeader.isEmpty) continue;

    final attack = _bestAiAttack(next, current, aiLeader);
    if (attack == null) continue;
    next = _resolveAiBattle(next, current, aiLeader, attack);
    battles += 1;
  }
  return next;
}

String _strongerSideLeader(War war, WorldState state) {
  var attackerArmy = 0.0;
  for (final id in war.attackerSide) {
    attackerArmy += state.countries[id]?.army ?? 0;
  }
  var defenderArmy = 0.0;
  for (final id in war.defenderSide) {
    defenderArmy += state.countries[id]?.army ?? 0;
  }
  return attackerArmy >= defenderArmy ? war.attackerId : war.defenderId;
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
      final score = source.troops - target.troops * 1.5 + target.gdp * 0.001;
      if (score > bestScore) {
        bestScore = score;
        best = _AiAttack(source, target);
      }
    }
  }
  return best;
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
      (1 + attacker.tech * 0.03);
  final defenderSide = war.sideOf(attack.target.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defensePower =
      math.max(0.5, attack.target.troops) *
      (0.8 + defender.stability / 250) *
      (1 + defender.tech * 0.03) *
      (1 + attack.target.fortification * 0.15) *
      1.1 *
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
    if (state.day - war.startDay < 60) continue;
    final current = warById(next, war.id);
    if (current == null) continue;

    final score = warScoreFor(next, current, current.attackerId);
    if (score >= 50) {
      next = _annexAiWar(next, current, current.attackerId);
    } else if (score <= -50) {
      next = _annexAiWar(next, current, current.defenderId);
    } else {
      next = _whitePeaceAi(next, current);
    }
  }
  return next;
}

WorldState _whitePeaceAi(WorldState state, War war) {
  var next = _clearCrossOccupations(state, war);
  next = _removeWar(next, war);
  return _withNews(
    next,
    title: 'Мир',
    body:
        '${_countryName(next, war.attackerId)} и '
        '${_countryName(next, war.defenderId)} заключили мир.',
  );
}

WorldState _annexAiWar(WorldState state, War war, String winnerId) {
  final winnerSide = war.sideOf(winnerId).toSet();
  final loserSide = war.sideOf(war.opponentLeaderOf(winnerId)).toSet();
  var next = state;
  for (final region in state.regions.values) {
    if (!loserSide.contains(region.ownerId)) continue;
    if (!winnerSide.contains(region.controllerId)) continue;
    next = _transferRegion(next, region, winnerId);
  }
  next = _clearCrossOccupations(next, war);
  next = _removeWar(next, war);
  return _withNews(
    next,
    title: 'Мир',
    body:
        '${_countryName(next, winnerId)} победила в войне против '
        '${_countryName(next, war.opponentLeaderOf(winnerId))} '
        'и аннексировала оккупированные регионы.',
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
        unrest: math.min(100.0, region.unrest + 10),
      ),
    },
  );
}
