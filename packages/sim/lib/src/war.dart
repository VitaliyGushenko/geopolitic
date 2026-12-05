import 'dart:math' as math;

import 'alliances.dart';
import 'diplomacy.dart';
import 'geography.dart';
import 'models.dart';
import 'rng.dart';

class WarOutcome {
  const WarOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.warId,
  });

  final WorldState state;
  final bool ok;
  final bool accepted;
  final String message;
  final String? warId;
}

class BattleEstimate {
  const BattleEstimate({
    required this.regionId,
    required this.regionName,
    required this.attackPower,
    required this.defensePower,
    required this.winChance,
    required this.cost,
    required this.canAttack,
    required this.reason,
    this.sourceRegionId = '',
    this.attackerTroops = 0,
    this.defenderTroops = 0,
    this.attackerLossEstimate = 0,
    this.defenderLossEstimate = 0,
  });

  final String regionId;
  final String regionName;
  final String sourceRegionId;
  final double attackerTroops;
  final double defenderTroops;
  final double attackerLossEstimate;
  final double defenderLossEstimate;
  final double attackPower;
  final double defensePower;
  final int winChance;
  final double cost;
  final bool canAttack;
  final String? reason;
}

class AttackOption {
  const AttackOption({required this.war, required this.region});

  final War war;
  final RegionState region;
}

class RedeployOutcome {
  const RedeployOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.normal,
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: 'war',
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

WorldState _changeRelation(WorldState state, String other, int delta) {
  return _changeRelationBetween(state, state.playerCountryId, other, delta);
}

WorldState _replaceWar(WorldState state, War war) {
  return state.copyWith(
    wars: [
      for (final existing in state.wars)
        if (existing.id == war.id) war else existing,
    ],
  );
}

const int _maxWarBattles = 40;

/// Записывает бой в историю войны и копит потери и захваты по сторонам.
WorldState recordWarBattle(
  WorldState state,
  War war, {
  required String attackerId,
  required String defenderId,
  required String regionId,
  required String regionName,
  required bool success,
  required double attackerLoss,
  required double defenderLoss,
}) {
  final attackerWasWarAttacker = war.isAttackerSide(attackerId);
  final battle = WarBattle(
    day: state.day,
    regionId: regionId,
    regionName: regionName,
    attackerId: attackerId,
    defenderId: defenderId,
    success: success,
    attackerLoss: attackerLoss,
    defenderLoss: defenderLoss,
    attackerWasWarAttacker: attackerWasWarAttacker,
  );
  final updated = war.copyWith(
    attackerLosses:
        war.attackerLosses +
        (attackerWasWarAttacker ? attackerLoss : defenderLoss),
    defenderLosses:
        war.defenderLosses +
        (attackerWasWarAttacker ? defenderLoss : attackerLoss),
    attackerCaptures:
        war.attackerCaptures + (success && attackerWasWarAttacker ? 1 : 0),
    defenderCaptures:
        war.defenderCaptures + (success && !attackerWasWarAttacker ? 1 : 0),
    battles: [
      battle,
      ...war.battles,
    ].take(_maxWarBattles).toList(growable: false),
  );
  return _replaceWar(state, updated);
}

War? warById(WorldState state, String warId) {
  for (final war in state.wars) {
    if (war.id == warId) return war;
  }
  return null;
}

War? warBetween(WorldState state, String a, String b) {
  for (final war in state.wars) {
    if (war.involves(a) && war.involves(b)) return war;
  }
  return null;
}

List<War> warsFor(WorldState state, String countryId) {
  return state.wars
      .where((war) => war.involves(countryId))
      .toList(growable: false);
}

/// Регионы, которые сторона войны сейчас удерживает на чужой территории.
List<RegionState> warOccupiedRegions(
  WorldState state,
  War war, {
  required bool byAttacker,
}) {
  final attackerSide = war.attackerSide.toSet();
  final defenderSide = war.defenderSide.toSet();
  final occupiers = byAttacker ? attackerSide : defenderSide;
  final owners = byAttacker ? defenderSide : attackerSide;
  final result = state.regions.values
      .where(
        (region) =>
            owners.contains(region.ownerId) &&
            occupiers.contains(region.controllerId),
      )
      .toList(growable: false);
  result.sort((a, b) => b.gdp.compareTo(a.gdp));
  return result;
}

bool atWar(WorldState state, String a, String b) =>
    warBetween(state, a, b) != null;

bool sharesBorder(WorldState state, String a, String b) {
  for (final region in state.regions.values) {
    if (region.controllerId != a) continue;
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && neighbor.controllerId == b) {
        return true;
      }
    }
  }
  return false;
}

String? warDeclarationBlockBetween(
  WorldState state,
  String attackerId,
  String defenderId,
) {
  if (attackerId == defenderId) {
    return 'Нельзя объявить войну самому себе';
  }
  if (!state.countries.containsKey(attackerId) ||
      !state.countries.containsKey(defenderId)) {
    return 'Страна не найдена';
  }
  if (warBetween(state, attackerId, defenderId) != null) {
    return 'Война с этой страной уже идёт';
  }
  if (hasTreaty(state, attackerId, defenderId, TreatyType.nonAggressionPact)) {
    return 'Пакт о ненападении запрещает войну';
  }
  if (sameMilitaryAlliance(state, attackerId, defenderId)) {
    return 'Военный союз запрещает нападение';
  }
  if (!sharesBorder(state, attackerId, defenderId)) {
    if (isLandlockedCountry(state, attackerId) ||
        isLandlockedCountry(state, defenderId)) {
      return 'Нет общей границы и выхода к морю';
    }
  }
  return null;
}

String? warDeclarationBlock(WorldState state, String targetId) {
  final block = warDeclarationBlockBetween(
    state,
    state.playerCountryId,
    targetId,
  );
  if (block != null) return block;
  if (state.influence < 1) {
    return 'Нужно 1 очко влияния';
  }
  return null;
}

