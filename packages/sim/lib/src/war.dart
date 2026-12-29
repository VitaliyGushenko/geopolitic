import 'dart:math' as math;

import 'alliances.dart';
import 'army_orders.dart';
import 'diplomacy.dart';
import 'geography.dart';
import 'memory.dart';
import 'models.dart';
import 'politics.dart';
import 'pows.dart';
import 'resources.dart';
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

class BattleFactor {
  const BattleFactor(this.label, this.multiplier);

  final String label;

  /// Во сколько раз множитель увеличивает силу стороны.
  final double multiplier;

  String get text {
    final percent = ((multiplier - 1) * 100).round();
    return '${percent >= 0 ? '+' : ''}$percent%';
  }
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
    this.attackFactors = const [],
    this.defenseFactors = const [],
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
  final List<BattleFactor> attackFactors;
  final List<BattleFactor> defenseFactors;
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

class GarrisonOutcome {
  const GarrisonOutcome({
    required this.state,
    required this.ok,
    required this.message,
    this.days = 0,
    this.instant = false,
  });

  final WorldState state;
  final bool ok;
  final String message;
  final int days;
  final bool instant;
}

class FortificationOutcome {
  const FortificationOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

/// Максимальный уровень укреплений одного региона.
const double maxFortification = 12;

/// Бонус к обороне за каждый уровень укреплений.
const double fortificationBonus = 0.08;

/// Стоимость одного шага укрепления региона.
///
/// Чем выше текущий уровень, тем дороже следующий шаг: максимальный рубеж
/// требует вложений, сопоставимых с несколькими процентами ВВП.
double fortificationCost(
  WorldState state,
  String regionId, {
  double amount = 2,
  String? countryId,
}) {
  final region = state.regions[regionId];
  final country = state.countries[countryId ?? state.playerCountryId];
  if (region == null || country == null) return 0;
  final share = (amount / 2).clamp(0.5, 10.0);
  final levelFactor = 1 + region.fortification * 0.25;
  return math.max(0.001, country.gdp * 0.002 * share * levelFactor);
}

/// Строит укрепления в своём регионе за счёт казны.
FortificationOutcome buildFortification(
  WorldState state,
  String regionId, {
  double amount = 2,
}) => buildFortificationFor(
  state,
  state.playerCountryId,
  regionId,
  amount: amount,
);

/// Строит укрепления в регионе страны [countryId]. Используется игроком и ИИ.
FortificationOutcome buildFortificationFor(
  WorldState state,
  String countryId,
  String regionId, {
  double amount = 2,
  bool withNews = true,
}) {
  final region = state.regions[regionId];
  final country = state.countries[countryId];
  if (region == null || country == null) {
    return FortificationOutcome(
      state: state,
      ok: false,
      message: 'Регион не найден',
    );
  }
  if (region.controllerId != countryId) {
    return FortificationOutcome(
      state: state,
      ok: false,
      message: 'Укреплять можно только свой регион',
    );
  }
  if (region.fortification >= maxFortification) {
    return FortificationOutcome(
      state: state,
      ok: false,
      message: 'Укрепления уже максимальны',
    );
  }
  final add = math.min(amount, maxFortification - region.fortification);
  final cost = fortificationCost(
    state,
    regionId,
    amount: add,
    countryId: countryId,
  );
  if (country.treasury < cost) {
    return FortificationOutcome(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств',
    );
  }

  var next = _updateRegion(
    state,
    regionId,
    (current) => current.copyWith(
      fortification: math.min(maxFortification, current.fortification + add),
    ),
  );
  next = _updateCountry(
    next,
    countryId,
    (country) => country.copyWith(treasury: country.treasury - cost),
  );
  if (!withNews) {
    return FortificationOutcome(
      state: next,
      ok: true,
      message: 'Укрепления построены',
    );
  }
  next = _withNews(
    next,
    title: 'Укрепления',
    body:
        'В регионе ${region.name} построены укрепления '
        '(+${add.toStringAsFixed(1)}).',
  );
  return FortificationOutcome(
    state: next,
    ok: true,
    message:
        'Укрепления ${region.name}: '
        '+${add.toStringAsFixed(1)} за ${cost.toStringAsFixed(2)} млрд.',
  );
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
  String cause = '',
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: 'war',
    importance: importance,
    cause: cause,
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
  double attackerPrisonersTaken = 0,
  double defenderPrisonersTaken = 0,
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
    attackerPrisonersTaken: attackerPrisonersTaken,
    defenderPrisonersTaken: defenderPrisonersTaken,
  );
  final updated = war.copyWith(
    attackerLosses:
        war.attackerLosses +
        (attackerWasWarAttacker ? attackerLoss : defenderLoss),
    defenderLosses:
        war.defenderLosses +
        (attackerWasWarAttacker ? defenderLoss : attackerLoss),
    attackerPrisonersTaken:
        war.attackerPrisonersTaken +
        (attackerWasWarAttacker
            ? attackerPrisonersTaken
            : defenderPrisonersTaken),
    defenderPrisonersTaken:
        war.defenderPrisonersTaken +
        (attackerWasWarAttacker
            ? defenderPrisonersTaken
            : attackerPrisonersTaken),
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

final Expando<Map<String, bool>> _borderCache = Expando<Map<String, bool>>(
  'sharesBorder',
);

bool sharesBorder(WorldState state, String a, String b) {
  final cache = _borderCache[state] ??= {};
  final key = a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
  final cached = cache[key];
  if (cached != null) return cached;
  var result = false;
  for (final region in state.regions.values) {
    if (region.controllerId != a) continue;
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && neighbor.controllerId == b) {
        result = true;
        break;
      }
    }
    if (result) break;
  }
  cache[key] = result;
  return result;
}

/// Все страны, с которыми [countryId] сейчас воюет (включая союзников
/// противоположной стороны).
Set<String> warEnemyIds(WorldState state, String countryId) {
  final result = <String>{};
  for (final war in state.wars) {
    if (!war.involves(countryId)) continue;
    result.addAll(war.sideOf(war.opponentLeaderOf(countryId)));
  }
  return result;
}

/// Регионы страны на линии соприкосновения с противником.
List<RegionState> warFrontRegions(WorldState state, String countryId) {
  final enemies = warEnemyIds(state, countryId);
  if (enemies.isEmpty) return const [];
  final result = <RegionState>[];
  for (final region in state.regions.values) {
    if (region.controllerId != countryId) continue;
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && enemies.contains(neighbor.controllerId)) {
        result.add(region);
        break;
      }
    }
  }
  result.sort((a, b) => b.gdp.compareTo(a.gdp));
  return result;
}

/// Война, к линии соприкосновения которой относится выбранный фронт.
///
/// Берём войну с наибольшим числом выбранных регионов, граничащих с
/// противником. Если ни один регион не соприкасается с врагом, возвращаем
/// `null`: это тыловой или «домашний» фронт без боевой привязки.
War? warForFrontRegions(
  WorldState state,
  String countryId,
  List<String> regionIds,
) {
  final selected = regionIds.toSet();
  War? best;
  var bestBorders = 0;
  for (final war in state.wars) {
    if (!war.involves(countryId)) continue;
    final enemy = war.sideOf(war.opponentLeaderOf(countryId)).toSet();
    var borders = 0;
    for (final id in selected) {
      final region = state.regions[id];
      if (region == null) continue;
      if (region.neighbors.any(
        (neighborId) => enemy.contains(state.regions[neighborId]?.controllerId),
      )) {
        borders += 1;
      }
    }
    if (borders > bestBorders) {
      best = war;
      bestBorders = borders;
    }
  }
  return best;
}

/// Войска страны [countryId] в регионах, граничащих с [enemyId].
double borderTroopsAgainst(WorldState state, String countryId, String enemyId) {
  var total = 0.0;
  for (final region in state.regions.values) {
    if (region.controllerId != countryId) continue;
    for (final neighborId in region.neighbors) {
      if (state.regions[neighborId]?.controllerId == enemyId) {
        total += region.troops;
        break;
      }
    }
  }
  return total;
}

/// Перебрасывает резерв и часть внутренних гарнизонов ИИ на фронт.
///
/// Изначально армия полностью распределена по регионам, но новые солдаты
/// приходят в резерв. Без этой функции ИИ объявляет войны и не может их
/// вести: на границе стоят старые гарнизоны, а свежие дивизии «висят» в
/// резерве. Мы целимся в 85% армии на фронте в обычном режиме и в 70% при
/// экстренной обороне.
WorldState deployArmyToWarFronts(
  WorldState state,
  String countryId, {
  bool emergency = false,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) return state;
  War? currentWar;
  for (final war in state.wars) {
    if (war.involves(countryId)) {
      currentWar = war;
      break;
    }
  }
  if (currentWar == null) return state;
  // Во время отступления фронт не пополняем: иначе ИИ отводит войска и
  // тут же возвращает их обратно, и отступление превращается в телепорт.
  if (frontIsRetreating(state, countryId, currentWar.id)) return state;

  final score = warScoreFor(state, currentWar, countryId);
  final exhaustion = warExhaustion(state, currentWar, countryId);
  final stance = emergency || score <= -20 || exhaustion >= 0.60
      ? FrontStance.defend
      : FrontStance.attack;

  // Приказ фронта обновляем каждый раз, даже если переброска войск ещё
  // на кулдауне: страна может перейти к обороне, не переставляя корпуса.
  var next = state;
  for (final front in frontsOf(state, countryId)) {
    if (front.warId.isNotEmpty && front.warId != currentWar.id) continue;
    next = setFrontStance(next, front.id, stance);
  }

  // Лимита на число колонн нет: большие страны законно ведут десятки
  // маршей. От ежедневной перетасовки защищает кулдаун фронта.
  if (!emergency &&
      country.lastFrontDay >= 0 &&
      state.day - country.lastFrontDay < frontFormationCooldownDays) {
    return next;
  }

  // Если страна уже объявила фронт, ИИ держится его, пока регионы свои.
  final declared = country.frontRegionIds
      .map((id) => state.regions[id])
      .whereType<RegionState>()
      .where((region) => region.controllerId == countryId)
      .toList(growable: false);
  var fronts = declared.isNotEmpty
      ? declared
      : warFrontRegions(state, countryId);
  if (fronts.isEmpty) {
    // Морская война без общей границы: собираем войска в портах.
    if (isLandlockedCountry(state, countryId)) return next;
    fronts =
        state.regions.values
            .where(
              (region) =>
                  region.controllerId == countryId &&
                  region.isCoastal &&
                  region.isPort,
            )
            .toList(growable: false)
          ..sort((a, b) => b.gdp.compareTo(a.gdp));
    if (fronts.isEmpty) {
      fronts =
          state.regions.values
              .where(
                (region) =>
                    region.controllerId == countryId && region.isCoastal,
              )
              .toList(growable: false)
            ..sort((a, b) => b.gdp.compareTo(a.gdp));
    }
    if (fronts.isEmpty) return next;
  }

  // Столица под ударом — отдельный приоритет фронта.
  final capital = state.regions[country.capitalRegionId];
  if (capital != null && capital.controllerId == countryId) {
    final threatened = capital.neighbors.any((neighborId) {
      final neighbor = state.regions[neighborId];
      if (neighbor == null) return false;
      return currentWar!.involves(neighbor.controllerId) &&
          neighbor.controllerId != countryId;
    });
    if (threatened && !fronts.any((region) => region.id == capital.id)) {
      fronts = [capital, ...fronts];
    }
  }

  final targets = fronts
      .take(8)
      .map((region) => region.id)
      .toList(growable: false);
  return formFront(
    next,
    countryId: countryId,
    targetRegionIds: targets,
    share: emergency ? 0.70 : 0.85,
    warId: currentWar.id,
    stance: stance,
    objectiveRegionId: currentWar.goal?.regionId ?? '',
  ).state;
}

String? warDeclarationBlockBetween(
  WorldState state,
  String attackerId,
  String defenderId,
) {
  if (attackerId == defenderId) {
    return 'Нельзя объявить войну самому себе';
  }
  final attacker = state.countries[attackerId];
  final defender = state.countries[defenderId];
  if (attacker == null || defender == null) {
    return 'Страна не найдена';
  }
  if (!attacker.sovereign) {
    return 'Несуверенная территория не ведёт самостоятельную войну';
  }
  if (defender.parentId == attackerId) {
    return 'Это ваша зависимая территория';
  }
  // Несуверенные территории можно занять: иначе Гибралтар, Гонконг и
  // Гренландия навсегда остаются неуязвимыми декорациями.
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
    final reachable = state.regions.values.any(
      (region) =>
          region.controllerId == defenderId &&
          canProjectNavalPower(state, attackerId, region),
    );
    if (!reachable) {
      return 'Нет достижимого фронта: нужен порт, флот и дальность';
    }
  }
  if (!isCountryActive(state, attackerId) ||
      !isCountryActive(state, defenderId)) {
    return 'Страна потеряла все регионы';
  }
  return null;
}

