import 'dart:math' as math;

import 'alliances.dart';
import 'army_orders.dart';
import 'geography.dart';
import 'models.dart';
import 'pows.dart';
import 'rng.dart';
import 'war.dart';

enum StrategicAttackMode {
  naval('naval', 'Морская высадка'),
  expedition('expedition', 'Экспедиция через союзника');

  const StrategicAttackMode(this.code, this.label);

  final String code;
  final String label;
}

StrategicTarget? _targetFor(List<StrategicTarget> targets, String regionId) {
  for (final target in targets) {
    if (target.region.id == regionId) return target;
  }
  return null;
}

class StrategicTarget {
  const StrategicTarget({
    required this.region,
    required this.mode,
    required this.hostCountryId,
  });

  final RegionState region;
  final StrategicAttackMode mode;
  final String hostCountryId;
}

class StrategicAttackEstimate {
  const StrategicAttackEstimate({
    required this.regionId,
    required this.regionName,
    required this.mode,
    required this.maxTroops,
    required this.cost,
    required this.winChance,
    required this.attackerLossEstimate,
    required this.defenderLossEstimate,
    required this.canAttack,
    this.reason,
    this.travelDays = 0,
  });

  final String regionId;
  final String regionName;
  final StrategicAttackMode mode;
  final double maxTroops;
  final double cost;
  final int winChance;
  final double attackerLossEstimate;
  final double defenderLossEstimate;
  final bool canAttack;
  final String? reason;

  /// Для морского конвоя: сколько дней он будет в пути.
  final int travelDays;
}

class StrategicAttackOutcome {
  const StrategicAttackOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.captured = false,
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
  final bool captured;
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

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final existing in state.wars)
        if (existing.id == war.id) war else existing,
    ],
  );
}

List<StrategicTarget> strategicTargets(
  WorldState state,
  String warId, {
  StrategicAttackMode? mode,
}) {
  final playerId = state.playerCountryId;
  final war = warById(state, warId);
  if (war == null || !war.involves(playerId)) return const [];
  final enemySide = war.sideOf(war.opponentLeaderOf(playerId)).toSet();
  final playerAlliance = militaryAllianceOf(state, playerId);
  final alliedHosts = <String>{};
  if (playerAlliance != null) {
    for (final member in playerAlliance.members) {
      if (member != playerId && !enemySide.contains(member)) {
        alliedHosts.add(member);
      }
    }
  }

  final targets = <StrategicTarget>[];
  final seen = <String>{};
  for (final region in state.regions.values) {
    if (!enemySide.contains(region.controllerId)) continue;
    if (seen.contains(region.id)) continue;

    var expeditionHost = '';
    for (final neighborId in region.neighbors) {
      final host = state.regions[neighborId];
      if (host != null && alliedHosts.contains(host.controllerId)) {
        expeditionHost = host.controllerId;
        break;
      }
    }
    if (expeditionHost.isNotEmpty &&
        (mode == null || mode == StrategicAttackMode.expedition)) {
      seen.add(region.id);
      targets.add(
        StrategicTarget(
          region: region,
          mode: StrategicAttackMode.expedition,
          hostCountryId: expeditionHost,
        ),
      );
      continue;
    }

    final canUseSea = canProjectNavalPower(state, playerId, region);
    if (canUseSea && (mode == null || mode == StrategicAttackMode.naval)) {
      seen.add(region.id);
      targets.add(
        StrategicTarget(
          region: region,
          mode: StrategicAttackMode.naval,
          hostCountryId: playerId,
        ),
      );
    }
  }
  targets.sort((a, b) => b.region.gdp.compareTo(a.region.gdp));
  return targets;
}

double _strategicCost(WorldState state, StrategicAttackMode mode) {
  final country = state.player;
  return mode == StrategicAttackMode.naval
      ? math.max(0.01, country.gdp * 0.001)
      : math.max(0.005, country.gdp * 0.0004);
}