CasusBelli casusBelliFor(
  WorldState state,
  String attackerId,
  String defenderId,
) {
  final attacker = state.countries[attackerId];
  final defender = state.countries[defenderId];
  final attackerName = attacker?.name ?? attackerId;
  final defenderName = defender?.name ?? defenderId;
  final relation = relationBetween(state, attackerId, defenderId);
  final defenderSanctioned = hasSanctionsBy(state, defenderId, attackerId);
  final attackerSanctioned = hasSanctionsBy(state, attackerId, defenderId);

  final type = defenderSanctioned || attackerSanctioned
      ? CasusBelliType.sanctions
      : relation <= -80
      ? CasusBelliType.historical
      : relation <= -60 && sharesBorder(state, attackerId, defenderId)
      ? CasusBelliType.security
      : relation <= -30 && sharesBorder(state, attackerId, defenderId)
      ? CasusBelliType.border
      : (defender?.gdp ?? 0) > (attacker?.gdp ?? 0) * 1.2
      ? CasusBelliType.resources
      : (attacker?.continent.isNotEmpty ?? false) &&
            attacker?.continent == defender?.continent &&
            relation < 0
      ? CasusBelliType.compatriots
      : CasusBelliType.influence;

  final text = switch (type) {
    CasusBelliType.territorial =>
      'Территориальные претензии $attackerName к $defenderName и спор о границах.',
    CasusBelliType.historical =>
      'Давняя историческая претензия $attackerName к $defenderName и '
          'нерешённые споры прошлого.',
    CasusBelliType.compatriots =>
      'Защита соотечественников и этнических групп на территории '
          '$defenderName.',
    CasusBelliType.sanctions =>
      'Ответ на санкции и экономическое давление со стороны $defenderName.',
    CasusBelliType.resources =>
      'Борьба за ресурсы, торговые пути и экономическое влияние '
          'в регионе $defenderName.',
    CasusBelliType.security =>
      'Угроза безопасности $attackerName и враждебная политика '
          '$defenderName.',
    CasusBelliType.border =>
      'Пограничный инцидент и нарушение договорённостей со стороны '
          '$defenderName.',
    CasusBelliType.influence =>
      'Борьба за влияние в регионе и ослабление позиций $defenderName.',
  };
  return CasusBelli(type, text);
}

WarOutcome declareWarBetween(
  WorldState state,
  String attackerId,
  String defenderId, {
  bool playerInitiated = false,
  CasusBelli? casusBelli,
}) {
  final block = warDeclarationBlockBetween(state, attackerId, defenderId);
  if (block != null) {
    return WarOutcome(state: state, ok: false, accepted: false, message: block);
  }
  final attacker = state.countries[attackerId];
  final defender = state.countries[defenderId];
  if (attacker == null || defender == null) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Страна не найдена',
    );
  }
  if (playerInitiated && state.influence < 1) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Нужно 1 очко влияния',
    );
  }

  var next = playerInitiated
      ? state.copyWith(influence: state.influence - 1)
      : state;
  next = _changeRelationBetween(next, attackerId, defenderId, -40);
  if (state.pendingNote?.fromCountryId == defenderId) {
    next = next.copyWith(clearPendingNote: true);
  }
  next = _updateCountry(
    next,
    attackerId,
    (country) =>
        country.copyWith(stability: (country.stability - 5).clamp(0.0, 100.0)),
  );

  final defenderAlliance = militaryAllianceOf(next, defenderId);
  final reason = casusBelli ?? casusBelliFor(next, attackerId, defenderId);
  var war = War.start(
    attackerId: attackerId,
    defenderId: defenderId,
    startDay: next.day,
    defenderAllianceId: defenderAlliance?.id ?? '',
    casusBelliCode: reason.type.code,
    casusBelliText: reason.text,
  );
  next = next.copyWith(wars: [...next.wars, war]);

  // Военный союз защитника вступает в войну целиком.
  final defenderAllies = <String>[];
  if (defenderAlliance != null) {
    for (final ally in defenderAlliance.members) {
      if (ally == attackerId || ally == defenderId) continue;
      if (!next.countries.containsKey(ally)) continue;
      if (next.wars.any((w) => w.involves(ally) && w.involves(attackerId))) {
        continue;
      }
      defenderAllies.add(ally);
      next = _changeRelationBetween(next, attackerId, ally, -15);
    }
    if (defenderAllies.isNotEmpty) {
      war = war.copyWith(
        defenderAllies: defenderAllies,
        defenderAllianceId: defenderAlliance.id,
      );
      next = _replaceWar(next, war);
      next = _withNews(
        next,
        title: 'Военный союз вступает в войну',
        body:
            '${defenderAlliance.name} вступает в войну на стороне '
            '${_countryName(next, defenderId)}.',
        importance: NewsImportance.breaking,
      );
    }
  }

  next = _withNews(
    next,
    title: 'Война объявлена',
    body:
        '${_countryName(next, attackerId)} объявила войну '
        '${_countryName(next, defenderId)}.\nПричина: ${reason.text}',
    importance: NewsImportance.breaking,
  );

  return WarOutcome(
    state: next,
    ok: true,
    accepted: true,
    message:
        'Война: ${_countryName(next, attackerId)} против '
        '${_countryName(next, defenderId)}. '
        'Причина: ${reason.type.label.toLowerCase()}.',
    warId: war.id,
  );
}

WarOutcome declareWar(WorldState state, String targetId) {
  final block = warDeclarationBlock(state, targetId);
  if (block != null) {
    return WarOutcome(state: state, ok: false, accepted: false, message: block);
  }
  return declareWarBetween(
    state,
    state.playerCountryId,
    targetId,
    playerInitiated: true,
  );
}

int allyCallChance(WorldState state, String warId, String allyId) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) return 0;
  if (war.involves(allyId)) return 0;
  if (!hasTreaty(
    state,
    state.playerCountryId,
    allyId,
    TreatyType.militaryAlliance,
  )) {
    return 0;
  }
  final relation = relationBetween(state, state.playerCountryId, allyId);
  final opponent = war.opponentLeaderOf(state.playerCountryId);
  final ratio =
      state.player.gdp / math.max(state.countries[opponent]?.gdp ?? 1, 0.1);
  final chance = (0.40 + (relation - 20) / 150 + ratio * 0.05).clamp(
    0.10,
    0.90,
  );
  return (chance * 100).round();
}

WarOutcome callAllyToWar(WorldState state, String warId, String allyId) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Война не найдена',
    );
  }
  if (!war.sideOf(state.playerCountryId).contains(state.playerCountryId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Вы не участвуете в этой войне',
    );
  }
  if (war.involves(allyId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Этот союзник уже в войне',
    );
  }
  if (!hasTreaty(
    state,
    state.playerCountryId,
    allyId,
    TreatyType.militaryAlliance,
  )) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Это не ваш военный союзник',
    );
  }

  final chance = allyCallChance(state, warId, allyId) / 100;
  final join =
      random01(state.seed, state.day, 'call-ally|$warId|$allyId') < chance;

  if (!join) {
    var next = state.copyWith(
      treaties: state.treaties
          .where(
            (treaty) =>
                !(treaty.type == TreatyType.militaryAlliance &&
                    treaty.involves(state.playerCountryId) &&
                    treaty.other(state.playerCountryId) == allyId),
          )
          .toList(growable: false),
    );
    next = _changeRelation(next, allyId, -30);
    next = _withNews(
      next,
      title: 'Союзник отказал',
      body:
          '${_countryName(next, allyId)} отказалась вступить в войну. '
          'Военный союз разорван.',
    );
    return WarOutcome(
      state: next,
      ok: true,
      accepted: false,
      message:
          '${_countryName(next, allyId)} отказалась. Союз разорван, '
          'отношения −30.',
      warId: warId,
    );
  }

  final updated = war.isAttackerSide(state.playerCountryId)
      ? war.copyWith(attackerAllies: [...war.attackerAllies, allyId])
      : war.copyWith(defenderAllies: [...war.defenderAllies, allyId]);
  var next = _replaceWar(state, updated);
  next = _changeRelation(next, allyId, 5);
  next = _withNews(
    next,
    title: 'Союзник вступил в войну',
    body: '${_countryName(next, allyId)} вступает в войну на вашей стороне.',
  );
  return WarOutcome(
    state: next,
    ok: true,
    accepted: true,
    message: '${_countryName(next, allyId)} вступает в войну.',
    warId: warId,
  );
}