String? warDeclarationBlock(WorldState state, String targetId) {
  if (state.challenge == GameChallenge.pacifist) {
    return 'Испытание «Пацифист»: объявлять войны нельзя';
  }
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

/// Что игрок реально увидит на фронте, а не только в суммарной армии.
class WarDeclarationPreview {
  const WarDeclarationPreview({
    required this.ownTotal,
    required this.enemyTotal,
    required this.ownFront,
    required this.enemyFront,
    required this.ownAllies,
    required this.enemyAllies,
    required this.enemyAllyNames,
    required this.hasBorder,
    required this.frontWarning,
    required this.expectedCondemnations,
    required this.expectedSanctions,
  });

  final double ownTotal;
  final double enemyTotal;
  final double ownFront;
  final double enemyFront;
  final int ownAllies;
  final int enemyAllies;
  final List<String> enemyAllyNames;
  final bool hasBorder;
  final String? frontWarning;

  /// Сколько стран, вероятно, публично осудят нападение.
  final int expectedCondemnations;

  /// Сколько крупных стран могут ввести санкции.
  final int expectedSanctions;

  bool get frontAdvantage => ownFront >= enemyFront * 1.15;
}

/// Оценка готовности к войне: фронт, союзники и предупреждение.
WarDeclarationPreview warDeclarationPreview(
  WorldState state,
  String attackerId,
  String defenderId,
) {
  final attacker = state.countries[attackerId];
  final defender = state.countries[defenderId];
  final ownFront = borderTroopsAgainst(state, attackerId, defenderId);
  final enemyFront = borderTroopsAgainst(state, defenderId, attackerId);
  final ownAlliance = militaryAllianceOf(state, attackerId);
  final enemyAlliance = militaryAllianceOf(state, defenderId);
  final enemyAllyNames = <String>[];
  if (enemyAlliance != null) {
    for (final member in enemyAlliance.members) {
      if (member == defenderId || member == attackerId) continue;
      final country = state.countries[member];
      if (country == null || country.collapsed || !country.sovereign) continue;
      enemyAllyNames.add(country.name);
    }
  }
  var expectedCondemnations = 0;
  var expectedSanctions = 0;
  for (final country in state.countries.values) {
    if (country.id == attackerId || country.id == defenderId) continue;
    if (country.collapsed || !country.sovereign) continue;
    if (country.aiProfile == AiProfile.isolationist) continue;
    final relationDefender = relationBetween(state, country.id, defenderId);
    final relationAttacker = relationBetween(state, country.id, attackerId);
    if (relationDefender >= 20 || relationAttacker <= -30) {
      expectedCondemnations += 1;
      if (country.gdp >= (attacker?.gdp ?? 0) * 0.9 &&
          relationAttacker <= -30) {
        expectedSanctions += 1;
      }
    }
  }
  String? warning;
  if (ownFront <= 0) {
    warning = 'На общей границе нет ваших войск. Сначала сформируйте фронт.';
  } else if (ownFront < enemyFront * 1.15) {
    warning =
        'Ваш фронт слабее заслона противника. Война начнётся без перевеса.';
  } else if (ownFront < (attacker?.army ?? 0) * 0.15) {
    warning =
        'На фронте лишь малая часть армии. Остальные войска далеко от границы.';
  }
  return WarDeclarationPreview(
    ownTotal: attacker?.army ?? 0,
    enemyTotal: defender?.army ?? 0,
    ownFront: ownFront,
    enemyFront: enemyFront,
    ownAllies: ownAlliance == null
        ? 0
        : math.max(0, ownAlliance.members.length - 1),
    enemyAllies: enemyAllyNames.length,
    enemyAllyNames: enemyAllyNames,
    hasBorder: sharesBorder(state, attackerId, defenderId),
    frontWarning: warning,
    expectedCondemnations: expectedCondemnations,
    expectedSanctions: expectedSanctions,
  );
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
  final attackerExports = resourceExports(attackerId, state: state);
  final defenderExports = resourceExports(defenderId, state: state);
  final resourceRivalry =
      defenderExports.difference(attackerExports).isNotEmpty && relation <= -20;
  final historical =
      (attacker?.memory.grudgeOf(defenderId) ?? 0) >= 25 || relation <= -80;
  final territorial =
      sharesBorder(state, attackerId, defenderId) &&
      relation <= -20 &&
      (attacker?.revanchism ?? 0) >= 35;

  final type = defenderSanctioned || attackerSanctioned
      ? CasusBelliType.sanctions
      : historical
      ? CasusBelliType.historical
      : territorial
      ? CasusBelliType.territorial
      : relation <= -60 && sharesBorder(state, attackerId, defenderId)
      ? CasusBelliType.security
      : relation <= -30 && sharesBorder(state, attackerId, defenderId)
      ? CasusBelliType.border
      : resourceRivalry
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

/// Формирует цель войны из причины и географии.
WarGoal warGoalFor(
  WorldState state,
  String attackerId,
  String defenderId,
  CasusBelli reason,
) {
  final defender = state.countries[defenderId];
  final defenderName = defender?.name ?? defenderId;
  RegionState? bestRegion;
  var bestScore = -1.0;
  for (final region in state.regions.values) {
    if (region.ownerId != defenderId) continue;
    var borders = false;
    for (final neighborId in region.neighbors) {
      if (state.regions[neighborId]?.controllerId == attackerId) {
        borders = true;
        break;
      }
    }
    final score =
        region.gdp +
        (borders ? 10000 : 0) +
        (reason.type == CasusBelliType.resources && region.resource != null
            ? 15000
            : 0);
    if (score > bestScore) {
      bestScore = score;
      bestRegion = region;
    }
  }

  final type = switch (reason.type) {
    CasusBelliType.territorial ||
    CasusBelliType.historical ||
    CasusBelliType.compatriots ||
    CasusBelliType.resources =>
      bestRegion == null ? WarGoalType.reparations : WarGoalType.territory,
    CasusBelliType.sanctions ||
    CasusBelliType.security ||
    CasusBelliType.border => WarGoalType.demilitarization,
    CasusBelliType.influence =>
      (defender?.stability ?? 60) < 45
          ? WarGoalType.regimeChange
          : WarGoalType.reparations,
  };
  final regionId = type == WarGoalType.territory ? (bestRegion?.id ?? '') : '';
  final regionName = type == WarGoalType.territory
      ? (bestRegion?.name ?? '')
      : '';
  final text = switch (type) {
    WarGoalType.territory => 'Установить контроль над регионом $regionName.',
    WarGoalType.reparations => 'Добиться репараций и ослабления $defenderName.',
    WarGoalType.demilitarization =>
      'Заставить $defenderName свернуть наступательный военный потенциал.',
    WarGoalType.regimeChange =>
      'Добиться смены политического режима в $defenderName.',
  };

  return WarGoal(
    type: type,
    regionId: regionId,
    regionName: regionName,
    text: text,
  );
}

/// Цель войны, выбранная игроком.
///
/// Для территориальных требований нужен регион цели; если он не передан,
/// выбирается лучший приграничный регион, как и в автоматической цели.
WarGoal warGoalForSelection(
  WorldState state,
  String attackerId,
  String defenderId,
  WarGoalType type, {
  String? regionId,
}) {
  final defender = state.countries[defenderId];
  final defenderName = defender?.name ?? defenderId;
  if (type != WarGoalType.territory) {
    final text = switch (type) {
      WarGoalType.reparations =>
        'Добиться репараций и ослабления $defenderName.',
      WarGoalType.demilitarization =>
        'Заставить $defenderName свернуть наступательный военный потенциал.',
      WarGoalType.regimeChange => 'Добиться смены режима в $defenderName.',
      WarGoalType.territory => '',
    };
    return WarGoal(type: type, text: text);
  }

  RegionState? region;
  if (regionId != null) {
    final candidate = state.regions[regionId];
    if (candidate != null && candidate.ownerId == defenderId) {
      region = candidate;
    }
  }
  if (region == null) {
    var bestScore = -1.0;
    for (final candidate in state.regions.values) {
      if (candidate.ownerId != defenderId) continue;
      var borders = false;
      for (final neighborId in candidate.neighbors) {
        if (state.regions[neighborId]?.controllerId == attackerId) {
          borders = true;
          break;
        }
      }
      final score = candidate.gdp + (borders ? 10000 : 0);
      if (score > bestScore) {
        bestScore = score;
        region = candidate;
      }
    }
  }
  if (region == null) {
    return const WarGoal(
      type: WarGoalType.reparations,
      text: 'Добиться репараций: у противника нет доступных регионов.',
    );
  }
  return WarGoal(
    type: WarGoalType.territory,
    regionId: region.id,
    regionName: region.name,
    text: 'Установить контроль над регионом ${region.name}.',
  );
}

WarOutcome declareWarBetween(
  WorldState state,
  String attackerId,
  String defenderId, {
  bool playerInitiated = false,
  CasusBelli? casusBelli,
  WarGoal? goal,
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
  next = rememberWarStart(next, attackerId, defenderId);
  next = adjustReputation(next, attackerId, -8);
  next = adjustReputation(next, defenderId, 1);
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
  final selectedGoal = goal ?? warGoalFor(next, attackerId, defenderId, reason);
  var war = War.start(
    attackerId: attackerId,
    defenderId: defenderId,
    startDay: next.day,
    defenderAllianceId: defenderAlliance?.id ?? '',
    casusBelliCode: reason.type.code,
    casusBelliText: reason.text,
    goal: selectedGoal,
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

  // Зависимую территорию защищает суверенная страна-опекун.
  final parentId = defender.parentId;
  if (parentId.isNotEmpty &&
      parentId != attackerId &&
      parentId != defenderId &&
      next.countries.containsKey(parentId) &&
      !defenderAllies.contains(parentId) &&
      !next.wars.any((w) => w.involves(parentId) && w.involves(attackerId))) {
    defenderAllies.add(parentId);
    next = _changeRelationBetween(next, attackerId, parentId, -20);
    war = war.copyWith(defenderAllies: defenderAllies);
    next = _replaceWar(next, war);
    next = _withNews(
      next,
      title: 'Опекун вступает в войну',
      body:
          '${_countryName(next, parentId)} вступает в войну на стороне '
          'своей территории ${_countryName(next, defenderId)}.',
      importance: NewsImportance.breaking,
    );
  }

  next = _withNews(
    next,
    title: 'Война объявлена',
    body:
        '${_countryName(next, attackerId)} объявила войну '
        '${_countryName(next, defenderId)}.\nПричина: ${reason.text}',
    importance: NewsImportance.breaking,
    cause: reason.type.label,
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

WarOutcome declareWar(
  WorldState state,
  String targetId, {
  WarGoalType? goalType,
  String? goalRegionId,
}) {
  final block = warDeclarationBlock(state, targetId);
  if (block != null) {
    return WarOutcome(state: state, ok: false, accepted: false, message: block);
  }
  final goal = goalType == null
      ? null
      : warGoalForSelection(
          state,
          state.playerCountryId,
          targetId,
          goalType,
          regionId: goalRegionId,
        );
  return declareWarBetween(
    state,
    state.playerCountryId,
    targetId,
    playerInitiated: true,
    goal: goal,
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
  return armyReserveFor(state, countryId);
}

/// Гарантирует, что сумма гарнизонов не превышает общую армию страны.
///
/// Нужен после событий, потерь и передачи регионов: иначе в UI можно
/// получить резерв 0 при «отрицательной» разнице и некорректные гарнизоны.
WorldState normalizeArmyDeployment(WorldState state, String countryId) {
  return normalizeArmyDeploymentFor(state, countryId);
}

GarrisonOutcome setRegionTroops(
  WorldState state,
  String regionId,
  double troops,
) {
  final region = state.regions[regionId];
  if (region == null || region.controllerId != state.playerCountryId) {
    return GarrisonOutcome(
      state: state,
      ok: false,
      message: 'Регион не найден или не ваш',
    );
  }
  final staging = stagingRegionFor(state, state.playerCountryId);
  if (staging == null) {
    return GarrisonOutcome(
      state: state,
      ok: false,
      message: 'Нет своего региона для сбора резерва',
    );
  }
  final remaining = state.player.armyMovementRemaining;
  if (remaining <= 0) {
    return GarrisonOutcome(
      state: state,
      ok: false,
      message: 'Дневной лимит перемещения исчерпан',
    );
  }

  final delta = troops - region.troops;
  if (delta.abs() <= 0.001) {
    return GarrisonOutcome(
      state: state,
      ok: false,
      message: 'Гарнизон не изменится',
    );
  }

  if (delta > 0) {
    final available = math.min(
      armyReserve(state, state.playerCountryId),
      remaining,
    );
    final amount = math.min(delta, available);
    if (amount <= 0.001) {
      return GarrisonOutcome(
        state: state,
        ok: false,
        message: 'Нет доступного резерва или лимита перемещения',
      );
    }
    if (regionId == staging) {
      var next = _updateRegion(
        state,
        regionId,
        (current) => current.copyWith(troops: current.troops + amount),
      );
      next = _updateCountry(
        next,
        state.playerCountryId,
        (current) => current.copyWith(
          armyMovementUsed: current.armyMovementUsed + amount,
        ),
      );
      return GarrisonOutcome(
        state: next,
        ok: true,
        message:
            'Гарнизон: ${(region.troops + amount).toStringAsFixed(1)} тыс. '
            '(резерв уже в этом регионе)',
        instant: true,
      );
    }
    final result = orderArmyMove(
      state,
      countryId: state.playerCountryId,
      sourceRegionId: staging,
      targetRegionId: regionId,
      troops: amount,
      fromReserve: true,
    );
    return GarrisonOutcome(
      state: result.state,
      ok: result.ok,
      message: result.message,
      days: _movementDays(result.state, result.movementIds),
    );
  }

  final amount = math.min(region.troops - troops, remaining);
  if (amount <= 0.001) {
    return GarrisonOutcome(
      state: state,
      ok: false,
      message: 'В гарнизоне нет доступных войск',
    );
  }
  if (regionId == staging) {
    var next = _updateRegion(
      state,
      regionId,
      (current) => current.copyWith(troops: current.troops - amount),
    );
    next = _updateCountry(
      next,
      state.playerCountryId,
      (current) =>
          current.copyWith(armyMovementUsed: current.armyMovementUsed + amount),
    );
    return GarrisonOutcome(
      state: next,
      ok: true,
      message:
          'В резерв возвращено ${amount.toStringAsFixed(1)} тыс. '
          '(регион сбора резерва)',
      instant: true,
    );
  }
  final result = orderArmyMove(
    state,
    countryId: state.playerCountryId,
    sourceRegionId: regionId,
    targetRegionId: staging,
    troops: amount,
    toReserve: true,
  );
  return GarrisonOutcome(
    state: result.state,
    ok: result.ok,
    message: result.message,
    days: _movementDays(result.state, result.movementIds),
  );
}

int _movementDays(WorldState state, List<String> ids) {
  if (ids.isEmpty) return 0;
  for (final movement in state.movements) {
    if (movement.id == ids.first) return movement.remainingDays;
  }
  return 0;
}

RedeployOutcome redeployTroops(
  WorldState state,
  String sourceRegionId,
  String targetRegionId,
  double troops,
) {
  final result = orderArmyMove(
    state,
    countryId: state.playerCountryId,
    sourceRegionId: sourceRegionId,
    targetRegionId: targetRegionId,
    troops: troops,
  );
  return RedeployOutcome(
    state: result.state,
    ok: result.ok,
    message: result.message,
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
    // Для автоматического выбора источника предпочитаем закреплённые
    // регионы: свежая оккупация не годится как база для нового броска.
    if (neighbor.isOccupied && !neighbor.isConsolidated) continue;
    if (best == null || neighbor.troops > best.troops) {
      best = neighbor;
    }
  }
  return best;
}

/// Вклад состава армии в наступательную или оборонительную мощь.
double armyCompositionBonus(CountryState? country, {required bool attack}) {
  final composition = country?.armyComposition ?? const {};
  if (composition.isEmpty) return 1.0;
  double value(String key) => composition[key] ?? 0;
  if (attack) {
    return 1 +
        value('armor') * 0.25 +
        value('air') * 0.20 +
        value('artillery') * 0.10 +
        value('navy') * 0.05;
  }
  return 1 +
      value('infantry') * 0.08 +
      value('artillery') * 0.18 +
      value('air') * 0.15 +
      value('armor') * 0.10;
}

BattleEstimate battleEstimate(
  WorldState state,
  War war,
  String regionId, {
  String? sourceRegionId,
  double? troops,
  String frontId = '',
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

  if (war.lastBattleDay == state.day) {
    return BattleEstimate(
      regionId: region.id,
      regionName: region.name,
      attackPower: 0,
      defensePower: 0,
      winChance: 0,
      cost: 0,
      canAttack: false,
      reason: 'Бой в этой войне уже был сегодня',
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

  final committed = (troops ?? source.troops)
      .clamp(0.0, source.troops)
      .toDouble();
  final attackSupply = warSupplyFor(state, war, attacker.id);
  final attackMorale = warMoraleFor(state, war, attacker.id);
  final attackStability = 0.8 + attacker.stability / 250;
  final attackTech = 1 + attacker.tech * 0.03;
  final attackSupplyFactor = 0.70 + attackSupply / 100 * 0.30;
  final attackMoraleFactor = 0.75 + attackMorale / 100 * 0.25;
  final attackLine = supplyLineFactor(state, attacker.id, source);
  final attackComposition = armyCompositionBonus(attacker, attack: true);
  final attackPower =
      math.max(0.1, committed) *
      attackStability *
      attackTech *
      attackSupplyFactor *
      attackMoraleFactor *
      attackLine *
      attackComposition;
  final defenderSide = war.sideOf(region.controllerId);
  final allyBonus = 1 + 0.03 * math.max(0, defenderSide.length - 1);
  final defenseSupply = warSupplyFor(state, war, defender.id);
  final defenseMorale = warMoraleFor(state, war, defender.id);
  final defenseStability = 0.8 + defender.stability / 250;
  final defenseTech = 1 + defender.tech * 0.03;
  final defenseFort = 1 + region.fortification * fortificationBonus;
  final defenseTerrain = 1 + region.terrain.defenseBonus;
  final defenseDevelopment = 1 + region.development / 100 * 0.05;
  final defenseSupplyFactor = 0.70 + defenseSupply / 100 * 0.30;
  final defenseMoraleFactor = 0.75 + defenseMorale / 100 * 0.25;
  final defenseLine = supplyLineFactor(state, defender.id, region);
  final defenseInstitution = 1 + institutionDefenseBonus(state, defender.id);
  final defenseComposition = armyCompositionBonus(defender, attack: false);
  final defenseDestruction =
      1 - (region.destruction / 100).clamp(0.0, 1.0) * 0.3;
  final defensePower =
      math.max(0.5, region.troops) *
      defenseStability *
      defenseTech *
      defenseFort *
      defenseTerrain *
      defenseDevelopment *
      defenseSupplyFactor *
      defenseMoraleFactor *
      defenseLine *
      defenseInstitution *
      defenseDestruction *
      1.1 *
      defenseComposition *
      allyBonus;

  final threshold = defensePower * 1.2;
  final ratio = threshold <= 0 ? 2.0 : attackPower / threshold;
  final winChance = (battleWinProbability(ratio) * 100)
      .clamp(0, 100)
      .round();
  final likelyWin = winChance >= 50;
  final attackerLossEstimate = committed * (likelyWin ? 0.055 : 0.14);
  final defenderLossEstimate = region.troops * (likelyWin ? 0.14 : 0.055);

  final cost = math.max(0.01, attacker.gdp * 0.0005);
  String? reason;
  if (source.troops <= 0) {
    reason = 'В выбранной области нет войск';
  } else if (war.lastBattleDay == state.day) {
    reason = 'Бой в этой войне уже был сегодня';
  } else if (committed <= 0.01) {
    reason = 'Выберите, сколько войск отправить в атаку';
  } else if (source.isOccupied && !source.isConsolidated) {
    reason = 'Регион ещё не закреплён: сначала восстановите контроль';
  } else if (attacker.treasury < cost) {
    reason = 'В казне недостаточно средств';
  }

  return BattleEstimate(
    regionId: region.id,
    regionName: region.name,
    sourceRegionId: source.id,
    attackerTroops: committed,
    defenderTroops: region.troops,
    attackerLossEstimate: attackerLossEstimate,
    defenderLossEstimate: defenderLossEstimate,
    attackPower: attackPower,
    defensePower: defensePower,
    winChance: winChance,
    cost: cost,
    canAttack: reason == null,
    reason: reason,
    attackFactors: [
      BattleFactor('Численность', 1),
      BattleFactor('Стабильность', attackStability),
      BattleFactor('Технологии', attackTech),
      BattleFactor('Снабжение', attackSupplyFactor),
      BattleFactor('Мораль', attackMoraleFactor),
      BattleFactor('Линия снабжения', attackLine),
      BattleFactor('Состав армии', attackComposition),
    ],
    defenseFactors: [
      BattleFactor('Численность', 1),
      BattleFactor('Стабильность', defenseStability),
      BattleFactor('Технологии', defenseTech),
      BattleFactor('Укрепления', defenseFort),
      BattleFactor('Рельеф', defenseTerrain),
      BattleFactor('Развитие', defenseDevelopment),
      BattleFactor('Снабжение', defenseSupplyFactor),
      BattleFactor('Мораль', defenseMoraleFactor),
      BattleFactor('Линия снабжения', defenseLine),
      BattleFactor('Институты', defenseInstitution),
      BattleFactor('Состав армии', defenseComposition),
      if (allyBonus > 1) BattleFactor('Союзники', allyBonus),
    ],
  );
}

WarOutcome attackRegion(
  WorldState state,
  String warId,
  String regionId, {
  String? sourceRegionId,
  double? troops,
  String frontId = '',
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
  if (war.lastBattleDay == state.day) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Бой в этой войне уже был сегодня',
      warId: warId,
    );
  }

  final estimate = battleEstimate(
    state,
    war,
    regionId,
    sourceRegionId: sourceRegionId,
    troops: troops,
    frontId: frontId,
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

  final committed = estimate.attackerTroops;
  final remainingAtSource = math.max(0.0, source.troops - committed);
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
  final capture = capturePowsAfterBattle(
    next,
    war: warById(next, warId)!,
    region: region,
    attacker: attacker,
    defender: defender,
    attackerWon: success,
    loserLosses: success ? defenderCommitted : attackerLoss,
    day: state.day,
  );
  next = capture.state;
  final attackerPrisoners = success ? capture.count : 0.0;
  final defenderPrisoners = success ? 0.0 : capture.count;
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
    attackerPrisonersTaken: attackerPrisoners,
    defenderPrisonersTaken: defenderPrisoners,
  );

  next = _updateRegion(
    next,
    source.id,
    (current) => current.copyWith(
      troops: success
          ? remainingAtSource
          : remainingAtSource + attackerSurvivors,
    ),
  );

  if (success) {
    next = _updateRegion(
      next,
      regionId,
      (current) => current.copyWith(
        occupierId: attacker.id,
        troops: attackerSurvivors,
        unrest: math.min(100.0, current.unrest + 10),
        control: 35,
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

/// Доли вклада участников одной стороны войны. Сумма — 1.
Map<String, double> _sideContributionShares(
  WorldState state,
  War war,
  String sideLeaderId,
) {
  final side = war.sideOf(sideLeaderId);
  if (side.isEmpty) return const {};
  final isAttacker = war.isAttackerSide(sideLeaderId);
  final values = <String, double>{for (final id in side) id: 0.0};
  for (final battle in war.battles) {
    final battleAttacker = war.isAttackerSide(battle.attackerId);
    final sameSide = battleAttacker == isAttacker;
    final actor = sameSide ? battle.attackerId : battle.defenderId;
    if (!values.containsKey(actor)) continue;
    values[actor] =
        values[actor]! +
        (sameSide ? battle.defenderLoss : battle.attackerLoss) +
        (sameSide == battle.success ? 1 : 0);
  }
  final total = values.values.fold<double>(0, (sum, value) => sum + value);
  if (total <= 0) {
    return {for (final id in side) id: 1 / side.length};
  }
  return {for (final entry in values.entries) entry.key: entry.value / total};
}

///
/// Источник выбирается среди закреплённых регионов фронта, а не среди всех
/// войск страны. Это тот же бой, что и ручная атака, но с ограничением
/// оперативного темпа фронта.
WarOutcome attackFromFront(
  WorldState state,
  String frontId,
  String targetRegionId, {
  double? troops,
}) {
  final front = frontById(state, frontId);
  if (front == null) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Фронт не найден',
    );
  }
  if (front.countryId != state.playerCountryId) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Это не ваш фронт',
    );
  }
  if (front.warId.isEmpty) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Фронт не привязан к войне',
    );
  }
  if (front.lastOperationDay == state.day) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Фронт уже действовал сегодня',
      warId: front.warId,
    );
  }
  final target = state.regions[targetRegionId];
  if (target == null) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'Цель не найдена',
    );
  }

  final source = frontSourceForTarget(state, front, targetRegionId);
  if (source == null) {
    return WarOutcome(
      state: state,
      ok: false,
      accepted: false,
      message: 'В регионах фронта нет закреплённых войск у этой цели',
      warId: front.warId,
    );
  }

  final result = attackRegion(
    state,
    front.warId,
    targetRegionId,
    sourceRegionId: source.id,
    troops: troops,
    frontId: front.id,
  );
  if (!result.ok) return result;

  final captured =
      result.state.regions[targetRegionId]?.controllerId == front.countryId;
  final fronts = <Front>[
    for (final item in result.state.fronts)
      if (item.id == front.id)
        item.copyWith(
          lastOperationDay: state.day,
          objectiveRegionId: captured ? targetRegionId : item.objectiveRegionId,
        )
      else
        item,
  ];
  return WarOutcome(
    state: result.state.copyWith(fronts: fronts),
    ok: result.ok,
    accepted: result.accepted,
    message: result.message,
    warId: result.warId,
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
  var capitalBonus = 0.0;

  for (final region in state.regions.values) {
    if (enemy.contains(region.ownerId)) {
      enemyGdp += region.gdp;
      enemyPop += region.population;
      if (friendly.contains(region.controllerId)) {
        // Свежая оккупация даёт только часть счёта: регион ещё не закреплён.
        final weight = (region.control / 100).clamp(0.0, 1.0);
        enemyOccupiedGdp += region.gdp * weight;
        enemyOccupiedPop += region.population * weight;
        if (region.isCapital) capitalBonus += 18 * weight;
        if (region.isPort) capitalBonus += 3 * weight;
      }
    } else if (friendly.contains(region.ownerId)) {
      ownGdp += region.gdp;
      if (enemy.contains(region.controllerId)) {
        final weight = (region.control / 100).clamp(0.0, 1.0);
        ownOccupiedGdp += region.gdp * weight;
        if (region.isCapital) capitalBonus -= 22 * weight;
        if (region.isPort) capitalBonus -= 4 * weight;
      }
    }
  }

  final gdpShare = enemyGdp > 0 ? enemyOccupiedGdp / enemyGdp : 0.0;
  final popShare = enemyPop > 0 ? enemyOccupiedPop / enemyPop : 0.0;
  final ownLoss = ownGdp > 0 ? ownOccupiedGdp / ownGdp : 0.0;
  final victories = war.isAttackerSide(countryId)
      ? war.attackerVictories - war.defenderVictories
      : war.defenderVictories - war.attackerVictories;

  final score =
      gdpShare * 50 +
      popShare * 25 +
      victories * 3 -
      ownLoss * 60 +
      capitalBonus;
  return score.round().clamp(-100, 100);
}

/// Насколько страна продвинулась к своей цели войны, 0–100.
/// Усталость страны от войны: 0 — свежие силы, 1 — полное истощение.
double warExhaustion(WorldState state, War war, String countryId) {
  if (!war.involves(countryId)) return 0;
  final country = state.countries[countryId];
  if (country == null) return 0;
  final days = math.max(0, state.day - war.startDay);
  final byTime = (days / 180).clamp(0.0, 1.0);
  final byStability = ((50 - country.stability) / 100).clamp(0.0, 0.5);
  final byUnrest = (_averageUnrest(state, countryId) / 100 * 0.2).clamp(
    0.0,
    0.2,
  );
  return (byTime * 0.65 + byStability + byUnrest).clamp(0.0, 1.0);
}

double _averageUnrest(WorldState state, String countryId) {
  var total = 0.0;
  var count = 0;
  for (final region in state.regions.values) {
    if (region.ownerId != countryId) continue;
    total += region.unrest;
    count += 1;
  }
  return count == 0 ? 0 : total / count;
}

/// Множитель снабжения конкретного региона.
///
/// Снабжение идёт по контролируемой территории от столицы или порта, а не
/// по прямой. Если путь перерезан, регион получает штраф, а не «телепорт»
/// довольствия через фронт.
double supplyLineFactor(
  WorldState state,
  String countryId,
  RegionState region,
) {
  final country = state.countries[countryId];
  if (country == null) return 1.0;
  final startIds = <String>[];
  final capital = state.regions[country.capitalRegionId];
  if (capital != null && capital.controllerId == countryId) {
    startIds.add(capital.id);
  }
  for (final port in countryPorts(state, countryId)) {
    if (!startIds.contains(port.id)) startIds.add(port.id);
  }
  if (startIds.contains(region.id)) return 1.0;

  final hops = _supplyHops(state, countryId, startIds, region.id);
  if (hops != null) {
    final penalty = (hops * 0.025).clamp(0.0, 0.35);
    return (1 - penalty).clamp(0.65, 1.0);
  }

  // Узлы снабжения есть, а пути по своей территории нет: регион отрезан.
  if (startIds.isNotEmpty) return 0.70;

  // Фолбэк для синтетических миров без столицы и портов.
  var best = 1.0;
  if (capital != null && capital.controllerId == countryId) {
    best = math.min(best, regionDistance(capital, region));
  }
  for (final port in countryPorts(state, countryId)) {
    best = math.min(best, regionDistance(port, region));
  }
  final penalty = (best * 0.9).clamp(0.0, 0.35);
  return (1 - penalty).clamp(0.65, 1.0);
}

/// Сколько шагов по контролируемой территории от ближайшего узла снабжения.
int? _supplyHops(
  WorldState state,
  String countryId,
  List<String> startIds,
  String targetId,
) {
  if (startIds.isEmpty) return null;
  final visited = <String>{};
  final queue = <String>[];
  for (final id in startIds) {
    if (visited.add(id)) queue.add(id);
  }
  var depth = 0;
  var index = 0;
  while (index < queue.length) {
    final levelEnd = queue.length;
    while (index < levelEnd) {
      final currentId = queue[index];
      index += 1;
      if (currentId == targetId) return depth;
      final current = state.regions[currentId];
      if (current == null) continue;
      for (final neighborId in current.neighbors) {
        if (!visited.add(neighborId)) continue;
        final neighbor = state.regions[neighborId];
        if (neighbor == null || neighbor.controllerId != countryId) continue;
        // Только закреплённые регионы годятся как транзит снабжения.
        if (neighbor.ownerId != countryId && !neighbor.isConsolidated) {
          continue;
        }
        queue.add(neighborId);
      }
    }
    depth += 1;
    if (depth > 80) break;
  }
  return null;
}

/// Снабжение стороны войны: 0–100.
///
/// Это не отдельный склад, а агрегат: длительность войны, долг, блокада,
/// снабжение ресурсами и число параллельных конфликтов.
double warSupplyFor(WorldState state, War war, String countryId) {
  final country = state.countries[countryId];
  if (country == null || !war.involves(countryId)) return 0;
  final days = math.max(0, state.day - war.startDay);
  var supply = 88.0 - days * 0.06;
  final wars = state.wars.where((item) => item.involves(countryId)).length;
  supply -= math.max(0, wars - 1) * 7;
  supply -= country.debtRatio * 8;
  supply += (country.treasury / math.max(1, country.gdp * 0.02)).clamp(0, 8);
  supply += (resourceSecurity(state, countryId) - 0.7) * 24;
  // Военный бюджет влияет на снабжение: сытые и оснащённые войска
  // держатся лучше, а недофинансированная армия теряет тыл.
  supply +=
      ((country.militaryShare - 0.02) / 0.02).clamp(-1.0, 2.0) * 6;
  final blockade = blockadeAgainst(state, countryId);
  if (blockade != null) supply -= blockade.pressure * 28;
  final capitalId = country.capitalRegionId;
  if (capitalId.isNotEmpty) {
    final capital = state.regions[capitalId];
    if (capital != null &&
        capital.ownerId == countryId &&
        capital.controllerId != countryId) {
      supply -= 18;
    }
  }
  if (!isLandlockedCountry(state, countryId) &&
      !countryHasPort(state, countryId)) {
    supply -= 12;
  }
  return supply.clamp(5.0, 100.0).toDouble();
}

/// Мораль стороны войны: 0–100.
double warMoraleFor(WorldState state, War war, String countryId) {
  final country = state.countries[countryId];
  if (country == null || !war.involves(countryId)) return 0;
  final score = warScoreFor(state, war, countryId);
  final exhaustion = warExhaustion(state, war, countryId);
  final losses = war.isAttackerSide(countryId)
      ? war.attackerLosses
      : war.defenderLosses;
  final lossPressure = (losses / math.max(1.0, country.army) * 35).clamp(
    0.0,
    25.0,
  );
  var morale =
      45 +
      country.stability * 0.35 +
      country.legitimacy * 0.15 +
      score * 0.18 -
      exhaustion * 28 -
      lossPressure;
  if (country.mobilization == MobilizationLevel.full) morale += 4;
  if (country.mobilization == MobilizationLevel.partial) morale += 2;
  // Военные расходы поднимают боевой дух, скудный бюджет — снижают.
  morale +=
      ((country.militaryShare - 0.02) / 0.02).clamp(-1.0, 2.0) * 3;
  return morale.clamp(5.0, 100.0).toDouble();
}

/// Проверяет, не блокируют ли союзники мирное соглашение.
String? peaceAllyBlock(WorldState state, War war, String countryId) {
  final playerId = countryId;
  final allies = war
      .sideOf(playerId)
      .where((id) => id != playerId)
      .toList(growable: false);
  for (final allyId in allies) {
    final ally = state.countries[allyId];
    if (ally == null ||
        ally.collapsed ||
        !ally.sovereign ||
        !isCountryActive(state, allyId)) {
      continue;
    }
    final exhausted = warExhaustion(state, war, allyId);
    final relation = relationBetween(state, playerId, allyId);
    if (exhausted < 0.45 && (relation < -20 || ally.revanchism > 60)) {
      return '${ally.name} против мира и блокирует переговоры';
    }
  }
  return null;
}

int warGoalProgress(WorldState state, War war, String countryId) {
  final goal = war.goal;
  if (goal == null || !war.involves(countryId)) return 0;
  final enemyLeader = war.opponentLeaderOf(countryId);
  final enemy = state.countries[enemyLeader];
  final base = warScoreFor(state, war, countryId);
  switch (goal.type) {
    case WarGoalType.territory:
      if (goal.regionId.isEmpty) return base.clamp(0, 100);
      final region = state.regions[goal.regionId];
      if (region == null) return base.clamp(0, 100);
      final friendly = war.sideOf(countryId).toSet();
      if (friendly.contains(region.controllerId) && region.isConsolidated) {
        return 100;
      }
      return (base * 0.4).round().clamp(0, 100);
    case WarGoalType.reparations:
      return base.clamp(0, 100);
    case WarGoalType.demilitarization:
      final military = enemy?.militaryShare ?? 0.02;
      final losses = war.isAttackerSide(countryId)
          ? war.defenderLosses
          : war.attackerLosses;
      final armyLossShare = (losses / math.max(1.0, enemy?.army ?? 1.0)).clamp(
        0.0,
        1.0,
      );
      final friendly = war.sideOf(countryId).toSet();
      final capitalId = enemy?.capitalRegionId ?? '';
      final capital = capitalId.isEmpty ? null : state.regions[capitalId];
      final capitalHeld =
          capital != null &&
              friendly.contains(capital.controllerId) &&
              capital.isConsolidated
          ? 1.0
          : 0.0;
      return (base * 0.5 +
              armyLossShare * 30 +
              (military / 0.10 * 12) +
              capitalHeld * 8)
          .round()
          .clamp(0, 100);
    case WarGoalType.regimeChange:
      final stability = enemy?.stability ?? 50;
      return (base * 0.5 + (60 - stability) * 1.5).round().clamp(0, 100);
  }
}

/// Шанс, что противник согласится на обмен пленными.
int powExchangeChance(
  WorldState state,
  War war, {
  required double takeFromEnemy,
  required double giveToEnemy,
}) {
  if (!war.involves(state.playerCountryId)) return 0;
  final playerId = state.playerCountryId;
  final enemyLeader = war.opponentLeaderOf(playerId);
  final ourAvailable = powsHeldBy(state, enemyLeader, origins: {playerId});
  final theirAvailable = powsHeldBy(state, playerId, origins: {enemyLeader});
  final take = takeFromEnemy.clamp(0.0, ourAvailable);
  final give = giveToEnemy.clamp(0.0, theirAvailable);
  if (take <= 0.001 && give <= 0.001) return 0;
  final allForAll =
      (take - ourAvailable).abs() <= 0.01 &&
      (give - theirAvailable).abs() <= 0.01;
  if (allForAll) return 92;
  final score = warScoreFor(state, war, playerId);
  final ratio = give / math.max(take, 0.01);
  return (ratio * 70 + score * 0.2 - 10).clamp(0, 95).round();
}

int peaceAcceptanceChance(WorldState state, War war, PeaceOffer offer) {
  final base = _peaceAcceptanceChanceBase(state, war, offer);
  if (offer == PeaceOffer.capitulate) return base;
  return (base * state.aiDifficulty.peaceFlexibility).clamp(0, 100).round();
}

int _peaceAcceptanceChanceBase(WorldState state, War war, PeaceOffer offer) {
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
  final crisisPressure = (politicalCrisisSeverity(state, enemyLeader) * 0.3)
      .round();
  final ownExhaustion = (warExhaustion(state, war, state.playerCountryId) * 20)
      .round();
  final enemyExhaustion = (warExhaustion(state, war, enemyLeader) * 20).round();
  final enemyDebt = ((state.countries[enemyLeader]?.debtRatio ?? 0) * 10)
      .round()
      .clamp(0, 15);
  final warPressure = enemyExhaustion + enemyDebt - ownExhaustion;
  switch (offer) {
    case PeaceOffer.whitePeace:
      // Белый мир — не кнопка «выйти из войны бесплатно»: истощение,
      // потери и перевес должны заметно влиять на согласие.
      if (score >= 30) return 100;
      if (score >= -15) {
        return (45 + ownExhaustion + enemyExhaustion).clamp(0, 80).round();
      }
      return (55 + score + enemyExhaustion).clamp(0, 85).round();
    case PeaceOffer.capitulate:
      return 100;
    case PeaceOffer.reparations:
      if (score <= 0) return 0;
      return (20 + score + pressure + crisisPressure + warPressure)
          .clamp(0, 95)
          .round();
    case PeaceOffer.annexOccupied:
      if (score < 50) return 0;
      return (20 + (score - 50) * 1.4 + pressure + crisisPressure + warPressure)
          .clamp(0, 90)
          .round();
    case PeaceOffer.regionExchange:
      if (score <= 0) return 0;
      return (20 + score * 0.7 + pressure + crisisPressure + warPressure)
          .clamp(0, 90)
          .round();
    case PeaceOffer.prisonerExchange:
      return powExchangeChance(
        state,
        war,
        takeFromEnemy: powsHeldBy(
          state,
          enemyLeader,
          origins: {state.playerCountryId},
        ),
        giveToEnemy: powsHeldBy(
          state,
          state.playerCountryId,
          origins: {enemyLeader},
        ),
      );
    case PeaceOffer.demilitarization:
      if (score <= 20) return 0;
      return (20 + score * 0.6 + pressure + crisisPressure + warPressure)
          .clamp(0, 95)
          .round();
    case PeaceOffer.regimeChange:
      if (score < 55) return 0;
      return (10 + (score - 55) * 1.2 + pressure + crisisPressure + warPressure)
          .clamp(0, 85)
          .round();
  }
}

/// Оценка региона при территориальном торге.
///
/// [readiness] показывает, насколько охотно удерживающая сторона готова
/// уступить регион: 0 — не отдаст, 1 — отдаст почти сразу. Значение не
/// равно ВВП: оккупированный регион, который противник не надеется вернуть,
/// стоит для него дёшево, а неоккупированный тыл — дорого.
class RegionTradeAssessment {
  const RegionTradeAssessment({
    required this.regionId,
    required this.baseValue,
    required this.value,
    required this.readiness,
    required this.retakeProspect,
    required this.occupiedByClaimant,
    required this.consolidated,
    required this.redLine,
    required this.reason,
  });

  final String regionId;
  final double baseValue;

  /// Сколько регион стоит для уступающей стороны в очках сделки.
  final double value;

  /// 0..1, готовность уступить.
  final double readiness;

  /// 0..1, способность удерживающей стороны вернуть регион силой.
  final double retakeProspect;

  /// Регион уже контролируется той стороной, которая его требует.
  final bool occupiedByClaimant;

  /// Контроль удерживающей стороны закреплён (>= 60).
  final bool consolidated;

  /// Столица или регион, дающий более 35 % ВВП: красная линия.
  final bool redLine;

  /// Короткое объяснение для интерфейса и факторов решения ИИ.
  final String reason;
}

/// Базовая ценность региона без учёта того, кто его контролирует.
double regionTradeBaseValue(RegionState region) {
  var value =
      region.gdp * 1.4 + region.population * 2.5 + region.development * 0.30;
  if (region.isCapital) value += 90;
  if (region.isPort) value += 30;
  if (region.isCoastal) value += 6;
  if (region.resource != null) value += 40;
  value += region.terrain.defenseBonus * 40;
  value += region.separatism * 0.15;
  value -= region.unrest * 0.12;
  value -= region.destruction * 0.18;
  return math.max(10.0, value);
}

/// Насколько реально удерживающая сторона может вернуть регион силой.
///
/// Учитывает соотношение армий, военный счёт, истощение и наличие своих
/// войск в соседних регионах. Именно этот показатель превращает
/// «оккупирован вами» в «отдаст легко» или «будет держаться».
double regionRetakeProspect(
  WorldState state, {
  required String regionId,
  required String giverId,
  required String claimantId,
  String warId = '',
}) {
  final region = state.regions[regionId];
  final giver = state.countries[giverId];
  if (region == null || giver == null) return 0;
  final claimant = state.countries[claimantId];
  final giverArmy = math.max(0.1, giver.army);
  final claimantArmy = math.max(0.1, claimant?.army ?? 0.1);
  final armyRatio = giverArmy / (giverArmy + claimantArmy);

  final war = warId.isEmpty ? null : warById(state, warId);
  var warScore = 0.0;
  var exhaustion = 0.0;
  if (war != null && war.involves(giverId)) {
    warScore = (warScoreFor(state, war, giverId) / 100).clamp(-1.0, 1.0);
    exhaustion = warExhaustion(state, war, giverId).clamp(0.0, 1.0);
  }

  var adjacentFriendly = 0.0;
  for (final neighborId in region.neighbors) {
    final neighbor = state.regions[neighborId];
    if (neighbor == null || neighbor.controllerId != giverId) continue;
    final share = (neighbor.troops / giverArmy).clamp(0.0, 1.0);
    if (share > adjacentFriendly) adjacentFriendly = share;
  }

  return (0.08 +
          armyRatio * 0.52 +
          math.max(0.0, warScore) * 0.22 +
          adjacentFriendly * 0.22 -
          exhaustion * 0.34)
      .clamp(0.0, 1.0);
}

/// Оценивает регион глазами стороны, которая его уступает.
///
/// [giverId] — тот, кто отдаёт, [claimantId] — тот, кто требует.
/// [warId] необязателен: без войны учитываются только армии.
RegionTradeAssessment assessRegionConcession(
  WorldState state, {
  required String regionId,
  required String giverId,
  required String claimantId,
  String warId = '',
}) {
  final region = state.regions[regionId];
  final giver = state.countries[giverId];
  if (region == null || giver == null) {
    return const RegionTradeAssessment(
      regionId: '',
      baseValue: 0,
      value: 0,
      readiness: 0,
      retakeProspect: 0,
      occupiedByClaimant: false,
      consolidated: false,
      redLine: false,
      reason: 'регион недоступен',
    );
  }
  final claimant = state.countries[claimantId];
  final giverArmy = math.max(0.1, giver.army);
  final claimantArmy = math.max(0.1, claimant?.army ?? 0.1);
  final armyRatio = giverArmy / (giverArmy + claimantArmy);
  final control = (region.control / 100).clamp(0.0, 1.0);
  final base = regionTradeBaseValue(region);
  final retake = regionRetakeProspect(
    state,
    regionId: regionId,
    giverId: giverId,
    claimantId: claimantId,
    warId: warId,
  );
  final war = warId.isEmpty ? null : warById(state, warId);
  final exhaustion = war == null || !war.involves(giverId)
      ? 0.0
      : warExhaustion(state, war, giverId).clamp(0.0, 1.0);

  final claimantSide = war == null
      ? <String>{claimantId}
      : war.sideOf(claimantId).toSet();
  final claimantControls = claimantSide.contains(region.controllerId);
  final giverControls = region.controllerId == giverId;
  final occupiedByClaimant = claimantControls && !giverControls;

  final totalGdp = state.regions.values
      .where((item) => item.ownerId == giverId)
      .fold<double>(0, (sum, item) => sum + item.gdp);
  final isKeyRegion = totalGdp > 0 && region.gdp / totalGdp >= 0.35;
  final redLine =
      region.isCapital || giver.capitalRegionId == region.id || isKeyRegion;

  double value;
  double readiness;
  String reason;

  if (occupiedByClaimant) {
    // Регион уже под нашими войсками. Цена зависит от шанса отвоевать:
    // чем меньше шансов, тем дешевле противник уступает формальность.
    value = base * (0.20 + retake * 0.80) * (0.80 + control * 0.20);
    readiness = (0.25 + (1 - retake) * 0.65 + control * 0.10).clamp(0.0, 1.0);
    value *= (1 - readiness * 0.70).clamp(0.30, 1.0);
    if (retake < 0.30) {
      reason = 'занят вами; отвоевать почти нечем';
    } else if (retake < 0.55) {
      reason = 'занят вами; шанс вернуть невелик';
    } else {
      reason = 'занят вами; противник ещё надеется вернуть';
    }
  } else if (giverControls) {
    // Наших войск там нет: уступать тыл всегда тяжелее.
    final weakness = (1 - armyRatio).clamp(0.0, 1.0);
    final core = region.isCapital ? 2.2 : 1.0;
    value = base * (1.25 + armyRatio * 0.65) * core;
    value *= (1 - weakness * 0.20).clamp(0.65, 1.0);
    value *= (1 - exhaustion * 0.20).clamp(0.55, 1.0);
    readiness = (0.03 + weakness * weakness * 0.55 - exhaustion * 0.15).clamp(
      0.0,
      0.55,
    );
    reason = 'ваших войск там нет; противник удерживает';
  } else {
    value = base * 1.10;
    readiness = 0.10;
    reason = 'контроль третьей стороны';
  }

  if (redLine) {
    readiness = 0;
    reason = region.isCapital || giver.capitalRegionId == region.id
        ? 'красная линия: столица не предмет торга'
        : 'красная линия: ключевой регион';
    value *= 1.35;
  }

  return RegionTradeAssessment(
    regionId: region.id,
    baseValue: base,
    value: value,
    readiness: readiness,
    retakeProspect: retake,
    occupiedByClaimant: occupiedByClaimant,
    consolidated: region.isConsolidated,
    redLine: redLine,
    reason: reason,
  );
}

/// Шанс, что ИИ примет обмен регионами.
///
/// В отличие от старой формулы «ВВП против ВВП», здесь учитывается, где
/// стоят войска, закреплён ли контроль, сколько осталось армии и насколько
/// противник истощён.
int regionExchangeAcceptanceChance(
  WorldState state,
  War war, {
  required Iterable<String> demandIds,
  required Iterable<String> giveIds,
}) {
  if (!war.involves(state.playerCountryId)) return 0;
  final playerId = state.playerCountryId;
  final enemyLeader = war.opponentLeaderOf(playerId);
  final demand = demandIds.toSet();
  final give = giveIds.toSet();
  if (demand.isEmpty && give.isEmpty) return 0;

  var demandValue = 0.0;
  var demandReadiness = 0.0;
  var demandCount = 0;
  var redLine = false;
  for (final id in demand) {
    final assessment = assessRegionConcession(
      state,
      regionId: id,
      giverId: enemyLeader,
      claimantId: playerId,
      warId: war.id,
    );
    demandValue += assessment.value;
    demandReadiness += assessment.readiness;
    redLine = redLine || assessment.redLine;
    demandCount += 1;
  }
  if (demandCount == 0 && give.isEmpty) return 0;
  if (demandCount > 0) demandReadiness /= demandCount;

  var giveValue = 0.0;
  for (final id in give) {
    final assessment = assessRegionConcession(
      state,
      regionId: id,
      giverId: playerId,
      claimantId: enemyLeader,
      warId: war.id,
    );
    giveValue += assessment.value;
  }

  // Без территориальных требований ИИ почти всегда согласен на мир.
  if (demandCount == 0) return giveValue > 0 ? 95 : 60;

  final score = warScoreFor(state, war, playerId);
  final enemyExhaustion = warExhaustion(state, war, enemyLeader);
  final ownExhaustion = warExhaustion(state, war, playerId);
  final compensation = demandValue <= 0
      ? 1.0
      : (giveValue / demandValue).clamp(0.0, 1.5);

  final chance =
      22 +
      score * 0.42 +
      demandReadiness * 58 +
      compensation * 34 +
      enemyExhaustion * 22 -
      ownExhaustion * 16 -
      (redLine ? 100 : 0);
  return chance.clamp(0, 95).round();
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
        ? region.copyWith(occupierId: '', troops: 0, control: 100)
        : region;
  }
  return state.copyWith(regions: regions);
}

WorldState _removeWar(WorldState state, War war) {
  return state.copyWith(
    wars: state.wars.where((item) => item.id != war.id).toList(growable: false),
  );
}

WorldState _separatePeacePenalty(WorldState state, War war) {
  WarCouncil? council;
  for (final item in state.warCouncils) {
    if (item.warId == war.id) {
      council = item;
      break;
    }
  }
  if (council == null || council.members.length <= 1) return state;
  final yes = council.peaceVotes.values.where((value) => value).length;
  final approved = yes >= (council.members.length / 2).ceil();
  if (approved) return state;
  var next = state;
  final playerId = state.playerCountryId;
  for (final member in council.members) {
    if (member == playerId) continue;
    final key = relationKey(playerId, member);
    final relation = (relationBetween(next, playerId, member) - 12).clamp(
      -100,
      100,
    );
    next = next.copyWith(relations: {...next.relations, key: relation});
    next = adjustTrust(next, member, playerId, -6);
    next = adjustGrudge(next, member, playerId, 8);
    if (relation < -25) {
      next = breakAllianceBetween(next, playerId, member);
    }
  }
  return next.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Сепаратный мир',
        body:
            '${_countryName(state, playerId)} заключила мир без согласия '
            'военного совета. Союзники недовольны.',
        type: 'diplomacy',
        importance: NewsImportance.major,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
}

WorldState _endWar(
  WorldState state,
  War war, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.major,
}) {
  var next = state;
  if (war.involves(state.playerCountryId)) {
    next = _separatePeacePenalty(next, war);
  }
  if (war.involves(state.playerCountryId)) {
    final score = warScoreFor(state, war, state.playerCountryId);
    final delta = score >= 20
        ? 1.0
        : score <= -20
        ? -1.0
        : 0.0;
    if (delta != 0) {
      next = _updateCountry(
        next,
        state.playerCountryId,
        (country) => country.copyWith(
          legitimacy: (country.legitimacy + delta * 6).clamp(0.0, 100.0),
          eliteSupport: (country.eliteSupport + delta * 5).clamp(0.0, 100.0),
          stability: (country.stability + delta * 2).clamp(0.0, 100.0),
        ),
      );
    }
  }
  if (war.involves(state.playerCountryId)) {
    final opponent = war.opponentLeaderOf(state.playerCountryId);
    final score = warScoreFor(state, war, state.playerCountryId);
    if (score >= 20) {
      next = rememberWarEnd(next, state.playerCountryId, opponent);
    } else if (score <= -20) {
      next = rememberWarEnd(next, opponent, state.playerCountryId);
    }
  }
  next = _restoreOccupations(next, war);
  // После мира стороны возвращают всех пленных друг другу: содержание
  // лагерей не должно продолжаться после окончания войны.
  final attackerSide = war.sideOf(war.attackerId).toSet();
  final defenderSide = war.sideOf(war.defenderId).toSet();
  for (final a in attackerSide) {
    for (final b in defenderSide) {
      if (a == b) continue;
      final heldByB = powsHeldBy(next, b, origins: {a});
      final heldByA = powsHeldBy(next, a, origins: {b});
      if (heldByB > 0.001 || heldByA > 0.001) {
        next = exchangePows(
          next,
          aId: a,
          bId: b,
          aReceivesFromB: heldByB,
          bReceivesFromA: heldByA,
        );
      }
    }
  }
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
      revanchism: (oldOwner.revanchism + 8).clamp(0.0, 100.0),
    );
  }
  countries[newOwnerId] = newOwner.copyWith(
    gdp: newOwner.gdp + region.gdp,
    population: newOwner.population + region.population,
    manpower: newOwner.manpower + region.population * 0.005,
  );

  final regions = <String, RegionState>{...state.regions};
  final transferred = region.copyWith(
    ownerId: newOwnerId,
    occupierId: '',
    // Гарнизон остаётся только у того, кто и так контролирует регион.
    // Иначе после передачи региона у нового владельца появлялись бы
    // «бесплатные» войска, не входящие в его армию.
    troops: region.controllerId == newOwnerId ? region.troops : 0,
    unrest: math.min(100.0, region.unrest + 10),
    control: 100,
  );
  regions[region.id] = transferred;

  // Потеря столицы: прежний владелец назначает новую столицу среди
  // оставшихся регионов, а переданный регион перестаёт быть столицей.
  if (region.isCapital || oldOwner?.capitalRegionId == region.id) {
    regions[region.id] = transferred.copyWith(isCapital: false);
    if (oldOwner != null) {
      final remaining =
          state.regions.values
              .where(
                (item) => item.ownerId == oldOwner.id && item.id != region.id,
              )
              .toList(growable: false)
            ..sort(
              (a, b) => (b.gdp * b.population).compareTo(a.gdp * a.population),
            );
      if (remaining.isEmpty) {
        countries[oldOwner.id] = countries[oldOwner.id]!.copyWith(
          capitalRegionId: '',
        );
      } else {
        final newCapital = remaining.first;
        countries[oldOwner.id] = countries[oldOwner.id]!.copyWith(
          capitalRegionId: newCapital.id,
        );
        regions[newCapital.id] = regions[newCapital.id]!.copyWith(
          isCapital: true,
        );
      }
    }
  }
  if (newOwner.capitalRegionId.isEmpty) {
    countries[newOwnerId] = countries[newOwnerId]!.copyWith(
      capitalRegionId: region.id,
    );
    regions[region.id] = regions[region.id]!.copyWith(isCapital: true);
  }

  return state.copyWith(countries: countries, regions: regions);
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

PeaceOutcome proposePeace(
  WorldState state,
  String warId,
  PeaceOffer offer, {
  List<String>? selectedRegionIds,
  List<String>? giveRegionIds,
  double? powFromEnemy,
  double? powFromUs,
}) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) {
    return _peaceFailure(state, 'Война не найдена');
  }
  final allyBlock = peaceAllyBlock(state, war, state.playerCountryId);
  if (allyBlock != null) {
    return _peaceFailure(state, allyBlock);
  }

  final score = warScoreFor(state, war, state.playerCountryId);
  final enemyLeader = war.opponentLeaderOf(state.playerCountryId);

  if (offer == PeaceOffer.prisonerExchange) {
    final ourAvailable = powsHeldBy(
      state,
      enemyLeader,
      origins: {state.playerCountryId},
    );
    final theirAvailable = powsHeldBy(
      state,
      state.playerCountryId,
      origins: {enemyLeader},
    );
    final take = (powFromEnemy ?? 0).clamp(0.0, ourAvailable);
    final give = (powFromUs ?? 0).clamp(0.0, theirAvailable);
    if (take <= 0.001 && give <= 0.001) {
      return _peaceFailure(state, 'Не выбрано количество пленных для обмена');
    }
    final chance = powExchangeChance(
      state,
      war,
      takeFromEnemy: take,
      giveToEnemy: give,
    );
    final accepted =
        chance >= 100 ||
        random01(state.seed, state.day, 'pow-exchange|${war.id}|$take|$give') <
            chance / 100;
    if (!accepted) {
      final next = _withNews(
        state,
        title: 'Обмен пленными отклонён',
        body:
            '${_countryName(state, enemyLeader)} отклонила обмен '
            '${take.toStringAsFixed(1)} на ${give.toStringAsFixed(1)} тыс.',
      );
      return _peaceSuccess(
        next,
        '${_countryName(next, enemyLeader)} отклонила обмен '
        '(шанс был $chance%).',
        accepted: false,
      );
    }
    var next = exchangePows(
      state,
      aId: state.playerCountryId,
      bId: enemyLeader,
      aReceivesFromB: take,
      bReceivesFromA: give,
    );
    next = _withNews(
      next,
      title: 'Обмен пленными',
      body:
          '${_countryName(next, state.playerCountryId)} и '
          '${_countryName(next, enemyLeader)} обменялись пленными: '
          '${take.toStringAsFixed(1)} на ${give.toStringAsFixed(1)} тыс.',
      importance: NewsImportance.major,
    );
    return _peaceSuccess(
      next,
      'Обмен пленными состоялся: возвращено '
      '${take.toStringAsFixed(1)} наших и ${give.toStringAsFixed(1)} их.',
    );
  }

  if (offer == PeaceOffer.whitePeace) {
    final chance = peaceAcceptanceChance(state, war, offer);
    final accepted =
        chance >= 100 ||
        random01(state.seed, state.day, 'peace|${war.id}|white|$score') <
            chance / 100;
    if (!accepted) {
      return _peaceSuccess(
        state,
        '${_countryName(state, enemyLeader)} отклонила белый мир: '
        'военный счёт $score (шанс был $chance%).',
        accepted: false,
      );
    }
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
    var playerShare = available;
    final allies = war
        .sideOf(state.playerCountryId)
        .where((id) => id != state.playerCountryId)
        .toList(growable: false);
    final shares = _sideContributionShares(state, war, state.playerCountryId);
    var allyTotal = 0.0;
    for (final allyId in allies) {
      final share = available * (shares[allyId] ?? 0);
      if (share <= 0) continue;
      allyTotal += share;
      next = _updateCountry(
        next,
        allyId,
        (country) => country.copyWith(treasury: country.treasury + share),
      );
    }
    playerShare = math.max(0, available - allyTotal);
    next = _updateCountry(
      next,
      state.playerCountryId,
      (country) => country.copyWith(treasury: country.treasury + playerShare),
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

  if (offer == PeaceOffer.regionExchange) {
    if (score <= 0) {
      return _peaceFailure(state, 'Для обмена регионами нужен перевес в войне');
    }
    final available = exchangeableRegions(state, war);
    final availableIds = available.map((region) => region.id).toSet();
    final selected = (selectedRegionIds ?? availableIds.toList())
        .toSet()
        .where(availableIds.contains)
        .toList(growable: false);
    final own = exchangeableOwnRegions(state, war);
    final ownIds = own.map((region) => region.id).toSet();
    final given = (giveRegionIds ?? const <String>[])
        .toSet()
        .where(ownIds.contains)
        .toList(growable: false);
    if (selected.isEmpty && given.isEmpty) {
      return _peaceFailure(state, 'Не выбран ни один регион для обмена');
    }

    final demandGdp = selected.fold<double>(
      0,
      (sum, id) => sum + (state.regions[id]?.gdp ?? 0),
    );
    final giveGdp = given.fold<double>(
      0,
      (sum, id) => sum + (state.regions[id]?.gdp ?? 0),
    );
    final chance = regionExchangeAcceptanceChance(
      state,
      war,
      demandIds: selected,
      giveIds: given,
    );
    final accepted =
        random01(
          state.seed,
          state.day,
          'peace|${war.id}|${offer.code}|${selected.join(',')}|'
          '${given.join(',')}|$score',
        ) <
        chance / 100;
    if (!accepted) {
      return _peaceSuccess(
        _withNews(
          state,
          title: 'Обмен отклонён',
          body:
              '${_countryName(state, enemyLeader)} отклонила обмен '
              '${selected.length} на ${given.length} регион(ов).',
        ),
        '${_countryName(state, enemyLeader)} отклонила обмен '
        '(шанс был $chance%).',
        accepted: false,
      );
    }

    var next = state;
    for (final regionId in selected) {
      next = _transferRegion(
        next,
        state.regions[regionId]!,
        state.playerCountryId,
      );
    }
    for (final regionId in given) {
      next = _transferRegion(next, state.regions[regionId]!, enemyLeader);
    }

    // Союзник может потребовать долю добычи.
    final allies = war
        .sideOf(state.playerCountryId)
        .where((id) => id != state.playerCountryId)
        .toList(growable: false);
    if (selected.length > 1 && allies.isNotEmpty) {
      final ally = state.countries[allies.first];
      if (ally != null && !ally.collapsed) {
        final shareId = selected.last;
        final shareRegion = next.regions[shareId];
        if (shareRegion != null &&
            shareRegion.ownerId == state.playerCountryId) {
          next = _transferRegion(next, shareRegion, ally.id);
          next = _withNews(
            next,
            title: 'Доля союзника',
            body:
                '${ally.name} получила регион ${shareRegion.name} '
                'за участие в войне.',
          );
        }
      }
    }

    final net = demandGdp - giveGdp;
    final ratio = (net / math.max(1, state.player.gdp)).clamp(-0.35, 0.35);
    next = _updateCountry(
      next,
      state.playerCountryId,
      (country) => country.copyWith(
        legitimacy: (country.legitimacy + ratio * 15).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport + ratio * 10).clamp(0.0, 100.0),
        stability: (country.stability + ratio * 5).clamp(0.0, 100.0),
      ),
    );
    next = _endWar(
      next,
      war,
      title: 'Обмен регионами',
      body:
          '${_countryName(next, state.playerCountryId)} получила '
          '${selected.length} и уступила ${given.length} регион(ов) '
          '${_countryName(next, enemyLeader)} в обмен на мир.',
    );
    return _peaceSuccess(
      next,
      'Обмен принят: получено ${selected.length}, уступлено ${given.length}.',
    );
  }

  if (offer == PeaceOffer.demilitarization) {
    if (!war.isAttackerSide(state.playerCountryId)) {
      return _peaceFailure(
        state,
        'Демилитаризацию требует только нападающая сторона',
      );
    }
    if (score <= 20) {
      return _peaceFailure(
        state,
        'Для демилитаризации нужен военный счёт выше 20',
      );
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
      return _peaceSuccess(
        _withNews(
          state,
          title: 'Мир отклонён',
          body:
              '${_countryName(state, enemyLeader)} отклонила '
              'требование демилитаризации.',
        ),
        '${_countryName(state, enemyLeader)} отклонила демилитаризацию.',
        accepted: false,
      );
    }
    var next = _updateCountry(
      state,
      enemyLeader,
      (country) => country.copyWith(
        militaryShare: (country.militaryShare * 0.5).clamp(0.01, 0.10),
        army: math.max(0, country.army * 0.7),
        stability: (country.stability - 5).clamp(0.0, 100.0),
      ),
    );
    next = normalizeArmyDeployment(next, enemyLeader);
    next = _endWar(
      next,
      war,
      title: 'Демилитаризация',
      body:
          '${_countryName(next, enemyLeader)} согласилась свернуть '
          'наступательный военный потенциал.',
    );
    return _peaceSuccess(next, 'Демилитаризация подписана.');
  }

  if (offer == PeaceOffer.regimeChange) {
    if (!war.isAttackerSide(state.playerCountryId)) {
      return _peaceFailure(
        state,
        'Смену режима требует только нападающая сторона',
      );
    }
    if (score < 55) {
      return _peaceFailure(
        state,
        'Для смены режима нужен военный счёт не ниже 55',
      );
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
      return _peaceSuccess(
        _withNews(
          state,
          title: 'Смена режима отклонена',
          body:
              '${_countryName(state, enemyLeader)} отказалась менять '
              'политический режим.',
        ),
        '${_countryName(state, enemyLeader)} отклонила смену режима.',
        accepted: false,
      );
    }
    var next = _updateCountry(
      state,
      enemyLeader,
      (country) => country.copyWith(
        government: GovernmentType.hybrid,
        lastElectionDay: 0,
        stability: (country.stability - 15).clamp(0.0, 100.0),
        legitimacy: (country.legitimacy - 20).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport - 20).clamp(0.0, 100.0),
        corruption: (country.corruption + 10).clamp(0.0, 100.0),
      ),
    );
    next = _endWar(
      next,
      war,
      title: 'Смена режима',
      body:
          '${_countryName(next, enemyLeader)} приняла условия смены '
          'политического режима.',
    );
    return _peaceSuccess(next, 'Смена режима принята.');
  }

  // Аннексия оккупированного.
  if (!war.isAttackerSide(state.playerCountryId)) {
    return _peaceFailure(state, 'Аннексия доступна только нападающей стороне');
  }
  if (score < 50) {
    return _peaceFailure(state, 'Для аннексии нужен военный счёт не ниже 50');
  }
  final occupiable = annexableRegions(state, war);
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