StrategicAttackEstimate strategicAttackEstimate(
  WorldState state,
  String warId,
  String regionId,
  double troops, {
  StrategicAttackMode? mode,
}) {
  final target = _targetFor(
    strategicTargets(state, warId, mode: mode),
    regionId,
  );
  if (target == null) {
    return const StrategicAttackEstimate(
      regionId: '',
      regionName: '',
      mode: StrategicAttackMode.naval,
      maxTroops: 0,
      cost: 0,
      winChance: 0,
      attackerLossEstimate: 0,
      defenderLossEstimate: 0,
      canAttack: false,
      reason: 'Цель недоступна',
    );
  }
  final war = warById(state, warId)!;
  final player = state.player;
  final region = target.region;
  var travelDays = 0;
  if (target.mode == StrategicAttackMode.naval) {
    RegionState? nearest;
    var bestDistance = double.infinity;
    for (final port in countryPorts(state, state.playerCountryId)) {
      final distance = regionDistance(port, region);
      if (distance < bestDistance) {
        bestDistance = distance;
        nearest = port;
      }
    }
    if (nearest != null) {
      travelDays = navalTravelDaysFor(
        state,
        state.playerCountryId,
        nearest,
        region,
      );
    }
  }
  final defender =
      state.countries[region.controllerId] ?? state.countries[region.ownerId];
  final reserve = armyReserve(state, state.playerCountryId);
  final cost = _strategicCost(state, target.mode);
  final maxTroops = math.max(0.0, math.min(reserve, player.army));

  final attackPower =
      math.max(0.1, troops) *
      (0.8 + player.stability / 250) *
      (1 + player.tech * 0.03) *
      (target.mode == StrategicAttackMode.naval ? 0.85 : 0.88);
  final defenderSide = war.sideOf(region.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defensePower =
      math.max(0.5, region.troops) *
      (0.8 + (defender?.stability ?? 50) / 250) *
      (1 + (defender?.tech ?? 5) * 0.03) *
      (1 + region.fortification * fortificationBonus) *
      (1 + region.development / 100 * 0.05) *
      1.1 *
      allyBonus;
  final ratio = defensePower <= 0 ? 2.0 : attackPower / (defensePower * 1.2);
  final winChance = ((ratio - 0.85) / 0.30 * 100).clamp(0, 100).round();
  final likelyWin = winChance >= 50;
  final attackerLossEstimate = troops * (likelyWin ? 0.06 : 0.18);
  final defenderLossEstimate = region.troops * (likelyWin ? 0.16 : 0.06);

  String? reason;
  if (troops <= 0) {
    reason = 'Выбери количество войск';
  } else if (maxTroops <= 0) {
    reason = 'Нет резерва для операции';
  } else if (player.treasury < cost) {
    reason = 'В казне недостаточно средств';
  } else if (war.lastBattleDay == state.day) {
    reason = 'Сегодня в этой войне уже был бой';
  }

  return StrategicAttackEstimate(
    regionId: region.id,
    regionName: region.name,
    mode: target.mode,
    maxTroops: maxTroops,
    cost: cost,
    winChance: winChance,
    attackerLossEstimate: attackerLossEstimate,
    defenderLossEstimate: defenderLossEstimate,
    canAttack: reason == null && troops > 0 && troops <= maxTroops + 1e-9,
    reason: reason,
    travelDays: travelDays,
  );
}

StrategicAttackOutcome strategicAttack(
  WorldState state,
  String warId,
  String regionId,
  double troops, {
  StrategicAttackMode? mode,
}) {
  final estimate = strategicAttackEstimate(
    state,
    warId,
    regionId,
    troops,
    mode: mode,
  );
  if (!estimate.canAttack) {
    return StrategicAttackOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: estimate.reason ?? 'Операция невозможна',
    );
  }
  final target = _targetFor(
    strategicTargets(state, warId, mode: mode),
    regionId,
  );
  if (target == null) {
    return StrategicAttackOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Цель недоступна',
    );
  }
  final war = warById(state, warId)!;
  if (target.mode == StrategicAttackMode.naval) {
    final result = orderNavalLanding(
      state,
      countryId: state.playerCountryId,
      warId: warId,
      targetRegionId: regionId,
      troops: troops,
      fromReserve: true,
    );
    return StrategicAttackOutcome(
      state: result.state,
      ok: result.ok,
      accepted: result.ok,
      message: result.message,
    );
  }
  final player = state.player;
  final region = target.region;
  final defender =
      state.countries[region.controllerId] ?? state.countries[region.ownerId];
  if (defender == null) {
    return StrategicAttackOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Защитник не найден',
    );
  }

  final success =
      random01(
            state.seed,
            state.day,
            'strategic-success|$warId|$regionId|${target.mode.code}',
          ) *
          100 <
      estimate.winChance;
  final attackerLossFactor = success
      ? 0.04 +
            random01(
                  state.seed,
                  state.day,
                  'strategic-loss-a|$warId|$regionId',
                ) *
                0.08
      : 0.10 +
            random01(
                  state.seed,
                  state.day,
                  'strategic-loss-b|$warId|$regionId',
                ) *
                0.15;
  final defenderLossFactor = success
      ? 0.10 +
            random01(
                  state.seed,
                  state.day,
                  'strategic-loss-c|$warId|$regionId',
                ) *
                0.15
      : 0.03 +
            random01(
                  state.seed,
                  state.day,
                  'strategic-loss-d|$warId|$regionId',
                ) *
                0.07;

  final committed = math.min(troops, estimate.maxTroops);
  final attackerLoss = committed * attackerLossFactor;
  final attackerSurvivors = math.max(0.0, committed - attackerLoss);
  final defenderCommitted = region.troops;
  final defenderLoss = defenderCommitted * defenderLossFactor;
  final defenderSurvivors = math.max(0.0, defenderCommitted - defenderLoss);

  var next = state.copyWith(
    countries: {
      ...state.countries,
      player.id: player.copyWith(
        army: math.max(0.0, player.army - attackerLoss),
        treasury: math.max(0.0, player.treasury - estimate.cost),
      ),
      defender.id: defender.copyWith(
        army: math.max(
          0.0,
          defender.army - (success ? defenderCommitted : defenderLoss),
        ),
      ),
    },
  );

  next = _updateRegion(
    next,
    regionId,
    (current) => success
        ? current.copyWith(
            occupierId: player.id,
            troops: attackerSurvivors,
            unrest: math.min(100.0, current.unrest + 12),
            control: 35,
          )
        : current.copyWith(troops: defenderSurvivors),
  );

  final playerIsAttacker = war.isAttackerSide(player.id);
  final updatedWar = success
      ? (playerIsAttacker
            ? war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              ))
      : (playerIsAttacker
            ? war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              ));
  next = _replaceWar(next, updatedWar);
  final capture = capturePowsAfterBattle(
    next,
    war: warById(next, warId)!,
    region: region,
    attacker: player,
    defender: defender,
    attackerWon: success,
    loserLosses: success ? defenderCommitted : attackerLoss,
    day: state.day,
  );
  next = capture.state;
  next = recordWarBattle(
    next,
    warById(next, warId)!,
    attackerId: player.id,
    defenderId: defender.id,
    regionId: region.id,
    regionName: region.name,
    success: success,
    attackerLoss: attackerLoss,
    defenderLoss: success ? defenderCommitted : defenderLoss,
    attackerPrisonersTaken: success ? capture.count : 0,
    defenderPrisonersTaken: success ? 0 : capture.count,
  );

  final modeLabel = target.mode.label;
  next = _withNews(
    next,
    title: success ? '$modeLabel: успех' : '$modeLabel: провал',
    body: success
        ? '${_name(next, player.id)} заняла ${region.name} '
              '(${_name(next, defender.id)}). Потери: '
              '${attackerLoss.toStringAsFixed(1)} / '
              '${(success ? defenderCommitted : defenderLoss).toStringAsFixed(1)} тыс.'
        : '${_name(next, player.id)} не смогла закрепиться в '
              '${region.name}. Потери: '
              '${attackerLoss.toStringAsFixed(1)} / '
              '${defenderLoss.toStringAsFixed(1)} тыс.',
    importance: NewsImportance.breaking,
  );
  return StrategicAttackOutcome(
    state: next,
    ok: true,
    accepted: success,
    captured: success,
    message: success
        ? '$modeLabel: ${region.name} занята. '
              'Потери: ${attackerLoss.toStringAsFixed(1)} тыс.'
        : '$modeLabel отбита. Потери: ${attackerLoss.toStringAsFixed(1)} тыс.',
  );
}