War? warForAttack(
  WorldState state,
  String sourceRegionId,
  String targetRegionId,
) {
  final source = state.regions[sourceRegionId];
  final target = state.regions[targetRegionId];
  if (source == null || target == null) return null;
  if (source.controllerId != state.playerCountryId) return null;
  if (!source.neighbors.contains(targetRegionId)) return null;

  for (final war in state.wars) {
    if (!war.involves(state.playerCountryId)) continue;
    final friendly = war.sideOf(state.playerCountryId).toSet();
    final enemy = war
        .sideOf(war.opponentLeaderOf(state.playerCountryId))
        .toSet();
    if (friendly.contains(source.controllerId) &&
        enemy.contains(target.controllerId)) {
      return war;
    }
  }
  return null;
}

List<AttackOption> attackOptionsFromRegion(
  WorldState state,
  String sourceRegionId,
) {
  final source = state.regions[sourceRegionId];
  if (source == null || source.controllerId != state.playerCountryId) {
    return const [];
  }
  final seen = <String>{};
  final options = <AttackOption>[];
  for (final war in state.wars) {
    if (!war.involves(state.playerCountryId)) continue;
    final friendly = war.sideOf(state.playerCountryId).toSet();
    final enemy = war
        .sideOf(war.opponentLeaderOf(state.playerCountryId))
        .toSet();
    if (!friendly.contains(source.controllerId)) continue;
    for (final neighborId in source.neighbors) {
      if (seen.contains(neighborId)) continue;
      final neighbor = state.regions[neighborId];
      if (neighbor == null || !enemy.contains(neighbor.controllerId)) {
        continue;
      }
      seen.add(neighborId);
      options.add(AttackOption(war: war, region: neighbor));
    }
  }
  options.sort((a, b) => b.region.gdp.compareTo(a.region.gdp));
  return options;
}

double armyReserve(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  var deployed = 0.0;
  for (final region in state.regions.values) {
    if (region.controllerId == countryId) {
      deployed += region.troops;
    }
  }
  return math.max(0.0, country.army - deployed);
}

WorldState setRegionTroops(WorldState state, String regionId, double troops) {
  final region = state.regions[regionId];
  if (region == null || region.controllerId != state.playerCountryId) {
    return state;
  }
  final country = state.player;
  final remaining = country.armyMovementRemaining;
  if (remaining <= 0) return state;

  final reserve = armyReserve(state, state.playerCountryId);
  final maxTroops = region.troops + math.min(reserve, remaining);
  final minTroops = math.max(0.0, region.troops - remaining);
  final value = troops.clamp(minTroops, maxTroops);
  final delta = (value - region.troops).abs();
  if (delta <= 0) return state;

  var next = _updateRegion(
    state,
    regionId,
    (current) => current.copyWith(troops: value),
  );
  next = _updateCountry(
    next,
    state.playerCountryId,
    (current) =>
        current.copyWith(armyMovementUsed: current.armyMovementUsed + delta),
  );
  return next;
}

RedeployOutcome redeployTroops(
  WorldState state,
  String sourceRegionId,
  String targetRegionId,
  double troops,
) {
  final source = state.regions[sourceRegionId];
  final target = state.regions[targetRegionId];
  if (source == null || target == null) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'Регион не найден',
    );
  }
  if (sourceRegionId == targetRegionId) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'Выбери другой регион',
    );
  }
  if (source.controllerId != state.playerCountryId ||
      target.controllerId != state.playerCountryId) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'Передислокация возможна только между своими регионами',
    );
  }
  final remaining = state.player.armyMovementRemaining;
  if (remaining <= 0) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'Дневной лимит перемещения исчерпан',
    );
  }
  final requested = troops.clamp(0.0, source.troops);
  if (requested > remaining + 1e-9) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'За день можно переместить не более ${_troops(remaining)}',
    );
  }
  final amount = requested;
  if (amount <= 0) {
    return RedeployOutcome(
      state: state,
      ok: false,
      message: 'Нужно выбрать количество войск',
    );
  }

  var next = _updateRegion(
    state,
    sourceRegionId,
    (current) => current.copyWith(troops: current.troops - amount),
  );
  next = _updateRegion(
    next,
    targetRegionId,
    (current) => current.copyWith(troops: current.troops + amount),
  );
  next = _updateCountry(
    next,
    state.playerCountryId,
    (current) =>
        current.copyWith(armyMovementUsed: current.armyMovementUsed + amount),
  );
  return RedeployOutcome(
    state: next,
    ok: true,
    message:
        'Переброшено ${_troops(amount)} из ${source.name} '
        'в ${target.name}.',
  );
}

String _troops(double value) => '${value.toStringAsFixed(1)} тыс.';

String _reserveReturnText(double troops) =>
    troops > 0 ? ' В резерв вернулось ${_troops(troops)}.' : '';

List<RegionState> attackableRegions(WorldState state, War war) {
  if (!war.involves(state.playerCountryId)) return const [];
  final friendly = war.sideOf(state.playerCountryId).toSet();
  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  final result = <RegionState>[];
  for (final region in state.regions.values) {
    if (!enemy.contains(region.controllerId)) continue;
    var adjacent = false;
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && friendly.contains(neighbor.controllerId)) {
        adjacent = true;
        break;
      }
    }
    if (adjacent) result.add(region);
  }
  result.sort((a, b) => b.gdp.compareTo(a.gdp));
  return result;
}

RegionState? _bestSourceRegion(WorldState state, War war, RegionState target) {
  RegionState? best;
  final friendly = war.sideOf(state.playerCountryId).toSet();
  for (final neighborId in target.neighbors) {
    final neighbor = state.regions[neighborId];
    if (neighbor == null) continue;
    if (!friendly.contains(neighbor.controllerId)) continue;
    if (neighbor.troops <= 0) continue;
    if (best == null || neighbor.troops > best.troops) {
      best = neighbor;
    }
  }
  return best;
}