class _CounterTerms {
  const _CounterTerms({
    required this.offer,
    required this.cededRegionIds,
    required this.cededToId,
    required this.affectedCountryId,
    required this.text,
  });

  final PeaceOffer offer;
  final List<String> cededRegionIds;
  final String cededToId;
  final String affectedCountryId;
  final String text;
}

_CounterTerms _aiCounterTerms(
  WorldState state,
  War war,
  String aiLeader,
  PeaceOffer playerOffer,
  int round,
) {
  final playerId = state.playerCountryId;
  final aiScore = warScoreFor(state, war, aiLeader);
  final goal = war.goal;
  final ai = state.countries[aiLeader];
  final exhaustion = warExhaustion(state, war, aiLeader);
  final canPush =
      exhaustion < 0.55 &&
      (ai?.legitimacy ?? 60) >= 35 &&
      (ai?.eliteSupport ?? 50) >= 30 &&
      round < 3;

  if (aiScore <= -20) {
    if (exhaustion > 0.65 || aiScore <= -55) {
      return const _CounterTerms(
        offer: PeaceOffer.capitulate,
        cededRegionIds: [],
        cededToId: '',
        affectedCountryId: '',
        text: 'Мы истощены и готовы признать поражение с репарациями.',
      );
    }
    return const _CounterTerms(
      offer: PeaceOffer.whitePeace,
      cededRegionIds: [],
      cededToId: '',
      affectedCountryId: '',
      text: 'Мы готовы на белый мир без территориальных уступок.',
    );
  }

  if (aiScore >= 20 && goal != null) {
    if (!canPush ||
        (playerOffer == PeaceOffer.regimeChange && aiScore < 45) ||
        (playerOffer == PeaceOffer.annexOccupied && aiScore < 35)) {
      return const _CounterTerms(
        offer: PeaceOffer.whitePeace,
        cededRegionIds: [],
        cededToId: '',
        affectedCountryId: '',
        text: 'Мы не примем такие условия. Максимум — белый мир.',
      );
    }
    switch (goal.type) {
      case WarGoalType.reparations:
        return const _CounterTerms(
          offer: PeaceOffer.reparations,
          cededRegionIds: [],
          cededToId: '',
          affectedCountryId: '',
          text: 'Мы требуем репарации. Это наша цена мира.',
        ).withAffected(playerId);
      case WarGoalType.demilitarization:
        return const _CounterTerms(
          offer: PeaceOffer.demilitarization,
          cededRegionIds: [],
          cededToId: '',
          affectedCountryId: '',
          text: 'Мы требуем демилитаризации. Иначе война продолжится.',
        ).withAffected(playerId);
      case WarGoalType.regimeChange:
        return const _CounterTerms(
          offer: PeaceOffer.regimeChange,
          cededRegionIds: [],
          cededToId: '',
          affectedCountryId: '',
          text: 'Мы требуем смены режима. Это условие прекращения огня.',
        ).withAffected(playerId);
      case WarGoalType.territory:
        final aiSide = war.sideOf(aiLeader).toSet();
        final ceded = state.regions.values
            .where(
              (region) =>
                  region.ownerId == playerId &&
                  aiSide.contains(region.controllerId),
            )
            .map((region) => region.id)
            .toList(growable: false);
        if (ceded.isNotEmpty) {
          return _CounterTerms(
            offer: PeaceOffer.whitePeace,
            cededRegionIds: ceded,
            cededToId: aiLeader,
            affectedCountryId: '',
            text:
                'Мы требуем признать наши права на занятые регионы: '
                '${_regionNames(state, ceded)}.',
          );
        }
    }
  }

  return const _CounterTerms(
    offer: PeaceOffer.whitePeace,
    cededRegionIds: [],
    cededToId: '',
    affectedCountryId: '',
    text: 'Мы готовы на белый мир. Ваши требования чрезмерны.',
  );
}