/// Разрешает морские конвои, которые уже дошли до цели.
///
/// Вызывается после `advanceArmyMovements`: конвой не входит в гарнизон
/// автоматически, а сначала проводит высадку.
WorldState resolveNavalLandings(WorldState state) {
  if (!state.movements.any(
    (movement) => movement.attackOnArrival && movement.isComplete,
  )) {
    return state;
  }
  var next = state;
  // Один бой в день на войну: если бой уже был или высадка в этой войне
  // сегодня уже разрешилась, остальные конвои ждут следующего дня.
  final landedWars = <String>{};
  for (final movement in [...state.movements]) {
    if (!movement.attackOnArrival || !movement.isComplete) continue;
    final current = next.movements
        .where((item) => item.id == movement.id)
        .toList(growable: false);
    if (current.isEmpty) continue;
    final landing = current.first;
    final war = warById(next, landing.warId);
    final target = next.regions[landing.destinationRegionId];
    if (war == null || target == null || !war.involves(landing.countryId)) {
      next = _cancelLanding(next, landing);
      continue;
    }
    if (war.lastBattleDay == next.day || landedWars.contains(war.id)) {
      continue;
    }
    final enemySide = war
        .sideOf(war.opponentLeaderOf(landing.countryId))
        .toSet();
    if (!enemySide.contains(target.controllerId)) {
      next = _cancelLanding(next, landing);
      continue;
    }
    next = _resolveLanding(next, war, landing);
    landedWars.add(war.id);
  }
  return next;
}