BattleEstimate battleEstimate(
  WorldState state,
  War war,
  String regionId, {
  String? sourceRegionId,
}) {
  final region = state.regions[regionId];
  if (region == null) {
    return BattleEstimate(
      regionId: regionId,
      regionName: 'Неизвестный регион',
      attackPower: 0,
      defensePower: 0,
      winChance: 0,
      cost: 0,
      canAttack: false,
      reason: 'Регион не найден',
    );
  }

  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  if (!enemy.contains(region.controllerId)) {
    return BattleEstimate(
      regionId: region.id,
      regionName: region.name,
      attackPower: 0,
      defensePower: 0,
      winChance: 0,
      cost: 0,
      canAttack: false,
      reason: 'Этот регион не принадлежит противнику',
    );
  }

  final source = sourceRegionId == null
      ? _bestSourceRegion(state, war, region)
      : state.regions[sourceRegionId];
  if (source == null ||
      source.controllerId != state.playerCountryId ||
      !region.neighbors.contains(source.id)) {
    return BattleEstimate(
      regionId: region.id,
      regionName: region.name,
      attackPower: 0,
      defensePower: 0,
      winChance: 0,
      cost: 0,
      canAttack: false,
      reason: 'Нет своей области с войсками рядом',
    );
  }

  final attacker = state.player;
  final defender =
      state.countries[region.controllerId] ?? state.countries[region.ownerId];
  if (defender == null) {
    return BattleEstimate(
      regionId: region.id,
      regionName: region.name,
      attackPower: 0,
      defensePower: 0,
      winChance: 0,
      cost: 0,
      canAttack: false,
      reason: 'Защитник не найден',
    );
  }

  final attackPower =
      math.max(0.1, source.troops) *
      (0.8 + attacker.stability / 250) *
      (1 + attacker.tech * 0.03);
  final defenderSide = war.sideOf(region.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defensePower =
      math.max(0.5, region.troops) *
      (0.8 + defender.stability / 250) *
      (1 + defender.tech * 0.03) *
      (1 + region.fortification * 0.15) *
      1.1 *
      allyBonus;

  final threshold = defensePower * 1.2;
  final ratio = threshold <= 0 ? 2.0 : attackPower / threshold;
  final winChance = ((ratio - 0.85) / 0.30 * 100).clamp(0, 100).round();
  final likelyWin = winChance >= 50;
  final attackerLossEstimate = source.troops * (likelyWin ? 0.055 : 0.14);
  final defenderLossEstimate = region.troops * (likelyWin ? 0.14 : 0.055);

  final cost = math.max(0.01, attacker.gdp * 0.0005);
  String? reason;
  if (source.troops <= 0) {
    reason = 'В выбранной области нет войск';
  } else if (war.lastBattleDay == state.day) {
    reason = 'Бой в этой войне уже был сегодня';
  } else if (attacker.treasury < cost) {
    reason = 'В казне недостаточно средств';
  }

  return BattleEstimate(
    regionId: region.id,
    regionName: region.name,
    sourceRegionId: source.id,
    attackerTroops: source.troops,
    defenderTroops: region.troops,
    attackerLossEstimate: attackerLossEstimate,
    defenderLossEstimate: defenderLossEstimate,
    attackPower: attackPower,
    defensePower: defensePower,
    winChance: winChance,
    cost: cost,
    canAttack: reason == null,
    reason: reason,
  );
}

WarOutcome attackRegion(
  WorldState state,
  String warId,
  String regionId, {
  String? sourceRegionId,
}) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Война не найдена',
    );
  }
  final region = state.regions[regionId];
  if (region == null) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Регион не найден',
    );
  }

  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  if (!enemy.contains(region.controllerId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Этот регион не принадлежит противнику',
    );
  }
  if (sourceRegionId != null && !region.neighbors.contains(sourceRegionId)) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Нет общей границы с выбранной областью',
    );
  }

  final estimate = battleEstimate(
    state,
    war,
    regionId,
    sourceRegionId: sourceRegionId,
  );
  if (!estimate.canAttack) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: estimate.reason ?? 'Атака невозможна',
      warId: warId,
    );
  }

  final source = state.regions[estimate.sourceRegionId]!;
  final attacker = state.player;
  final defender =
      state.countries[region.controllerId] ?? state.countries[region.ownerId]!;
  final attackRoll =
      0.85 +
      random01(state.seed, state.day, 'battle-atk|$warId|$regionId') * 0.30;
  final defenseRoll =
      0.85 +
      random01(state.seed, state.day, 'battle-def|$warId|$regionId') * 0.30;
  final success =
      estimate.attackPower * attackRoll >
      estimate.defensePower * defenseRoll * 1.2;

  final attackerLossFactor = success
      ? 0.03 +
            random01(state.seed, state.day, 'battle-loss-a|$warId|$regionId') *
                0.07
      : 0.08 +
            random01(state.seed, state.day, 'battle-loss-b|$warId|$regionId') *
                0.12;
  final defenderLossFactor = success
      ? 0.08 +
            random01(state.seed, state.day, 'battle-loss-c|$warId|$regionId') *
                0.12
      : 0.03 +
            random01(state.seed, state.day, 'battle-loss-d|$warId|$regionId') *
                0.07;

  final committed = source.troops;
  final attackerLoss = committed * attackerLossFactor;
  final attackerSurvivors = math.max(0.0, committed - attackerLoss);
  final defenderCommitted = region.troops;
  final defenderLoss = defenderCommitted * defenderLossFactor;
  final defenderSurvivors = math.max(0.0, defenderCommitted - defenderLoss);

  var next = _updateCountry(
    state,
    attacker.id,
    (country) => country.copyWith(
      treasury: math.max(0.0, country.treasury - estimate.cost),
      army: math.max(0.0, country.army - attackerLoss),
    ),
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

  final playerSideIsAttacker = war.isAttackerSide(attacker.id);
  final updatedWar = success
      ? (playerSideIsAttacker
            ? war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              ))
      : (playerSideIsAttacker
            ? war.copyWith(
                defenderVictories: war.defenderVictories + 1,
                lastBattleDay: state.day,
              )
            : war.copyWith(
                attackerVictories: war.attackerVictories + 1,
                lastBattleDay: state.day,
              ));
  next = _replaceWar(next, updatedWar);
  next = recordWarBattle(
    next,
    warById(next, warId)!,
    attackerId: attacker.id,
    defenderId: defender.id,
    regionId: region.id,
    regionName: region.name,
    success: success,
    attackerLoss: attackerLoss,
    defenderLoss: success ? defenderCommitted : defenderLoss,
  );

  next = _updateRegion(
    next,
    source.id,
    (current) => current.copyWith(troops: success ? 0 : attackerSurvivors),
  );

  if (success) {
    next = _updateRegion(
      next,
      regionId,
      (current) => current.copyWith(
        occupierId: attacker.id,
        troops: attackerSurvivors,
        unrest: math.min(100.0, current.unrest + 10),
      ),
    );
    next = _withNews(
      next,
      title: 'Бой выигран',
      body:
          '${_countryName(next, attacker.id)} заняла регион '
          '${region.name} (${_countryName(next, defender.id)}). '
          'Потери: ${(attackerLossFactor * 100).toStringAsFixed(0)}% '
          'против ${(defenderLossFactor * 100).toStringAsFixed(0)}%.',
      importance: NewsImportance.major,
    );
    return WarOutcome(
      state: next,
      ok: true,
      accepted: true,
      message:
          'Регион ${region.name} оккупирован. '
          'Вошло войск: ${_troops(attackerSurvivors)}. '
          'Потери: ${(attackerLossFactor * 100).toStringAsFixed(0)}% / '
          '${(defenderLossFactor * 100).toStringAsFixed(0)}%.',
      warId: warId,
    );
  }

  next = _updateRegion(
    next,
    regionId,
    (current) => current.copyWith(troops: defenderSurvivors),
  );
  next = _withNews(
    next,
    title: 'Атака отбита',
    body:
        '${_countryName(next, defender.id)} отстояла регион '
        '${region.name}. Потери: '
        '${(attackerLossFactor * 100).toStringAsFixed(0)}% / '
        '${(defenderLossFactor * 100).toStringAsFixed(0)}%.',
    importance: NewsImportance.major,
  );
  return WarOutcome(
    state: next,
    ok: true,
    accepted: false,
    message:
        'Атака на ${region.name} отбита. '
        'Вернулось войск: ${_troops(attackerSurvivors)}. '
        'Потери: ${(attackerLossFactor * 100).toStringAsFixed(0)}% / '
        '${(defenderLossFactor * 100).toStringAsFixed(0)}%.',
    warId: warId,
  );
}