extension on _CounterTerms {
  _CounterTerms withAffected(String countryId) => _CounterTerms(
    offer: offer,
    cededRegionIds: cededRegionIds,
    cededToId: cededToId,
    affectedCountryId: countryId,
    text: text,
  );
}

/// Ответить на предложение мира контрпредложением.
///
/// Игрок выбирает свои условия, ИИ либо принимает их, либо выдвигает
/// встречные. Переговоры ограничены раундами.
PeaceOutcome counterPeaceOffer(
  WorldState state,
  PeaceOffer offer, {
  List<String>? selectedRegionIds,
  List<String>? giveRegionIds,
}) {
  final pending = state.pendingPeace;
  if (pending == null) {
    return _peaceFailure(state, 'Нет активных переговоров');
  }
  final war = warById(state, pending.warId);
  if (war == null) {
    return _peaceFailure(
      state.copyWith(clearPendingPeace: true),
      'Война уже завершена',
    );
  }
  if (pending.round >= pending.maxRounds) {
    var next = state.copyWith(clearPendingPeace: true);
    next = _changeRelation(next, pending.fromCountryId, -5);
    next = _withNews(
      next,
      title: 'Переговоры сорваны',
      body:
          '${_countryName(next, pending.fromCountryId)} устала от торгов '
          'и прекратила переговоры.',
    );
    return _peaceSuccess(
      next,
      'Переговоры сорваны: противник больше не торгуется.',
      accepted: false,
    );
  }

  final result = proposePeace(
    state,
    war.id,
    offer,
    selectedRegionIds: selectedRegionIds,
    giveRegionIds: giveRegionIds,
  );
  if (!result.ok) return result;
  if (result.accepted) {
    return _peaceSuccess(
      result.state.copyWith(clearPendingPeace: true),
      result.message,
    );
  }

  final aiLeader = pending.fromCountryId;
  final terms = _aiCounterTerms(
    result.state,
    war,
    aiLeader,
    offer,
    pending.round,
  );
  final next = result.state.copyWith(
    pendingPeace: PendingPeace(
      warId: war.id,
      fromCountryId: aiLeader,
      day: state.day,
      offer: terms.offer,
      kind: PeaceProposalKind.aiOffer,
      cededRegionIds: terms.cededRegionIds,
      cededToId: terms.cededToId,
      affectedCountryId: terms.affectedCountryId,
      text: terms.text,
      round: pending.round + 1,
      maxRounds: pending.maxRounds,
    ),
  );
  return _peaceSuccess(
    next,
    '${_countryName(next, aiLeader)} выдвинула встречные условия.',
    accepted: false,
  );
}