WorldState _resolveLanding(WorldState state, War war, ArmyMovement movement) {
  final attacker = state.countries[movement.countryId];
  final target = state.regions[movement.destinationRegionId];
  if (attacker == null || target == null) {
    return _cancelLanding(state, movement);
  }
  final defenderId = target.controllerId;
  final defender =
      state.countries[defenderId] ?? state.countries[target.ownerId];
  if (defender == null) return _cancelLanding(state, movement);

  final winChance = _landingChance(
    state,
    war,
    attacker,
    defender,
    target,
    movement,
  );
  final success =
      random01(
            state.seed,
            state.day,
            'naval-landing|${war.id}|${target.id}|${movement.id}',
          ) *
          100 <
      winChance;
  final attackerLossFactor = success
      ? 0.04 +
            random01(
                  state.seed,
                  state.day,
                  'naval-loss-a|${war.id}|${target.id}|${movement.id}',
                ) *
                0.08
      : 0.08 +
            random01(
                  state.seed,
                  state.day,
                  'naval-loss-b|${war.id}|${target.id}|${movement.id}',
                ) *
                0.12;
  final defenderLossFactor = success
      ? 0.10 +
            random01(
                  state.seed,
                  state.day,
                  'naval-loss-c|${war.id}|${target.id}|${movement.id}',
                ) *
                0.15
      : 0.03 +
            random01(
                  state.seed,
                  state.day,
                  'naval-loss-d|${war.id}|${target.id}|${movement.id}',
                ) *
                0.07;

  final committed = movement.troops;
  final attackerLoss = committed * attackerLossFactor;
  final attackerSurvivors = math.max(0.0, committed - attackerLoss);
  final defenderCommitted = target.troops;
  final defenderLoss = defenderCommitted * defenderLossFactor;
  final defenderSurvivors = math.max(0.0, defenderCommitted - defenderLoss);

  var next = state.copyWith(
    movements: state.movements
        .where((item) => item.id != movement.id)
        .toList(growable: false),
  );
  next = _updateCountry(
    next,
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
  next = _updateRegion(
    next,
    target.id,
    (region) => success
        ? region.copyWith(
            occupierId: attacker.id,
            troops: attackerSurvivors,
            unrest: math.min(100.0, region.unrest + 12),
            control: 35,
          )
        : region.copyWith(troops: defenderSurvivors),
  );

  final attackerSide = war.isAttackerSide(attacker.id);
  final updatedWar = success
      ? (attackerSide
            ? war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              ))
      : (attackerSide
            ? war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              ));
  next = _replaceWar(next, updatedWar);
  final capture = capturePowsAfterBattle(
    next,
    war: warById(next, war.id)!,
    region: target,
    attacker: attacker,
    defender: defender,
    attackerWon: success,
    loserLosses: success ? defenderCommitted : attackerLoss,
    day: state.day,
  );
  next = capture.state;
  next = recordWarBattle(
    next,
    warById(next, war.id)!,
    attackerId: attacker.id,
    defenderId: defender.id,
    regionId: target.id,
    regionName: target.name,
    success: success,
    attackerLoss: attackerLoss,
    defenderLoss: success ? defenderCommitted : defenderLoss,
    attackerPrisonersTaken: success ? capture.count : 0,
    defenderPrisonersTaken: success ? 0 : capture.count,
  );
  next = _withNews(
    next,
    title: success ? 'Морская высадка: успех' : 'Морская высадка: провал',
    body: success
        ? '${_name(next, attacker.id)} заняла ${target.name} '
              '(${_name(next, defender.id)}). Потери: '
              '${attackerLoss.toStringAsFixed(1)} / '
              '${defenderCommitted.toStringAsFixed(1)} тыс.'
        : '${_name(next, attacker.id)} не смогла закрепиться в '
              '${target.name}. Потери: '
              '${attackerLoss.toStringAsFixed(1)} / '
              '${defenderLoss.toStringAsFixed(1)} тыс.',
    importance: NewsImportance.breaking,
  );
  return next;
}