int warScoreFor(WorldState state, War war, String countryId) {
  if (!war.involves(countryId)) return 0;
  final friendly = war.sideOf(countryId).toSet();
  final enemyLeader = war.opponentLeaderOf(countryId);
  final enemy = war.sideOf(enemyLeader).toSet();

  var enemyGdp = 0.0;
  var enemyPop = 0.0;
  var enemyOccupiedGdp = 0.0;
  var enemyOccupiedPop = 0.0;
  var ownGdp = 0.0;
  var ownOccupiedGdp = 0.0;
  RegionState? enemyCore;
  var coreGdp = -1.0;

  for (final region in state.regions.values) {
    if (enemy.contains(region.ownerId)) {
      enemyGdp += region.gdp;
      enemyPop += region.population;
      if (region.gdp > coreGdp) {
        coreGdp = region.gdp;
        enemyCore = region;
      }
      if (friendly.contains(region.controllerId)) {
        enemyOccupiedGdp += region.gdp;
        enemyOccupiedPop += region.population;
      }
    } else if (friendly.contains(region.ownerId)) {
      ownGdp += region.gdp;
      if (enemy.contains(region.controllerId)) {
        ownOccupiedGdp += region.gdp;
      }
    }
  }

  final gdpShare = enemyGdp > 0 ? enemyOccupiedGdp / enemyGdp : 0.0;
  final popShare = enemyPop > 0 ? enemyOccupiedPop / enemyPop : 0.0;
  final ownLoss = ownGdp > 0 ? ownOccupiedGdp / ownGdp : 0.0;
  final capital = enemyCore != null && friendly.contains(enemyCore.controllerId)
      ? 10
      : 0;
  final victories = war.isAttackerSide(countryId)
      ? war.attackerVictories - war.defenderVictories
      : war.defenderVictories - war.attackerVictories;

  final score =
      gdpShare * 50 + popShare * 25 + capital + victories * 3 - ownLoss * 60;
  return score.round().clamp(-100, 100);
}

int peaceAcceptanceChance(WorldState state, War war, PeaceOffer offer) {
  if (!war.involves(state.playerCountryId)) return 0;
  final score = warScoreFor(state, war, state.playerCountryId);
  final enemyLeader = war.opponentLeaderOf(state.playerCountryId);
  // Осуждение противника повышает шанс, что он уступит, а осуждение
  // собственной стороны — снижает.
  final enemyCondemned = war.isAttackerSide(enemyLeader)
      ? war.condemnedBy.length
      : war.defenderCondemnedBy.length;
  final ownCondemned = war.isAttackerSide(state.playerCountryId)
      ? war.condemnedBy.length
      : war.defenderCondemnedBy.length;
  final pressure = (enemyCondemned * 5 - ownCondemned * 5).clamp(-20, 20);
  switch (offer) {
    case PeaceOffer.whitePeace:
    case PeaceOffer.capitulate:
      return 100;
    case PeaceOffer.reparations:
      if (score <= 0) return 0;
      return (20 + score + pressure).clamp(0, 90);
    case PeaceOffer.annexOccupied:
      if (score < 50) return 0;
      return (20 + (score - 50) * 1.4 + pressure).clamp(0, 85).round();
  }
}

double _troopsReturnedToReserve(WorldState state, War war, String countryId) {
  final enemy = war.sideOf(war.opponentLeaderOf(countryId)).toSet();
  var total = 0.0;
  for (final region in state.regions.values) {
    if (region.controllerId == countryId && enemy.contains(region.ownerId)) {
      total += region.troops;
    }
  }
  return total;
}

WorldState _restoreOccupations(WorldState state, War war) {
  final attackerSide = war.attackerSide.toSet();
  final defenderSide = war.defenderSide.toSet();
  final regions = <String, RegionState>{};
  for (final entry in state.regions.entries) {
    final region = entry.value;
    final crossOccupied =
        (attackerSide.contains(region.ownerId) &&
            defenderSide.contains(region.controllerId)) ||
        (defenderSide.contains(region.ownerId) &&
            attackerSide.contains(region.controllerId));
    regions[entry.key] = crossOccupied
        ? region.copyWith(occupierId: '', troops: 0)
        : region;
  }
  return state.copyWith(regions: regions);
}

WorldState _removeWar(WorldState state, War war) {
  return state.copyWith(
    wars: state.wars.where((item) => item.id != war.id).toList(growable: false),
  );
}