double warWeariness(WorldState state, String countryId) {
  final count = state.wars.where((war) => war.involves(countryId)).length;
  if (count == 0) return 0;
  return math.min(1.5, 0.5 * count);
}

/// Доля ВВП оккупированного региона, которую ежедневно получает оккупант.
const double occupationIncomeDailyShare = 0.30 / 365;

/// Доля ВВП оккупированного региона, которую ежедневно теряет владелец.
const double occupationLossDailyShare = 0.30 / 365;

/// Доля ВВП оккупированного региона на содержание гарнизона.
const double occupationUpkeepDailyShare = 0.015 / 365;

/// Доля ВВП региона под контролем мятежников, которую теряет владелец.
const double rebelLossDailyShare = 0.50 / 365;

double occupationIncome(WorldState state, String countryId) {
  var income = 0.0;
  for (final region in state.regions.values) {
    if (region.isOccupied && region.occupierId == countryId) {
      income += region.gdp * occupationIncomeDailyShare;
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
      loss += region.gdp * occupationLossDailyShare;
    }
  }
  return loss;
}

/// Вероятность победы в бою при двух независимых бросках 0.85…1.15.
///
/// Реальный бой выигрывается, если `attackPower * rollA > defensePower * rollD`.
/// Раньше предпросмотр показывал линейную оценку и обещал 100% там, где
/// на деле оставался заметный риск. Здесь считается точная вероятность.
double battleWinProbability(double ratio) {
  if (!ratio.isFinite || ratio <= 0) return 0;
  const a = 0.85;
  const b = 1.15;
  const span = b - a;
  final k = 1 / ratio; // нужно P(rollA > k * rollD)
  if (k * b <= a) return 1;
  if (k * a >= b) return 0;
  if (k <= 1) {
    final y1 = (a / k).clamp(a, b).toDouble();
    final y2 = (b / k).clamp(a, b).toDouble();
    double integral(double y) => (b * y - k * y * y / 2) / span;
    final total = (y1 - a) + (integral(y2) - integral(y1));
    return (total / span).clamp(0.0, 1.0);
  }
  final y2 = (b / k).clamp(a, b).toDouble();
  double integral(double y) => (b * y - k * y * y / 2) / span;
  final total = integral(y2) - integral(a);
  return (total / span).clamp(0.0, 1.0);
}