int _landingChance(
  WorldState state,
  War war,
  CountryState attacker,
  CountryState defender,
  RegionState target,
  ArmyMovement movement,
) {
  final attackPower =
      math.max(0.1, movement.troops) *
      (0.8 + attacker.stability / 250) *
      (1 + attacker.tech * 0.03) *
      0.85 *
      armyCompositionBonus(attacker, attack: true);
  final defenderSide = war.sideOf(target.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defensePower =
      math.max(0.5, target.troops) *
      (0.8 + defender.stability / 250) *
      (1 + defender.tech * 0.03) *
      (1 + target.fortification * fortificationBonus) *
      (1 + target.terrain.defenseBonus) *
      (1 + target.development / 100 * 0.05) *
      1.1 *
      allyBonus *
      armyCompositionBonus(defender, attack: false);
  final ratio = attackPower / (defensePower * 1.2);
  return ((ratio - 0.85) / 0.30 * 100).clamp(0, 100).round();
}

WorldState _cancelLanding(WorldState state, ArmyMovement movement) {
  var next = state.copyWith(
    movements: state.movements
        .where((item) => item.id != movement.id)
        .toList(growable: false),
  );
  // Войска не растворяются: конвой возвращается в свой порт тем же морем.
  if (movement.fromReserve) return next;
  var returnTo = movement.originRegionId;
  final source = next.regions[returnTo];
  if (source == null || source.controllerId != movement.countryId) {
    returnTo = stagingRegionFor(next, movement.countryId) ?? '';
  }
  final destination = next.regions[returnTo];
  if (destination == null || destination.controllerId != movement.countryId) {
    return next;
  }
  final currentId = movement.currentRegionId;
  if (currentId == returnTo) {
    next = _updateRegion(
      next,
      returnTo,
      (region) => region.copyWith(troops: region.troops + movement.troops),
    );
    return next;
  }
  final days = math.max(1, movement.totalDays);
  final retreat = ArmyMovement(
    id:
        'ret|${movement.countryId}|${state.day}|${state.movements.length}'
        '|${movement.id}',
    countryId: movement.countryId,
    troops: movement.troops,
    originRegionId: currentId,
    destinationRegionId: returnTo,
    path: [currentId, returnTo],
    speed: 1 / days,
    mode: ArmyMoveMode.naval,
    startDay: state.day,
    arrivalDay: state.day + days,
    retreating: true,
  );
  next = next.copyWith(
    movements: [...next.movements, retreat].take(200).toList(growable: false),
  );
  return next;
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