WorldState _endWar(
  WorldState state,
  War war, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.major,
}) {
  var next = _restoreOccupations(state, war);
  next = _removeWar(next, war);
  return _withNews(next, title: title, body: body, importance: importance);
}

/// Завершает войну по соглашению: снимает оккупации и убирает войну из мира.
WorldState endWar(
  WorldState state,
  War war, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.major,
}) {
  return _endWar(state, war, title: title, body: body, importance: importance);
}

/// Передаёт регион другой стране. При [withdrawGarrison] гарнизон уходит.
WorldState transferRegion(
  WorldState state,
  String regionId,
  String newOwnerId, {
  bool withdrawGarrison = false,
}) {
  final region = state.regions[regionId];
  if (region == null || region.ownerId == newOwnerId) return state;
  var next = _transferRegion(state, region, newOwnerId);
  if (withdrawGarrison) {
    next = _updateRegion(
      next,
      regionId,
      (current) => current.copyWith(troops: 0),
    );
  }
  return next;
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

PeaceOutcome _peaceFailure(WorldState state, String message) {
  return PeaceOutcome(
    state: state,
    ok: false,
    accepted: false,
    message: message,
  );
}

PeaceOutcome _peaceSuccess(
  WorldState state,
  String message, {
  bool accepted = true,
}) {
  return PeaceOutcome(
    state: state,
    ok: true,
    accepted: accepted,
    message: message,
  );
}

class PeaceOutcome {
  const PeaceOutcome({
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

PeaceOutcome proposePeace(WorldState state, String warId, PeaceOffer offer) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) {
    return _peaceFailure(state, 'Война не найдена');
  }

  final score = warScoreFor(state, war, state.playerCountryId);
  final enemyLeader = war.opponentLeaderOf(state.playerCountryId);

  if (offer == PeaceOffer.whitePeace) {
    final returned = _troopsReturnedToReserve(
      state,
      war,
      state.playerCountryId,
    );
    final suffix = _reserveReturnText(returned);
    final next = _endWar(
      state,
      war,
      title: 'Белый мир',
      body:
          '${_countryName(state, state.playerCountryId)} и '
          '${_countryName(state, enemyLeader)} заключили белый мир.$suffix',
    );
    return _peaceSuccess(next, 'Заключён белый мир.$suffix');
  }

  if (offer == PeaceOffer.capitulate) {
    if (score > 0) {
      return _peaceFailure(
        state,
        'Вы выигрываете войну — капитуляция недоступна',
      );
    }
    final amount = state.player.gdp * 0.05;
    final available = math.min(amount, state.player.treasury);
    var next = _updateCountry(
      state,
      state.playerCountryId,
      (country) => country.copyWith(
        treasury: math.max(0.0, country.treasury - available),
      ),
    );
    next = _updateCountry(
      next,
      enemyLeader,
      (country) => country.copyWith(treasury: country.treasury + available),
    );
    next = _endWar(
      next,
      war,
      title: 'Капитуляция',
      body:
          '${_countryName(next, state.playerCountryId)} капитулировала. '
          'Репарации: ${available.toStringAsFixed(2)} млрд.'
          '${_reserveReturnText(_troopsReturnedToReserve(state, war, state.playerCountryId))}',
    );
    return _peaceSuccess(
      next,
      'Мир подписан. Выплачены репарации '
      '${available.toStringAsFixed(2)} млрд.'
      '${_reserveReturnText(_troopsReturnedToReserve(state, war, state.playerCountryId))}',
    );
  }

  if (offer == PeaceOffer.reparations) {
    if (score <= 0) {
      return _peaceFailure(state, 'Для репараций нужен перевес в войне');
    }
    final chance = peaceAcceptanceChance(state, war, offer);
    final accepted =
        random01(
          state.seed,
          state.day,
          'peace|${war.id}|${offer.code}|$score',
        ) <
        chance / 100;
    if (!accepted) {
      final next = _withNews(
        state,
        title: 'Мир отклонён',
        body:
            '${_countryName(state, enemyLeader)} отклонила требования '
            'репараций.',
      );
      return _peaceSuccess(
        next,
        '${_countryName(next, enemyLeader)} отклонила репарации '
        '(шанс был $chance%).',
        accepted: false,
      );
    }

    final enemy = state.countries[enemyLeader];
    final amount = (enemy?.gdp ?? 0) * 0.05;
    final available = math.min(amount, enemy?.treasury ?? 0);
    var next = _updateCountry(
      state,
      enemyLeader,
      (country) => country.copyWith(
        treasury: math.max(0.0, country.treasury - available),
      ),
    );
    next = _updateCountry(
      next,
      state.playerCountryId,
      (country) => country.copyWith(treasury: country.treasury + available),
    );
    final returned = _troopsReturnedToReserve(
      state,
      war,
      state.playerCountryId,
    );
    final suffix = _reserveReturnText(returned);
    next = _endWar(
      next,
      war,
      title: 'Мир с репарациями',
      body:
          '${_countryName(next, enemyLeader)} выплатила '
          '${available.toStringAsFixed(2)} млрд репараций.$suffix',
    );
    return _peaceSuccess(
      next,
      'Мир подписан. Получены репарации '
      '${available.toStringAsFixed(2)} млрд.$suffix',
    );
  }

  // Аннексия оккупированного.
  if (!war.isAttackerSide(state.playerCountryId)) {
    return _peaceFailure(state, 'Аннексия доступна только нападающей стороне');
  }
  if (score < 50) {
    return _peaceFailure(state, 'Для аннексии нужен военный счёт не ниже 50');
  }
  final occupiable = state.regions.values
      .where(
        (region) =>
            war.defenderSide.contains(region.ownerId) &&
            region.controllerId == state.playerCountryId,
      )
      .toList(growable: false);
  if (occupiable.isEmpty) {
    return _peaceFailure(state, 'Вы не контролируете ни одного региона цели');
  }

  final chance = peaceAcceptanceChance(state, war, offer);
  final accepted =
      random01(state.seed, state.day, 'peace|${war.id}|${offer.code}|$score') <
      chance / 100;
  if (!accepted) {
    final next = _withNews(
      state,
      title: 'Аннексия отклонена',
      body: '${_countryName(state, enemyLeader)} отклонила передачу регионов.',
    );
    return _peaceSuccess(
      next,
      '${_countryName(next, enemyLeader)} отклонила аннексию '
      '(шанс был $chance%).',
      accepted: false,
    );
  }

  var next = state;
  for (final region in occupiable) {
    next = _transferRegion(next, region, state.playerCountryId);
  }
  next = _endWar(
    next,
    war,
    title: 'Аннексия',
    body:
        '${_countryName(next, state.playerCountryId)} аннексировала '
        '${occupiable.length} регион(ов) '
        '${_countryName(next, enemyLeader)}.',
  );
  return _peaceSuccess(next, 'Аннексировано регионов: ${occupiable.length}.');
}

double warWeariness(WorldState state, String countryId) {
  final count = state.wars.where((war) => war.involves(countryId)).length;
  if (count == 0) return 0;
  return math.min(1.5, 0.5 * count);
}

double occupationIncome(WorldState state, String countryId) {
  var income = 0.0;
  for (final region in state.regions.values) {
    if (region.isOccupied && region.occupierId == countryId) {
      income += region.gdp * 0.30 / 365;
    }
  }
  return income;
}

double occupationLoss(WorldState state, String countryId) {
  var loss = 0.0;
  for (final region in state.regions.values) {
    if (region.isOccupied &&
        region.ownerId == countryId &&
        region.occupierId != countryId) {
      loss += region.gdp * 0.30 / 365;
    }
  }
  return loss;
}

/// Регионы, которые ИИ готов уступить в обмен на мир: свои приграничные
/// области с наименьшим ВВП, без столицы и без чужих владений.
List<RegionState> _peaceGiftRegions(
  WorldState state,
  War war,
  String aiLeader,
  String playerId,
) {
  final friendly = war.sideOf(playerId).toSet();
  final own = state.regions.values
      .where(
        (region) =>
            region.ownerId == aiLeader && !region.isOccupied && region.gdp > 0,
      )
      .toList(growable: false);
  if (own.length < 3) return const [];

  final border = own
      .where((region) {
        for (final neighborId in region.neighbors) {
          final neighbor = state.regions[neighborId];
          if (neighbor != null && friendly.contains(neighbor.controllerId)) {
            return true;
          }
        }
        return false;
      })
      .toList(growable: false);
  if (border.isEmpty) return const [];

  var capitalGdp = -1.0;
  for (final region in own) {
    if (region.gdp > capitalGdp) capitalGdp = region.gdp;
  }
  final candidates =
      border.where((region) => region.gdp < capitalGdp).toList(growable: false)
        ..sort((a, b) => a.gdp.compareTo(b.gdp));
  return candidates.take(2).toList(growable: false);
}

String _regionNames(WorldState state, Iterable<String> regionIds) {
  return regionIds.map((id) => state.regions[id]?.name ?? id).join(', ');
}

WorldState maybeAiPeaceOffer(WorldState state) {
  if (state.gameEnd != null) return state;
  if (state.pendingPeace != null) return state;
  final playerId = state.playerCountryId;

  for (final war in state.wars) {
    if (!war.involves(playerId)) continue;
    final aiLeader = war.opponentLeaderOf(playerId);
    if (aiLeader.isEmpty || !state.countries.containsKey(aiLeader)) {
      continue;
    }
    if (war.lastPeaceOfferDay >= 0 && state.day - war.lastPeaceOfferDay < 10) {
      continue;
    }

    final score = warScoreFor(state, war, playerId);
    final aiSide = war.sideOf(aiLeader).toSet();
    final friendly = war.sideOf(playerId).toSet();
    final aiRegions = state.regions.values
        .where((region) => aiSide.contains(region.ownerId))
        .toList(growable: false);
    final fullyOccupied =
        aiRegions.isNotEmpty &&
        aiRegions.every((region) => friendly.contains(region.controllerId));

    // Регионы, которые игрок удерживает у самого лидера противника.
    final playerHeld = aiRegions
        .where(
          (region) =>
              region.ownerId == aiLeader &&
              friendly.contains(region.controllerId),
        )
        .toList(growable: false);
    // Регионы игрока, которые удерживает противник.
    final aiHeld = state.regions.values
        .where(
          (region) =>
              friendly.contains(region.ownerId) &&
              aiSide.contains(region.controllerId),
        )
        .toList(growable: false);

    final aiLosing = score >= 40 || fullyOccupied;
    final aiWinning =
        score <= -40 && aiHeld.isNotEmpty && state.day - war.startDay >= 30;
    if (!aiLosing && !aiWinning) continue;
    if (aiWinning &&
        random01(state.seed, state.day, 'ai-offer|${war.id}') >= 0.25) {
      continue;
    }

    final PeaceOffer offer;
    var cededRegionIds = const <String>[];
    var cededToId = '';
    var text = '';
    if (aiLosing) {
      offer = score >= 70 || fullyOccupied
          ? PeaceOffer.capitulate
          : PeaceOffer.whitePeace;
      if (playerHeld.isNotEmpty) {
        cededRegionIds = playerHeld.map((region) => region.id).toList();
        cededToId = playerId;
        text =
            'Мы готовы прекратить огонь и признать ваши права на занятые '
            'регионы: ${_regionNames(state, cededRegionIds)}.';
      } else if (offer == PeaceOffer.whitePeace) {
        final gift = _peaceGiftRegions(state, war, aiLeader, playerId);
        if (gift.isNotEmpty) {
          cededRegionIds = gift.map((region) => region.id).toList();
          cededToId = playerId;
          text =
              'Мы готовы уступить вам регионы '
              '${_regionNames(state, cededRegionIds)} в обмен на мир.';
        }
      }
      if (text.isEmpty) {
        text = offer == PeaceOffer.capitulate
            ? 'Мы признаём поражение и готовы выплатить репарации.'
            : 'Мы предлагаем прекратить огонь на текущих линиях.';
      }
    } else {
      offer = PeaceOffer.whitePeace;
      cededRegionIds = aiHeld.map((region) => region.id).toList();
      cededToId = aiLeader;
      text =
          'Мы готовы прекратить огонь, если вы признаете наши права на '
          'занятые регионы: ${_regionNames(state, cededRegionIds)}.';
    }

    final updatedWar = war.copyWith(lastPeaceOfferDay: state.day);
    var next = _replaceWar(state, updatedWar);
    next = next.copyWith(
      pendingPeace: PendingPeace(
        warId: war.id,
        fromCountryId: aiLeader,
        day: state.day,
        offer: offer,
        kind: PeaceProposalKind.aiOffer,
        cededRegionIds: cededRegionIds,
        cededToId: cededToId,
        text: text,
      ),
    );
    next = _withNews(
      next,
      title: 'Предложение мира',
      body:
          '${_countryName(next, aiLeader)} предлагает '
          '${offer == PeaceOffer.capitulate ? 'капитуляцию' : 'мир'}.',
    );
    return next;
  }
  return state;
}

WorldState _applySweetener(WorldState state, PendingPeace pending) {
  final mediator = pending.mediatorId;
  if (mediator.isEmpty || !state.countries.containsKey(mediator)) return state;
  final playerId = state.playerCountryId;
  var next = _changeRelation(state, mediator, 10);
  switch (pending.sweetener) {
    case 'trade':
      final blocked =
          hasTreaty(state, playerId, mediator, TreatyType.tradeAgreement) ||
          hasSanctionsBy(state, playerId, mediator) ||
          hasSanctionsBy(state, mediator, playerId);
      if (!blocked) {
        next = next.copyWith(
          treaties: [
            ...next.treaties,
            Treaty.between(
              TreatyType.tradeAgreement,
              playerId,
              mediator,
              startDay: next.day,
            ),
          ],
        );
      }
    case 'aid':
      final amount = (state.countries[mediator]?.gdp ?? 0) * 0.005;
      if (amount > 0) {
        next = _updateCountry(
          next,
          playerId,
          (country) => country.copyWith(treasury: country.treasury + amount),
        );
      }
    case 'sanctions':
      next = next.copyWith(
        sanctions: next.sanctions
            .where(
              (sanction) =>
                  !(sanction.senderId == mediator &&
                      sanction.targetId == playerId),
            )
            .toList(growable: false),
      );
  }
  return next;
}

PeaceOutcome acceptAiPeaceOffer(WorldState state) {
  final pending = state.pendingPeace;
  if (pending == null) {
    return _peaceFailure(state, 'Нет предложения мира');
  }
  final war = warById(state, pending.warId);
  if (war == null) {
    return _peaceFailure(
      state.copyWith(clearPendingPeace: true),
      'Война уже завершена',
    );
  }

  final aiLeader = pending.fromCountryId;
  var next = state;
  var reparations = 0.0;
  if (pending.offer == PeaceOffer.capitulate) {
    final ai = state.countries[aiLeader];
    if (ai != null) {
      final amount = ai.gdp * 0.05;
      reparations = math.min(amount, ai.treasury);
      next = _updateCountry(
        next,
        aiLeader,
        (country) => country.copyWith(
          treasury: math.max(0.0, country.treasury - reparations),
        ),
      );
      next = _updateCountry(
        next,
        state.playerCountryId,
        (country) => country.copyWith(treasury: country.treasury + reparations),
      );
    }
  }

  final cededNames = <String>[];
  for (final regionId in pending.cededRegionIds) {
    final region = state.regions[regionId];
    if (region == null || pending.cededToId.isEmpty) continue;
    cededNames.add(region.name);
  }
  final suffix = reparations > 0
      ? ' Репарации: ${reparations.toStringAsFixed(2)} млрд.'
      : '';
  final cededSuffix = cededNames.isEmpty
      ? ''
      : ' Переданы регионы: ${cededNames.join(', ')}.';
  next = _endWar(
    next,
    war,
    title: 'Мир',
    body:
        '${_countryName(next, aiLeader)} и '
        '${_countryName(next, state.playerCountryId)} заключили мир.$suffix'
        '$cededSuffix',
  );
  for (final regionId in pending.cededRegionIds) {
    next = transferRegion(
      next,
      regionId,
      pending.cededToId,
      withdrawGarrison: true,
    );
  }
  next = _applySweetener(next, pending);
  next = next.copyWith(clearPendingPeace: true);
  return _peaceSuccess(next, 'Мир заключён.$suffix$cededSuffix');
}

WorldState rejectAiPeaceOffer(WorldState state) {
  final pending = state.pendingPeace;
  if (pending == null) return state;
  var next = state.copyWith(clearPendingPeace: true);
  var mediatorNote = '';
  if (pending.mediatorId.isNotEmpty) {
    next = _changeRelation(next, pending.mediatorId, -5);
    mediatorNote =
        ' Посредник ${_countryName(next, pending.mediatorId)} разочарован.';
  }
  next = _withNews(
    next,
    title: 'Мир отклонён',
    body:
        '${_countryName(next, pending.fromCountryId)} получила отказ. '
        'Война продолжается.$mediatorNote',
  );
  return next;
}

WorldState advanceWarDay(WorldState state, int day) {
  var next = state;
  final playerId = state.playerCountryId;

  // Недовольство оккупированных регионов и восстания.
  for (final region in state.regions.values) {
    if (!region.isOccupied) continue;
    final controller = state.countries[region.occupierId];
    if (controller == null) continue;
    final increase = (0.2 + math.max(0.0, 0.03 - controller.militaryShare) * 30)
        .clamp(0.1, 1.0);
    final unrest = math.min(100.0, region.unrest + increase);
    if (unrest >= 100) {
      final wasPlayer =
          region.ownerId == playerId || region.occupierId == playerId;
      next = _updateRegion(
        next,
        region.id,
        (current) => current.copyWith(occupierId: '', troops: 0, unrest: 50),
      );
      if (wasPlayer) {
        next = _withNews(
          next,
          title: 'Восстание',
          body:
              'Регион ${region.name} освободился от оккупации '
              '${_countryName(state, region.occupierId)}.',
        );
      }
    } else {
      next = _updateRegion(
        next,
        region.id,
        (current) => current.copyWith(unrest: unrest),
      );
    }
  }

  // Полная оккупация: через 30 дней страна аннексируется.
  for (final war in state.wars) {
    final defenderRegions = next.regions.values
        .where((region) => war.defenderSide.contains(region.ownerId))
        .toList(growable: false);
    final fullyOccupied =
        defenderRegions.isNotEmpty &&
        defenderRegions.every(
          (region) => war.attackerSide.contains(region.controllerId),
        );
    final current = warById(next, war.id);
    if (current == null) continue;

    if (!fullyOccupied) {
      if (current.fullOccupationSince != null) {
        next = _replaceWar(next, current.copyWith(clearFullOccupation: true));
      }
      continue;
    }

    if (current.fullOccupationSince == null) {
      next = _replaceWar(next, current.copyWith(fullOccupationSince: day));
      next = _withNews(
        next,
        title: 'Полная оккупация',
        body:
            '${_countryName(next, war.defenderId)} полностью оккупирована. '
            'Через 30 дней начнётся аннексия.',
        importance: NewsImportance.breaking,
      );
      continue;
    }

    if (day - current.fullOccupationSince! < 30 || war.defenderId == playerId) {
      continue;
    }

    var annexed = next;
    for (final region in defenderRegions) {
      annexed = _transferRegion(annexed, region, war.attackerId);
    }
    annexed = _restoreOccupations(annexed, current);
    annexed = _removeWar(annexed, current);
    annexed = _withNews(
      annexed,
      title: 'Страна аннексирована',
      body:
          '${_countryName(annexed, war.attackerId)} аннексировала '
          '${_countryName(annexed, war.defenderId)} после 30 дней '
          'полной оккупации.',
      importance: NewsImportance.breaking,
    );
    next = annexed;
  }

  return next;
}