/// Доля ВВП страны, приходящаяся на оккупированные регионы.
///
/// Налоговая база владельца уменьшается на эту долю: занятые регионы
/// работают на оккупанта, а не на прежнюю столицу.
double occupiedGdpShare(WorldState state, String countryId) {
  var total = 0.0;
  var occupied = 0.0;
  for (final region in state.regions.values) {
    if (region.ownerId != countryId) continue;
    total += region.gdp;
    if (region.isOccupied && region.occupierId != countryId) {
      occupied += region.gdp;
    }
  }
  if (total <= 0) return 0;
  return (occupied / total).clamp(0.0, 1.0).toDouble();
}

/// Стоимость содержания оккупационных гарнизонов для оккупанта.
double occupationUpkeep(WorldState state, String countryId) {
  var cost = 0.0;
  for (final region in state.regions.values) {
    if (region.isOccupied && region.occupierId == countryId) {
      cost += region.gdp * occupationUpkeepDailyShare;
    }
  }
  return cost;
}

/// Потери казны от регионов под контролем мятежников.
double rebelLoss(WorldState state, String countryId) {
  var loss = 0.0;
  for (final region in state.regions.values) {
    if (region.rebelControl && region.ownerId == countryId) {
      loss += region.gdp * rebelLossDailyShare;
    }
  }
  return loss;
}

class RegionRecoveryOutcome {
  const RegionRecoveryOutcome({
    required this.state,
    required this.ok,
    required this.cost,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final double cost;
  final String message;
}

/// Восстановление разрушенного региона за казну.
RegionRecoveryOutcome reconstructRegion(WorldState state, String regionId) {
  final region = state.regions[regionId];
  if (region == null || region.controllerId != state.playerCountryId) {
    return RegionRecoveryOutcome(
      state: state,
      ok: false,
      cost: 0,
      message: 'Восстанавливать можно только свои регионы',
    );
  }
  if (region.destruction <= 1 && region.refugees <= 0.001) {
    return RegionRecoveryOutcome(
      state: state,
      ok: false,
      cost: 0,
      message: 'Регион не нуждается в восстановлении',
    );
  }
  final cost = math.max(0.01, region.gdp * 0.03);
  if (state.player.treasury < cost) {
    return RegionRecoveryOutcome(
      state: state,
      ok: false,
      cost: cost,
      message: 'В казне недостаточно средств',
    );
  }
  final updatedRegion = region.copyWith(
    destruction: math.max(0.0, region.destruction - 25),
    development: (region.development + 4).clamp(0.0, 100.0),
    refugees: math.max(0.0, region.refugees - region.population * 0.05),
  );
  final next = state.copyWith(
    countries: {
      ...state.countries,
      state.playerCountryId: state.player.copyWith(
        treasury: state.player.treasury - cost,
      ),
    },
    regions: {...state.regions, regionId: updatedRegion},
    news: [
      NewsItem(
        day: state.day,
        title: 'Восстановление региона',
        body:
            '${state.player.name}: начато восстановление региона '
            '${region.name}.',
        type: 'economy',
        cause: 'Инвестиции в восстановление',
      ),
      ...state.news,
    ].take(80).toList(growable: false),
  );
  return RegionRecoveryOutcome(
    state: next,
    ok: true,
    cost: cost,
    message: 'Восстановление начато',
  );
}

/// Регионы противника, которые игрок может потребовать в обмен на мир.
/// Регионы, которые игрок может аннексировать по мирному договору.
///
/// Аннексия требует не просто контроля, а закрепления: иначе «мир» забирал
/// бы регион, который вот-вот взбунтуется.
List<RegionState> annexableRegions(WorldState state, War war) {
  if (!war.involves(state.playerCountryId)) return const [];
  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  return state.regions.values
      .where(
        (region) =>
            enemy.contains(region.ownerId) &&
            region.controllerId == state.playerCountryId &&
            region.isConsolidated,
      )
      .toList(growable: false)
    ..sort((a, b) => b.gdp.compareTo(a.gdp));
}

/// Регионы страны, которые можно попросить в мирной сделке.
///
/// В отличие от военного обмена, здесь доступны только регионы, которые
/// страна реально контролирует, и не отдаются столицы.
List<RegionState> exchangeableRegionsWith(WorldState state, String otherId) {
  final other = state.countries[otherId];
  if (other == null) return const [];
  return state.regions.values
      .where(
        (region) =>
            region.ownerId == otherId &&
            region.controllerId == otherId &&
            !region.isCapital &&
            region.id != other.capitalRegionId,
      )
      .toList(growable: false)
    ..sort((a, b) => b.gdp.compareTo(a.gdp));
}

/// Свои регионы, которые можно уступить в мирной сделке.
List<RegionState> exchangeableOwnRegionsWith(WorldState state, String otherId) {
  final player = state.player;
  return state.regions.values
      .where(
        (region) =>
            region.ownerId == player.id &&
            region.controllerId == player.id &&
            !region.isCapital &&
            region.id != player.capitalRegionId,
      )
      .toList(growable: false)
    ..sort((a, b) => b.gdp.compareTo(a.gdp));
}

List<RegionState> exchangeableRegions(WorldState state, War war) {
  if (!war.involves(state.playerCountryId)) return const [];
  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  final friendly = war.sideOf(state.playerCountryId).toSet();
  return state.regions.values
      .where((region) {
        if (!enemy.contains(region.ownerId)) return false;
        // Можно требовать и ещё не занятую территорию противника, и уже
        // закреплённую за нами оккупацию. Свежая, не закреплённая
        // оккупация в мирный договор не попадает.
        if (enemy.contains(region.controllerId)) return true;
        return friendly.contains(region.controllerId) && region.isConsolidated;
      })
      .toList(growable: false)
    ..sort((a, b) => b.gdp.compareTo(a.gdp));
}

/// Регионы противника, которые мы уже заняли, но ещё не закрепили.
///
/// Их показываем на карте торга, но выбрать нельзя: передача такого региона
/// в мирный договор обошла бы механику удержания и снабжения.
List<RegionState> blockedExchangeRegions(WorldState state, War war) {
  if (!war.involves(state.playerCountryId)) return const [];
  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  final friendly = war.sideOf(state.playerCountryId).toSet();
  return state.regions.values
      .where(
        (region) =>
            enemy.contains(region.ownerId) &&
            friendly.contains(region.controllerId) &&
            !region.isConsolidated,
      )
      .toList(growable: false)
    ..sort((a, b) => b.gdp.compareTo(a.gdp));
}

/// Обмен регионами: игрок требует конкретные занятые регионы в обмен на мир.
PeaceOutcome proposeRegionExchange(
  WorldState state,
  String warId,
  List<String> regionIds,
) {
  final war = warById(state, warId);
  if (war == null || !war.involves(state.playerCountryId)) {
    return _peaceFailure(state, 'Война не найдена');
  }
  final allyBlock = peaceAllyBlock(state, war, state.playerCountryId);
  if (allyBlock != null) return _peaceFailure(state, allyBlock);
  final available = exchangeableRegions(state, war).map((r) => r.id).toSet();
  final selected = regionIds
      .toSet()
      .where(available.contains)
      .toList(growable: false);
  if (selected.isEmpty) {
    return _peaceFailure(state, 'Не выбран ни один регион для обмена');
  }
  final score = warScoreFor(state, war, state.playerCountryId);
  if (score <= 0) {
    return _peaceFailure(state, 'Для обмена регионами нужен перевес в войне');
  }
  final enemyLeader = war.opponentLeaderOf(state.playerCountryId);
  final chance = regionExchangeAcceptanceChance(
    state,
    war,
    demandIds: selected,
    giveIds: const [],
  );
  final accepted =
      random01(
        state.seed,
        state.day,
        'region-exchange|$warId|${selected.join(',')}',
      ) <
      chance / 100;
  if (!accepted) {
    return _peaceSuccess(
      _withNews(
        state,
        title: 'Обмен отклонён',
        body:
            '${_countryName(state, enemyLeader)} отклонила передачу '
            '${selected.length} регион(ов).',
      ),
      '${_countryName(state, enemyLeader)} отклонила обмен '
      '(шанс был $chance%).',
      accepted: false,
    );
  }

  var next = state;
  for (final regionId in selected) {
    next = _transferRegion(
      next,
      state.regions[regionId]!,
      state.playerCountryId,
    );
  }
  next = _endWar(
    next,
    war,
    title: 'Обмен регионами',
    body:
        '${_countryName(next, state.playerCountryId)} получила '
        '${selected.length} регион(ов) ${_countryName(next, enemyLeader)} '
        'в обмен на мир.',
  );
  return _peaceSuccess(
    next,
    'Обмен принят: получено регионов — ${selected.length}.',
  );
}

/// Свои регионы, которые игрок может уступить противнику.
List<RegionState> exchangeableOwnRegions(WorldState state, War war) {
  if (!war.involves(state.playerCountryId)) return const [];
  final enemy = war.sideOf(war.opponentLeaderOf(state.playerCountryId)).toSet();
  return state.regions.values
      .where(
        (region) =>
            region.ownerId == state.playerCountryId &&
            (region.controllerId == state.playerCountryId ||
                enemy.contains(region.controllerId)),
      )
      .toList(growable: false)
    ..sort((a, b) => a.gdp.compareTo(b.gdp));
}

/// Регионы, которые ИИ готов уступить в обмен на мир: свои приграничные
/// области с наименьшим ВВП и без чужих владений.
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

/// ИИ предлагает обмен пленными, если обе стороны кого-то держат.
WorldState maybeAiPowExchange(WorldState state) {
  if (state.pendingPeace != null) return state;
  final playerId = state.playerCountryId;
  for (final war in state.wars) {
    if (!war.involves(playerId)) continue;
    final ai = war.opponentLeaderOf(playerId);
    if (ai == playerId) continue;
    if (war.lastPowExchangeDay >= 0 &&
        state.day - war.lastPowExchangeDay < 15) {
      continue;
    }
    final ourHeld = powsHeldBy(state, ai, origins: {playerId});
    final theirHeld = powsHeldBy(state, playerId, origins: {ai});
    if (ourHeld <= 0.5 || theirHeld <= 0.5) continue;

    // ИИ ценит своих пленных выше: просит до 1.2 своих за одного чужого.
    final playerReceives = math.min(ourHeld, theirHeld);
    final aiReceives = math.min(theirHeld, playerReceives * 1.2);
    if (playerReceives <= 0.5 || aiReceives <= 0.5) continue;

    final updatedWar = war.copyWith(lastPowExchangeDay: state.day);
    var next = _replaceWar(state, updatedWar);
    next = next.copyWith(
      pendingPeace: PendingPeace(
        warId: war.id,
        fromCountryId: ai,
        day: state.day,
        offer: PeaceOffer.prisonerExchange,
        kind: PeaceProposalKind.aiOffer,
        powFromEnemy: playerReceives,
        powFromUs: aiReceives,
        text:
            '${_countryName(state, ai)} предлагает обменять пленных: '
            'вернуть ${playerReceives.toStringAsFixed(1)} тыс. ваших '
            'в обмен на ${aiReceives.toStringAsFixed(1)} тыс. наших.',
      ),
    );
    next = _withNews(
      next,
      title: 'Предложение обмена пленными',
      body:
          '${_countryName(next, ai)} предлагает обмен: '
          '${playerReceives.toStringAsFixed(1)} на '
          '${aiReceives.toStringAsFixed(1)} тыс. пленных.',
      importance: NewsImportance.major,
    );
    return next;
  }
  return state;
}

WorldState maybeAiPeaceOffer(WorldState state) {
  if (state.gameEnd != null) return state;
  if (state.pendingPeace != null) return state;
  final playerId = state.playerCountryId;

  for (final war in state.wars) {
    if (!war.involves(playerId)) continue;
    if (state.negotiations.any(
      (session) => session.isOpen && session.warId == war.id,
    )) {
      continue;
    }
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
    var affectedCountryId = '';
    var text = '';
    final goal = war.goal;

    PeaceOffer? goalOffer(WarGoal goal) {
      return switch (goal.type) {
        WarGoalType.reparations => PeaceOffer.reparations,
        WarGoalType.demilitarization => PeaceOffer.demilitarization,
        WarGoalType.regimeChange => PeaceOffer.regimeChange,
        WarGoalType.territory => null,
      };
    }

    if (aiLosing) {
      final nonTerritorial = goal == null ? null : goalOffer(goal);
      if (nonTerritorial != null) {
        offer = nonTerritorial;
        affectedCountryId = aiLeader;
        text =
            'Мы принимаем вашу цель войны и готовы выполнить условия: '
            '${goal!.text}';
      } else {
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
      }
    } else {
      final nonTerritorial = goal == null ? null : goalOffer(goal);
      if (nonTerritorial != null) {
        offer = nonTerritorial;
        affectedCountryId = playerId;
        text =
            'Мы требуем выполнения нашей цели войны: ${goal!.text} '
            'В противном случае война продолжится.';
      } else {
        offer = PeaceOffer.whitePeace;
        cededRegionIds = aiHeld.map((region) => region.id).toList();
        cededToId = aiLeader;
        text =
            'Мы готовы прекратить огонь, если вы признаете наши права на '
            'занятые регионы: ${_regionNames(state, cededRegionIds)}.';
      }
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
        affectedCountryId: affectedCountryId,
        text: text,
        round: 1,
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
  if (pending.offer == PeaceOffer.prisonerExchange) {
    final playerId = state.playerCountryId;
    var next = exchangePows(
      state,
      aId: playerId,
      bId: aiLeader,
      aReceivesFromB: pending.powFromEnemy,
      bReceivesFromA: pending.powFromUs,
    );
    next = _withNews(
      next,
      title: 'Обмен пленными',
      body:
          '${_countryName(next, playerId)} и '
          '${_countryName(next, aiLeader)} обменялись пленными: '
          '${pending.powFromEnemy.toStringAsFixed(1)} на '
          '${pending.powFromUs.toStringAsFixed(1)} тыс.',
      importance: NewsImportance.major,
    );
    next = next.copyWith(clearPendingPeace: true);
    return _peaceSuccess(
      next,
      'Обмен пленными состоялся: возвращено '
      '${pending.powFromEnemy.toStringAsFixed(1)} наших и '
      '${pending.powFromUs.toStringAsFixed(1)} их.',
    );
  }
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

  final affectedId = pending.affectedCountryId;
  var termsSuffix = '';
  if (pending.offer == PeaceOffer.reparations && affectedId.isNotEmpty) {
    final payer = state.countries[affectedId];
    final receiverId = affectedId == state.playerCountryId
        ? aiLeader
        : state.playerCountryId;
    if (payer != null) {
      final amount = payer.gdp * 0.05;
      final available = math.min(amount, payer.treasury);
      reparations = available;
      next = _updateCountry(
        next,
        affectedId,
        (country) => country.copyWith(
          treasury: math.max(0.0, country.treasury - available),
        ),
      );
      next = _updateCountry(
        next,
        receiverId,
        (country) => country.copyWith(treasury: country.treasury + available),
      );
    }
  } else if (pending.offer == PeaceOffer.demilitarization &&
      affectedId.isNotEmpty) {
    next = _updateCountry(
      next,
      affectedId,
      (country) => country.copyWith(
        militaryShare: (country.militaryShare * 0.5).clamp(0.01, 0.10),
        army: math.max(0, country.army * 0.7),
        stability: (country.stability - 5).clamp(0.0, 100.0),
      ),
    );
    next = normalizeArmyDeployment(next, affectedId);
    termsSuffix += ' Проведена демилитаризация.';
  } else if (pending.offer == PeaceOffer.regimeChange &&
      affectedId.isNotEmpty) {
    next = _updateCountry(
      next,
      affectedId,
      (country) => country.copyWith(
        government: GovernmentType.hybrid,
        lastElectionDay: 0,
        stability: (country.stability - 15).clamp(0.0, 100.0),
        legitimacy: (country.legitimacy - 20).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport - 20).clamp(0.0, 100.0),
        corruption: (country.corruption + 10).clamp(0.0, 100.0),
      ),
    );
    termsSuffix += ' Политический режим изменён.';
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
        '$termsSuffix$cededSuffix',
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
  return _peaceSuccess(next, 'Мир заключён.$suffix$termsSuffix$cededSuffix');
}

WorldState rejectAiPeaceOffer(WorldState state) {
  final pending = state.pendingPeace;
  if (pending == null) return state;
  var next = state.copyWith(clearPendingPeace: true);
  if (pending.offer == PeaceOffer.prisonerExchange) {
    next = _withNews(
      next,
      title: 'Обмен пленными отклонён',
      body:
          '${_countryName(next, pending.fromCountryId)} получила отказ. '
          'Война продолжается.',
    );
    return next;
  }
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
    final development = (region.development - 0.06).clamp(0.0, 100.0);
    final destruction = (region.destruction + increase * 0.35).clamp(
      0.0,
      100.0,
    );
    final refugees = (region.refugees + region.population * 0.0004).clamp(
      0.0,
      region.population,
    );
    // Контроль растёт только там, где стоит гарнизон. Без войск занятый
    // регион постепенно выходит из-под контроля, и наступление «с ходу»
    // больше не превращается в захват всей страны за месяц.
    var control = region.control;
    if (region.troops > 0.5) {
      control += 2.0 + math.min(3.0, region.troops / 8);
    } else {
      control -= 2.0;
    }
    control -= unrest / 60;
    if (controller.civilWar) control -= 1.0;
    control = control.clamp(0.0, 100.0);
    final lostControl =
        unrest >= 100 || (control <= 0.5 && region.troops <= 0.5);
    if (lostControl) {
      final wasPlayer =
          region.ownerId == playerId || region.occupierId == playerId;
      next = _updateRegion(
        next,
        region.id,
        (current) => current.copyWith(
          occupierId: '',
          troops: 0,
          unrest: 50,
          control: 100,
          development: math.max(0, current.development - 1),
          destruction: math.min(100, current.destruction + 2),
          refugees: math.min(
            current.population,
            current.refugees + current.population * 0.01,
          ),
        ),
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
        (current) => current.copyWith(
          unrest: unrest,
          control: control,
          development: development,
          destruction: destruction,
          refugees: refugees,
        ),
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
          (region) =>
              war.attackerSide.contains(region.controllerId) &&
              region.control >= 85,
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

    if (day - current.fullOccupationSince! < 30) {
      continue;
    }
    // Войны ИИ против ИИ завершает мирный договор, а не автоматическая
    // аннексия: иначе цель войны (репарации, демилитаризация, смена режима)
    // не имеет значения.
    if (war.attackerId != playerId && war.defenderId != playerId) {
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
