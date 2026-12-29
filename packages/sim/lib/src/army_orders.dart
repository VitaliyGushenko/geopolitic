import 'dart:math' as math;

import 'geography.dart';
import 'intel.dart';
import 'models.dart';

/// Скорость наземного марша в км/день по рельефу цели.
double _terrainMarchSpeed(TerrainType terrain) {
  return switch (terrain) {
    TerrainType.plains => 160,
    TerrainType.urban => 150,
    TerrainType.hills => 125,
    TerrainType.forest => 120,
    TerrainType.desert => 115,
    TerrainType.jungle => 90,
    TerrainType.tundra => 100,
    TerrainType.mountains => 75,
  };
}

/// Длительность наземного марша в днях: сумма расстояний по сегментам в км,
/// делённая на скорость по рельефу. Минимум — один день на переход.
int _landTravelDays(
  WorldState state,
  List<String> path,
  CountryState country,
) {
  if (path.length <= 1) return 1;
  const circumferenceKm = 40015.0;
  var totalDays = 0.0;
  final techSpeed = 1 + (country.tech - 5) * 0.02;
  for (var i = 0; i < path.length - 1; i++) {
    final from = state.regions[path[i]];
    final to = state.regions[path[i + 1]];
    if (from == null || to == null) {
      totalDays += 1;
      continue;
    }
    final km = regionDistance(from, to) * circumferenceKm;
    final speed = _terrainMarchSpeed(to.terrain) * techSpeed;
    totalDays += math.max(1, km / math.max(20, speed));
  }
  return math.max(path.length - 1, totalDays.ceil());
}

/// ИИ переставляет фронт не чаще одного раза в столько дней.
///
/// Игрок не ограничен: это защита от ежедневной перетасовки колонн ИИ,
/// а не лимит на количество маршей.
const int frontFormationCooldownDays = 10;

/// Результат армейского приказа. Один тип для игрока и ИИ.
class ArmyOrderResult {
  const ArmyOrderResult({
    required this.state,
    required this.ok,
    required this.message,
    this.movementIds = const [],
  });

  final WorldState state;
  final bool ok;
  final String message;
  final List<String> movementIds;
}

/// Колонны, которые страна [observerId] имеет право видеть.
///
/// Свои — всегда. Чужие — только при активной разведке по их стране.
List<ArmyMovement> movementsVisibleTo(WorldState state, String observerId) {
  return [
    for (final movement in state.movements)
      if (movement.countryId == observerId ||
          activeIntelReveal(state, observerId, movement.countryId) != null)
        movement,
  ];
}

/// Видимые колонны страны [countryId], идущие в указанные регионы.
///
/// Считается только ещё не дошедшая часть колонны: полностью прибывшая
/// колонна уже находится в гарнизоне и учитывается отдельно.
double visibleIncomingTroopsToRegions(
  WorldState state, {
  required String observerId,
  required String countryId,
  required Set<String> destinationRegionIds,
}) {
  if (destinationRegionIds.isEmpty) return 0;
  var total = 0.0;
  for (final movement in movementsVisibleTo(state, observerId)) {
    if (movement.countryId != countryId) continue;
    if (!destinationRegionIds.contains(movement.destinationRegionId)) continue;
    total += movement.troops * (1 - movement.progressFraction);
  }
  return total;
}

/// Сколько войск страны уже находится в колоннах.
double armyInTransit(WorldState state, String countryId) {
  var total = 0.0;
  for (final movement in state.movements) {
    if (movement.countryId == countryId) total += movement.troops;
  }
  return total;
}

/// Сколько войск страны стоит гарнизонами в контролируемых регионах.
double armyDeployed(WorldState state, String countryId) {
  var total = 0.0;
  for (final region in state.regions.values) {
    if (region.controllerId == countryId) total += region.troops;
  }
  return total;
}

/// Резерв страны: армия минус гарнизоны минус войска в пути.
double armyReserveFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  final value =
      country.army -
      armyDeployed(state, countryId) -
      armyInTransit(state, countryId);
  return value < 0 ? 0 : value;
}

/// Регион, из которого марширует резерв.
///
/// Столица, если она под контролем; иначе крупнейший по ВВП свой регион.
String? stagingRegionFor(WorldState state, String countryId) {
  return _stagingIn(state.regions, state.countries[countryId]);
}

String? _stagingIn(Map<String, RegionState> regions, CountryState? country) {
  if (country == null) return null;
  final capital = regions[country.capitalRegionId];
  if (capital != null && capital.controllerId == country.id) {
    return capital.id;
  }
  RegionState? best;
  for (final region in regions.values) {
    if (region.controllerId != country.id) continue;
    if (best == null ||
        region.gdp > best.gdp ||
        (region.gdp == best.gdp && region.id.compareTo(best.id) < 0)) {
      best = region;
    }
  }
  return best?.id;
}

/// Кратчайший путь по контролируемым страной регионам.
///
/// Возвращает `null`, если пути нет. Путь включает источник и цель.
List<String>? findArmyPath(
  WorldState state,
  String countryId,
  String fromRegionId,
  String toRegionId,
) {
  return findArmyPathInRegions(
    state.regions,
    countryId,
    fromRegionId,
    toRegionId,
  );
}

List<String>? findArmyPathInRegions(
  Map<String, RegionState> regions,
  String countryId,
  String fromRegionId,
  String toRegionId,
) {
  if (fromRegionId == toRegionId) return [fromRegionId];
  final from = regions[fromRegionId];
  final to = regions[toRegionId];
  if (from == null || to == null) return null;
  if (from.controllerId != countryId || to.controllerId != countryId) {
    return null;
  }

  // В данных карты соседство должно быть симметричным, но тестовые и
  // переходные миры иногда хранят только одну сторону. Строим обратный
  // индекс, чтобы марш не ломался из-за асимметричной записи.
  final reverse = <String, List<String>>{};
  for (final region in regions.values) {
    if (region.controllerId != countryId) continue;
    for (final neighborId in region.neighbors) {
      reverse.putIfAbsent(neighborId, () => <String>[]).add(region.id);
    }
  }

  final queue = <String>[fromRegionId];
  var head = 0;
  final previous = <String, String>{};
  final visited = <String>{fromRegionId};
  while (head < queue.length) {
    final currentId = queue[head];
    head += 1;
    final current = regions[currentId];
    if (current == null) continue;
    final neighbors = <String>{...current.neighbors, ...?reverse[currentId]};
    for (final neighborId in neighbors) {
      final neighbor = regions[neighborId];
      if (neighbor == null || neighbor.controllerId != countryId) continue;
      if (!visited.add(neighborId)) continue;
      previous[neighborId] = currentId;
      if (neighborId == toRegionId) {
        final path = <String>[toRegionId];
        var cursor = toRegionId;
        while (cursor != fromRegionId) {
          final parent = previous[cursor];
          if (parent == null) return null;
          path.add(parent);
          cursor = parent;
        }
        return path.reversed.toList(growable: false);
      }
      queue.add(neighborId);
    }
  }
  return null;
}

/// Отдаёт приказ на марш. Единая точка входа для игрока и ИИ.
ArmyOrderResult orderArmyMove(
  WorldState state, {
  required String countryId,
  required String sourceRegionId,
  required String targetRegionId,
  required double troops,
  bool fromReserve = false,
  bool toReserve = false,
  bool ignoreDailyLimit = false,
  bool consumeStaff = true,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Страна не может отдавать приказы',
    );
  }
  final source = state.regions[sourceRegionId];
  final target = state.regions[targetRegionId];
  if (source == null || target == null) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Регион не найден',
    );
  }
  if (source.controllerId != countryId || target.controllerId != countryId) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Марш возможен только между своими регионами',
    );
  }
  if (sourceRegionId == targetRegionId) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Колонне нужна другая цель',
    );
  }
  if (fromReserve && toReserve) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Колонна не может одновременно выходить из резерва и в него',
    );
  }
  if (troops <= 0.001) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нужно выбрать количество войск',
    );
  }

  final available = fromReserve
      ? armyReserveFor(state, countryId)
      : source.troops;
  if (troops > available + 1e-9) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: fromReserve
          ? 'В резерве только ${available.toStringAsFixed(1)} тыс.'
          : 'В гарнизоне только ${available.toStringAsFixed(1)} тыс.',
    );
  }
  if (consumeStaff &&
      !ignoreDailyLimit &&
      country.armyMovementRemaining + 1e-9 < troops) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message:
          'Дневной лимит перемещения: '
          '${country.armyMovementRemaining.toStringAsFixed(1)} тыс.',
    );
  }

  var path = findArmyPathInRegions(
    state.regions,
    countryId,
    sourceRegionId,
    targetRegionId,
  );
  var seaTransfer = false;
  if (path == null) {
    // Отрезанный свой регион: если у обоих концов есть берег или порт,
    // перебрасываем войска морем. Это тот же марш, только дольше.
    final canSail =
        regionAllowsNavalLanding(source) &&
        regionAllowsNavalLanding(target) &&
        regionDistance(source, target) <= navalRangeFor(state, countryId);
    if (!canSail) {
      return ArmyOrderResult(
        state: state,
        ok: false,
        message:
            'Нет пути: регион отрезан от вашей территории '
            'и морского сообщения',
      );
    }
    path = [sourceRegionId, targetRegionId];
    seaTransfer = true;
  }

  final seaDays = seaTransfer
      ? navalTravelDaysFor(state, countryId, source, target)
      : 0;
  final landDays = seaTransfer
      ? 0
      : _landTravelDays(state, path, country);
  final travelDays = seaTransfer ? seaDays : landDays;
  final movementSpeed = seaTransfer
      ? 1 / travelDays
      : (path.length - 1) / math.max(1, travelDays);

  var next = state;
  if (!fromReserve) {
    next = _updateRegion(
      next,
      sourceRegionId,
      (region) => region.copyWith(troops: region.troops - troops),
    );
  }

  final movement = ArmyMovement(
    id:
        'mv|$countryId|${state.day}|${state.movements.length}'
        '|$sourceRegionId|$targetRegionId',
    countryId: countryId,
    troops: troops,
    originRegionId: sourceRegionId,
    destinationRegionId: targetRegionId,
    path: path,
    speed: movementSpeed,
    mode: seaTransfer ? ArmyMoveMode.naval : ArmyMoveMode.land,
    startDay: state.day,
    arrivalDay: state.day + travelDays,
    fromReserve: fromReserve,
    toReserve: toReserve,
  );
  next = next.copyWith(
    movements: [...next.movements, movement].take(200).toList(growable: false),
  );
  if (consumeStaff) {
    next = _updateCountry(
      next,
      countryId,
      (current) =>
          current.copyWith(armyMovementUsed: current.armyMovementUsed + troops),
    );
  }

  final days = movement.remainingDays;
  final destinationLabel = toReserve ? 'резерв' : target.name;
  return ArmyOrderResult(
    state: next,
    ok: true,
    message: seaTransfer
        ? 'Колонна пойдёт морем: ${troops.toStringAsFixed(1)} тыс. '
              'из ${source.name} в $destinationLabel, в пути $days дн.'
        : 'Колонна вышла: ${troops.toStringAsFixed(1)} тыс. '
              'из ${source.name} в $destinationLabel, в пути $days дн.',
    movementIds: [movement.id],
  );
}

/// Формирует фронт: равномерно распределяет армию по выбранным регионам.
///
/// Это тот же приказ, которым пользуется ИИ. `share` позволяет оставить
/// часть армии в тылу (например, 0.85 для обычного фронта).
ArmyOrderResult formFront(
  WorldState state, {
  required String countryId,
  required List<String> targetRegionIds,
  double share = 1.0,
  bool consumeStaff = true,
  bool keepOtherFronts = false,
  String warId = '',
  FrontStance stance = FrontStance.attack,
  String objectiveRegionId = '',
  String? name,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed || !country.sovereign) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Страна не может формировать фронт',
    );
  }
  if (consumeStaff && country.armyMovementRemaining <= 0) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Штаб уже занят: на сегодня приказы исчерпаны',
    );
  }

  final targets = <String>[];
  for (final id in targetRegionIds.toSet()) {
    final region = state.regions[id];
    if (region != null && region.controllerId == countryId) {
      targets.add(id);
    }
  }
  targets.sort();
  if (targets.isEmpty) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Выбери хотя бы один свой регион',
    );
  }

  final shareClamped = share.clamp(0.05, 1.0).toDouble();
  final targetSet = targets.toSet();
  final inTransitToTargets = <String, double>{};
  var totalInTransit = 0.0;
  for (final movement in state.movements) {
    if (movement.countryId != countryId) continue;
    totalInTransit += movement.troops;
    if (targetSet.contains(movement.destinationRegionId)) {
      inTransitToTargets[movement.destinationRegionId] =
          (inTransitToTargets[movement.destinationRegionId] ?? 0) +
          movement.troops;
    }
  }
  final inTransitToTargetsTotal = inTransitToTargets.values.fold<double>(
    0,
    (sum, value) => sum + value,
  );
  final inTransitElsewhere = math.max(
    0.0,
    totalInTransit - inTransitToTargetsTotal,
  );
  final planningArmy = math.max(0.0, country.army - inTransitElsewhere);
  // Игрок задаёт долю от всей армии: так «50% на первый фронт и 50% на
  // второй» остаётся понятным приказом. Для ИИ сохраняем прежний расчёт от
  // свободной армии, чтобы не менять баланс многолетних прогонов.
  final desired =
      (keepOtherFronts ? country.army : planningArmy) *
      shareClamped /
      targets.length;

  // Регионы других фронтов не разбираем как источник: иначе второй фронт
  // вытягивает войска из первого, и оба остаются недоукомплектованными.
  final currentFrontId = _frontIdFor(countryId, warId, targets);
  final protectedRegionIds = <String>{};
  if (keepOtherFronts) {
    for (final front in state.fronts) {
      if (front.countryId != countryId || front.id == currentFrontId) continue;
      if (!front.isActive) continue;
      protectedRegionIds.addAll(front.regionIds);
    }
  }

  final deficits = <String, double>{};
  final surpluses = <String, double>{};
  for (final id in targets) {
    final region = state.regions[id]!;
    final current = region.troops + (inTransitToTargets[id] ?? 0);
    if (current < desired - 0.01) {
      deficits[id] = desired - current;
    } else if (current > desired + 0.01) {
      surpluses[id] = current - desired;
    }
  }
  if (deficits.isEmpty) {
    state = _withFront(
      state,
      countryId,
      targets,
      warId: warId,
      stance: stance,
      share: shareClamped,
      keepOtherFronts: keepOtherFronts,
      objectiveRegionId: objectiveRegionId,
      name: name,
    );
    return ArmyOrderResult(
      state: state,
      ok: true,
      message: 'Фронт уже сбалансирован',
    );
  }

  final sources = <_FrontSource>[];
  for (final entry in surpluses.entries) {
    sources.add(
      _FrontSource(
        regionId: entry.key,
        remaining: entry.value,
        fromReserve: false,
      ),
    );
  }
  for (final region in state.regions.values) {
    if (region.controllerId != countryId) continue;
    if (targetSet.contains(region.id)) continue;
    if (protectedRegionIds.contains(region.id)) continue;
    if (region.troops <= 0.01) continue;
    sources.add(
      _FrontSource(
        regionId: region.id,
        remaining: region.troops,
        fromReserve: false,
      ),
    );
  }
  final reserve = armyReserveFor(state, countryId);
  final staging = stagingRegionFor(state, countryId);
  if (reserve > 0.01 && staging != null) {
    sources.add(
      _FrontSource(regionId: staging, remaining: reserve, fromReserve: true),
    );
  }
  if (sources.isEmpty) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нет свободных войск для фронта',
    );
  }

  final minOrder = math.max(0.1, country.army * 0.001);
  var moved = 0.0;
  var created = 0;
  var unfilled = 0.0;
  final movementIds = <String>[];
  final unreachable = <String>[];
  final orderedDeficits = deficits.entries.toList()
    ..sort((a, b) {
      final byNeed = b.value.compareTo(a.value);
      return byNeed != 0 ? byNeed : a.key.compareTo(b.key);
    });

  for (final entry in orderedDeficits) {
    final targetId = entry.key;
    var need = entry.value;
    var sent = false;
    final candidates =
        sources
            .where((source) => source.remaining > minOrder)
            .toList(growable: false)
          ..sort((a, b) {
            final byDistance = _distanceToTarget(
              state,
              a.regionId,
              targetId,
            ).compareTo(_distanceToTarget(state, b.regionId, targetId));
            if (byDistance != 0) return byDistance;
            final byReserve = a.fromReserve == b.fromReserve
                ? 0
                : (a.fromReserve ? 1 : -1);
            if (byReserve != 0) return byReserve;
            return a.regionId.compareTo(b.regionId);
          });
    for (final source in candidates) {
      if (need <= minOrder) break;
      if (source.remaining <= minOrder) continue;
      final amount = math.min(need, source.remaining);
      if (source.fromReserve && source.regionId == targetId) {
        // Резерв уже стоит в целевом регионе: это не телепорт.
        final region = state.regions[targetId]!;
        state = state.copyWith(
          regions: {
            ...state.regions,
            targetId: region.copyWith(troops: region.troops + amount),
          },
        );
        source.remaining -= amount;
        need -= amount;
        moved += amount;
        created += 1;
        sent = true;
        continue;
      }
      final result = orderArmyMove(
        state,
        countryId: countryId,
        sourceRegionId: source.regionId,
        targetRegionId: targetId,
        troops: amount,
        fromReserve: source.fromReserve,
        ignoreDailyLimit: true,
        consumeStaff: false,
      );
      if (!result.ok) continue;
      state = result.state;
      movementIds.addAll(result.movementIds);
      source.remaining -= amount;
      need -= amount;
      moved += amount;
      created += 1;
      sent = true;
    }
    if (need > minOrder) {
      unfilled += need;
      if (!sent) unreachable.add(targetId);
    }
  }

  if (moved <= 0.001) {
    final names =
        unreachable.map((id) => state.regions[id]?.name ?? id).toList()..sort();
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: names.isEmpty
          ? 'Не удалось отправить войска: нет доступных путей'
          : 'Не удалось отправить войска: нет пути в ${names.join(', ')}',
    );
  }
  if (consumeStaff) {
    final updated = state.countries[countryId]!;
    state = state.copyWith(
      countries: {
        ...state.countries,
        countryId: updated.copyWith(
          armyMovementUsed: updated.armyMovementCapacity,
        ),
      },
    );
  }
  state = _withFront(
    state,
    countryId,
    targets,
    warId: warId,
    stance: stance,
    share: shareClamped,
    keepOtherFronts: keepOtherFronts,
    objectiveRegionId: objectiveRegionId,
    name: name,
  );

  final suffixParts = <String>[];
  if (unfilled > 0.01) {
    suffixParts.add(
      'Часть войск осталась: ${unfilled.toStringAsFixed(1)} тыс.',
    );
  }
  if (unreachable.isNotEmpty) {
    final names =
        unreachable.map((id) => state.regions[id]?.name ?? id).toList()..sort();
    suffixParts.add(
      'Нет пути в: ${names.join(', ')} '
      '(нужен сухопутный коридор или порт).',
    );
  }
  final suffix = suffixParts.isEmpty ? '' : ' ${suffixParts.join(' ')}';
  return ArmyOrderResult(
    state: state,
    ok: true,
    message:
        'Фронт: ${targets.length} регион(ов), '
        '$created направлен(ий), '
        '${moved.toStringAsFixed(1)} тыс. в пути.$suffix',
    movementIds: movementIds,
  );
}

/// Приводит гарнизоны и колонны в соответствие с общей армией страны.
///
/// Нужен после потерь: иначе прибывшая колонна может поднять гарнизоны
/// выше общей численности армии.
WorldState normalizeArmyDeploymentFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return state;
  final deployed = armyDeployed(state, countryId);
  final inTransit = armyInTransit(state, countryId);
  if (deployed + inTransit <= country.army + 1e-9) return state;

  var excess = deployed + inTransit - country.army;
  final regions = <String, RegionState>{...state.regions};
  final owned =
      regions.values
          .where(
            (region) => region.controllerId == countryId && region.troops > 0,
          )
          .toList(growable: false)
        ..sort((a, b) => b.troops.compareTo(a.troops));
  for (final region in owned) {
    if (excess <= 1e-9) break;
    final cut = math.min(region.troops, excess);
    regions[region.id] = region.copyWith(troops: region.troops - cut);
    excess -= cut;
  }

  final movements = <ArmyMovement>[];
  if (excess > 1e-9) {
    for (final movement in state.movements) {
      if (movement.countryId != countryId || excess <= 1e-9) {
        movements.add(movement);
        continue;
      }
      final cut = math.min(movement.troops, excess);
      excess -= cut;
      final left = movement.troops - cut;
      if (left > 0.001) {
        movements.add(movement.copyWith(troops: left));
      }
    }
  } else {
    movements.addAll(state.movements);
  }
  return state.copyWith(regions: regions, movements: movements);
}

/// Отправляет морской конвой к побережью противника.
///
/// Войска не сражаются сразу: конвой идёт N дней по расстоянию и только
/// по прибытии начинает высадку.
ArmyOrderResult orderNavalLanding(
  WorldState state, {
  required String countryId,
  required String warId,
  required String targetRegionId,
  required double troops,
  String sourceRegionId = '',
  bool fromReserve = false,
}) {
  final country = state.countries[countryId];
  final target = state.regions[targetRegionId];
  if (country == null || country.collapsed || !country.sovereign) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Страна не может отправить конвой',
    );
  }
  if (target == null) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Цель высадки не найдена',
    );
  }
  War? war;
  for (final item in state.wars) {
    if (item.id == warId) {
      war = item;
      break;
    }
  }
  if (war == null || !war.involves(countryId)) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Война не найдена',
    );
  }
  final enemySide = war.sideOf(war.opponentLeaderOf(countryId)).toSet();
  if (!enemySide.contains(target.controllerId)) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Цель уже не принадлежит противнику',
    );
  }
  if (!regionAllowsNavalLanding(target)) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Высадка возможна только на побережье',
    );
  }

  RegionState? source;
  if (sourceRegionId.isNotEmpty) {
    source = state.regions[sourceRegionId];
    if (source == null || source.controllerId != countryId) {
      return ArmyOrderResult(
        state: state,
        ok: false,
        message: 'Порт отправления не найден',
      );
    }
    if (!regionAllowsNavalLanding(source)) {
      return ArmyOrderResult(
        state: state,
        ok: false,
        message: 'Корабли могут выйти только из порта или с берега',
      );
    }
  } else {
    var bestDistance = double.infinity;
    for (final port in countryPorts(state, countryId)) {
      final distance = regionDistance(port, target);
      if (distance < bestDistance) {
        bestDistance = distance;
        source = port;
      }
    }
  }
  if (source == null) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нет порта для отправки конвоя',
    );
  }
  if (regionDistance(source, target) > navalRangeFor(state, countryId)) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Цель вне дальности флота',
    );
  }
  if (troops <= 0.001) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нужно выбрать количество войск',
    );
  }
  final available = fromReserve
      ? armyReserveFor(state, countryId)
      : source.troops;
  if (troops > available + 1e-9) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: fromReserve
          ? 'В резерве только ${available.toStringAsFixed(1)} тыс.'
          : 'В порту только ${available.toStringAsFixed(1)} тыс.',
    );
  }
  final cost = math.max(0.01, country.gdp * 0.001);
  if (country.treasury < cost) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств для конвоя',
    );
  }

  final days = navalTravelDaysFor(state, countryId, source, target);
  var next = state.copyWith(
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        treasury: math.max(0.0, country.treasury - cost),
      ),
    },
  );
  if (!fromReserve) {
    next = _updateRegion(
      next,
      source.id,
      (region) => region.copyWith(troops: region.troops - troops),
    );
  }
  final movement = ArmyMovement(
    id:
        'naval|$countryId|${state.day}|${state.movements.length}'
        '|${source.id}|${target.id}',
    countryId: countryId,
    troops: troops,
    originRegionId: source.id,
    destinationRegionId: target.id,
    path: [source.id, target.id],
    speed: 1 / days,
    mode: ArmyMoveMode.naval,
    startDay: state.day,
    arrivalDay: state.day + days,
    warId: warId,
    attackOnArrival: true,
    fromReserve: fromReserve,
  );
  next = next.copyWith(
    movements: [...next.movements, movement].take(200).toList(growable: false),
  );
  return ArmyOrderResult(
    state: next,
    ok: true,
    message:
        'Конвой вышел: ${troops.toStringAsFixed(1)} тыс. '
        'из ${source.name} к ${target.name}, в пути $days дн.',
    movementIds: [movement.id],
  );
}

/// Отменяет марш игрока или ИИ и разворачивает колонну домой.
///
/// Войска не телепортируются: создаётся обратный марш с тем же составом.
/// Если колонна ещё не вышла из исходного региона, войска остаются там.
ArmyOrderResult cancelMovement(
  WorldState state, {
  required String countryId,
  required String movementId,
}) {
  ArmyMovement? movement;
  for (final item in state.movements) {
    if (item.id == movementId && item.countryId == countryId) {
      movement = item;
      break;
    }
  }
  if (movement == null) {
    return ArmyOrderResult(state: state, ok: false, message: 'Марш не найден');
  }
  final country = state.countries[countryId];
  if (country == null || country.collapsed) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Страна не может отменить марш',
    );
  }

  final currentId = movement.currentRegionId;
  var returnTo = movement.originRegionId;
  final origin = state.regions[returnTo];
  if (origin == null || origin.controllerId != countryId) {
    returnTo = stagingRegionFor(state, countryId) ?? '';
  }
  if (returnTo.isEmpty) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нет своего региона, куда можно вернуть колонну',
    );
  }

  var next = state.copyWith(
    movements: state.movements
        .where((item) => item.id != movementId)
        .toList(growable: false),
  );
  if (currentId == returnTo) {
    if (!movement.fromReserve) {
      next = _updateRegion(
        next,
        returnTo,
        (region) => region.copyWith(troops: region.troops + movement!.troops),
      );
    }
    return ArmyOrderResult(
      state: next,
      ok: true,
      message: movement.fromReserve
          ? 'Марш отменён: войска вернулись в резерв'
          : 'Марш отменён: войска остались в '
                '${state.regions[returnTo]?.name ?? returnTo}',
    );
  }

  final path = movement.mode == ArmyMoveMode.naval
      ? <String>[currentId, returnTo]
      : _returnPathInRegions(next.regions, countryId, currentId, returnTo);
  if (path == null || path.length <= 1) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нет пути для возврата колонны',
    );
  }

  final days = movement.mode == ArmyMoveMode.naval
      ? math.max(1, (1 / math.max(movement.speed, 0.001)).ceil())
      : math.max(1, path.length - 1);
  final retreat = ArmyMovement(
    id:
        'ret|$countryId|${state.day}|${state.movements.length}'
        '|$movementId',
    countryId: countryId,
    troops: movement.troops,
    originRegionId: currentId,
    destinationRegionId: returnTo,
    path: path,
    speed: movement.mode == ArmyMoveMode.naval ? 1 / days : 1,
    mode: movement.mode,
    startDay: state.day,
    arrivalDay: state.day + days,
    toReserve: movement.fromReserve,
    retreating: true,
  );
  next = next.copyWith(
    movements: [...next.movements, retreat].take(200).toList(growable: false),
  );
  return ArmyOrderResult(
    state: next,
    ok: true,
    message:
        'Колонна повернула назад: ${movement.troops.toStringAsFixed(1)} тыс. '
        'к ${state.regions[returnTo]?.name ?? returnTo}, в пути $days дн.',
    movementIds: [retreat.id],
  );
}

/// Продвигает все колонны на один день и доставляет прибывшие войска.
WorldState advanceArmyMovements(WorldState state) {
  if (state.movements.isEmpty) return state;

  final regions = <String, RegionState>{...state.regions};
  final countries = <String, CountryState>{...state.countries};
  final remaining = <ArmyMovement>[];
  final affected = <String>{};
  var changed = false;

  for (final original in state.movements) {
    final country = countries[original.countryId];
    if (country == null || country.collapsed) {
      changed = true;
      continue;
    }
    final currentRegion = regions[original.currentRegionId];
    final atAttackDestination = original.attackOnArrival && original.isComplete;
    if (!original.retreating &&
        !atAttackDestination &&
        (currentRegion == null ||
            currentRegion.controllerId != original.countryId)) {
      changed = true;
      final started = _beginReturnMarch(
        remaining,
        regions,
        countries,
        original,
        state.day,
      );
      if (started) {
        affected.add(original.countryId);
      } else if (!original.toReserve) {
        _returnMovement(regions, countries, original);
        affected.add(original.countryId);
      }
      continue;
    }

    var movement = original;
    var pathIndex = movement.pathIndex;
    var progress = movement.legProgress + movement.speed;
    var replanned = false;

    while (progress >= 1 && pathIndex < movement.path.length - 1) {
      final nextId = movement.path[pathIndex + 1];
      final nextRegion = regions[nextId];
      // Для морского конвоя последний отрезок ведёт на вражеский берег:
      // это не потерянный путь, а цель высадки.
      final enteringAttackTarget =
          movement.attackOnArrival && nextId == movement.destinationRegionId;
      if (!enteringAttackTarget &&
          (nextRegion == null ||
              nextRegion.controllerId != movement.countryId)) {
        final fromId = movement.path[pathIndex];
        final path = findArmyPathInRegions(
          regions,
          movement.countryId,
          fromId,
          movement.destinationRegionId,
        );
        if (path == null) {
          changed = true;
          final started = _beginReturnMarch(
            remaining,
            regions,
            countries,
            movement,
            state.day,
          );
          if (started) {
            affected.add(movement.countryId);
          } else if (!movement.toReserve) {
            _returnMovement(regions, countries, movement);
            affected.add(movement.countryId);
          }
          movement = movement.copyWith(troops: 0);
          break;
        }
        movement = movement.copyWith(path: path, pathIndex: 0, legProgress: 0);
        pathIndex = 0;
        progress = 0;
        replanned = true;
        break;
      }
      pathIndex += 1;
      progress -= 1;
    }

    if (movement.troops <= 0) {
      changed = true;
      continue;
    }
    if (replanned) {
      remaining.add(movement);
      changed = true;
      continue;
    }
    if (pathIndex >= movement.path.length - 1) {
      if (movement.attackOnArrival) {
        // Конвой дошёл до цели и ждёт разрешения высадки в projection.dart.
        // Войска остаются в колонне и не входят в гарнизон автоматически.
        if (pathIndex != movement.pathIndex || movement.legProgress != 0) {
          movement = movement.copyWith(pathIndex: pathIndex, legProgress: 0);
          changed = true;
        }
        remaining.add(movement);
        continue;
      }
      if (movement.toReserve) {
        // Войска вернулись в резерв: они уже не в гарнизоне, поэтому
        // достаточно убрать колонну. Резерв пересчитается сам.
        changed = true;
        continue;
      }
      final destination = regions[movement.destinationRegionId];
      if (destination != null &&
          destination.controllerId == movement.countryId) {
        regions[destination.id] = destination.copyWith(
          troops: destination.troops + movement.troops,
        );
      } else {
        final started = _beginReturnMarch(
          remaining,
          regions,
          countries,
          movement,
          state.day,
        );
        if (started) {
          affected.add(movement.countryId);
        } else if (!movement.toReserve) {
          _returnMovement(regions, countries, movement);
          affected.add(movement.countryId);
        }
      }
      affected.add(movement.countryId);
      changed = true;
      continue;
    }

    if (pathIndex != movement.pathIndex ||
        (progress - movement.legProgress).abs() > 1e-9) {
      movement = movement.copyWith(
        pathIndex: pathIndex,
        legProgress: progress.clamp(0.0, 0.999),
      );
      changed = true;
    }
    remaining.add(movement);
  }

  if (!changed) return state;
  var next = state.copyWith(
    regions: regions,
    countries: countries,
    movements: remaining,
  );
  for (final countryId in affected) {
    next = normalizeArmyDeploymentFor(next, countryId);
  }
  return next;
}

/// Разворачивает колонну домой, не телепортируя войска.
///
/// Возвращает `true`, если войска уже доставлены в свой регион или для них
/// создан обратный марш. `false` — путь назад найти не удалось, вызывающий
/// код сам решает, как вернуть войска.
bool _beginReturnMarch(
  List<ArmyMovement> remaining,
  Map<String, RegionState> regions,
  Map<String, CountryState> countries,
  ArmyMovement movement,
  int day,
) {
  final currentId = movement.currentRegionId;
  var returnTo = movement.originRegionId;
  final origin = regions[returnTo];
  if (origin == null || origin.controllerId != movement.countryId) {
    returnTo = _stagingIn(regions, countries[movement.countryId]) ?? '';
  }
  if (returnTo.isEmpty) return false;
  if (returnTo == currentId) {
    if (movement.toReserve) return true;
    final region = regions[returnTo]!;
    regions[returnTo] = region.copyWith(
      troops: region.troops + movement.troops,
    );
    return true;
  }

  final path = movement.mode == ArmyMoveMode.naval
      ? <String>[currentId, returnTo]
      : _returnPathInRegions(regions, movement.countryId, currentId, returnTo);
  if (path == null || path.length <= 1) return false;

  final days = movement.mode == ArmyMoveMode.naval
      ? math.max(1, (1 / math.max(movement.speed, 0.001)).ceil())
      : math.max(1, path.length - 1);
  remaining.add(
    ArmyMovement(
      id: 'ret|${movement.countryId}|$day|${remaining.length}|${movement.id}',
      countryId: movement.countryId,
      troops: movement.troops,
      originRegionId: currentId,
      destinationRegionId: returnTo,
      path: path,
      speed: movement.mode == ArmyMoveMode.naval ? 1 / days : 1,
      mode: movement.mode,
      startDay: day,
      arrivalDay: day + days,
      toReserve: movement.fromReserve || movement.toReserve,
      retreating: true,
    ),
  );
  return true;
}

/// Путь возврата: стартовый регион может быть уже потерян.
///
/// В отличие от обычного марша, первый регион не обязан принадлежать стране:
/// колонна может отступать с оккупированной земли или с вражеского берега.
List<String>? _returnPathInRegions(
  Map<String, RegionState> regions,
  String countryId,
  String fromId,
  String toId,
) {
  if (fromId == toId) return [fromId];
  final to = regions[toId];
  if (to == null) return null;

  final reverse = <String, List<String>>{};
  for (final region in regions.values) {
    if (region.controllerId != countryId) continue;
    for (final neighborId in region.neighbors) {
      reverse.putIfAbsent(neighborId, () => <String>[]).add(region.id);
    }
  }

  final queue = <String>[fromId];
  var head = 0;
  final previous = <String, String>{};
  final visited = <String>{fromId};
  while (head < queue.length) {
    final currentId = queue[head];
    head += 1;
    final current = regions[currentId];
    final neighbors = <String>{...?current?.neighbors, ...?reverse[currentId]};
    for (final neighborId in neighbors) {
      final neighbor = regions[neighborId];
      if (neighbor == null || neighbor.controllerId != countryId) continue;
      if (!visited.add(neighborId)) continue;
      previous[neighborId] = currentId;
      if (neighborId == toId) {
        final path = <String>[toId];
        var cursor = toId;
        while (cursor != fromId) {
          final parent = previous[cursor];
          if (parent == null) return null;
          path.add(parent);
          cursor = parent;
        }
        return path.reversed.toList(growable: false);
      }
      queue.add(neighborId);
    }
  }
  return null;
}

void _returnMovement(
  Map<String, RegionState> regions,
  Map<String, CountryState> countries,
  ArmyMovement movement,
) {
  final staging = _stagingIn(regions, countries[movement.countryId]);
  if (staging != null) {
    final region = regions[staging]!;
    regions[staging] = region.copyWith(troops: region.troops + movement.troops);
    return;
  }
  final country = countries[movement.countryId];
  if (country == null) return;
  countries[movement.countryId] = country.copyWith(
    army: math.max(0.0, country.army - movement.troops),
  );
}

double _distanceToTarget(
  WorldState state,
  String sourceRegionId,
  String targetRegionId,
) {
  final source = state.regions[sourceRegionId];
  final target = state.regions[targetRegionId];
  if (source == null || target == null) return 999;
  return regionDistance(source, target);
}

class _FrontSource {
  _FrontSource({
    required this.regionId,
    required this.remaining,
    required this.fromReserve,
  });

  final String regionId;
  double remaining;
  final bool fromReserve;
}

String _frontIdFor(String countryId, String warId, List<String> regionIds) {
  return 'front|$countryId|${warId.isEmpty ? 'home' : warId}|'
      '${regionIds.isEmpty ? 'none' : regionIds.first}';
}

bool _sameRegions(List<String> left, Set<String> right) {
  return left.length == right.length && left.every(right.contains);
}

WorldState _withFront(
  WorldState state,
  String countryId,
  List<String> regionIds, {
  String warId = '',
  FrontStance stance = FrontStance.attack,
  double share = 1.0,
  bool keepOtherFronts = false,
  String objectiveRegionId = '',
  String? name,
}) {
  final country = state.countries[countryId];
  if (country == null) return state;
  final frontName =
      name ??
      (warId.isEmpty
          ? 'Фронт ${country.name}'
          : 'Фронт ${country.name} · ${regionIds.length} рег.');
  final id = _frontIdFor(countryId, warId, regionIds);
  final fronts = <Front>[...state.fronts];
  final index = fronts.indexWhere((front) => front.id == id);
  final front = Front(
    id: id,
    countryId: countryId,
    warId: warId,
    name: frontName,
    regionIds: List.unmodifiable(regionIds),
    objectiveRegionId: objectiveRegionId,
    stance: stance,
    share: share.clamp(0.05, 1.0).toDouble(),
    createdDay: index >= 0 ? fronts[index].createdDay : state.day,
    lastOperationDay: index >= 0 ? fronts[index].lastOperationDay : -1,
  );
  if (index >= 0) {
    fronts[index] = front;
  } else {
    fronts.add(front);
  }
  final targetSet = regionIds.toSet();
  if (keepOtherFronts) {
    // Игрок может вести несколько фронтов одной войны: убираем только
    // полностью потерянные, а не все несоприкасающиеся.
    fronts.removeWhere(
      (item) =>
          item.id != id &&
          item.countryId == countryId &&
          item.warId == warId &&
          item.regionIds.every((regionId) {
            final region = state.regions[regionId];
            return region == null || region.controllerId != countryId;
          }),
    );
    // Боевой фронт заменяет «домашний» фронт с тем же ядром: иначе на карте
    // остаётся два одинаковых фронта, и игрок видит дубль.
    if (warId.isNotEmpty) {
      final homeId = _frontIdFor(countryId, '', regionIds);
      fronts.removeWhere(
        (item) =>
            item.id != id &&
            item.countryId == countryId &&
            item.warId.isEmpty &&
            (item.id == homeId || _sameRegions(item.regionIds, targetSet)),
      );
    }
  } else {
    // Прежнее поведение для ИИ: не копим «мёртвые» фронты той же войны,
    // если их регионы больше не пересекаются с новым составом.
    fronts.removeWhere(
      (item) =>
          item.id != id &&
          item.countryId == countryId &&
          item.warId == warId &&
          item.regionIds.toSet().intersection(targetSet).isEmpty &&
          item.lastOperationDay < state.day,
    );
  }
  return state.copyWith(
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        frontRegionIds: List.unmodifiable(regionIds),
        lastFrontDay: state.day,
      ),
    },
    fronts: fronts.take(200).toList(growable: false),
  );
}

/// Все фронты страны.
List<Front> frontsOf(WorldState state, String countryId) {
  final result = state.fronts
      .where((front) => front.countryId == countryId && front.isActive)
      .toList(growable: false);
  result.sort((a, b) {
    final byWar = a.warId.compareTo(b.warId);
    if (byWar != 0) return byWar;
    return a.id.compareTo(b.id);
  });
  return result;
}

/// Привязывает уже объявленный «домашний» фронт страны к войне.
///
/// Войска не переставляются: это только смена приказа, чтобы фронт появился
/// в Штабе войны и мог атаковать. Если фронт уже привязан к другой войне или
/// не соприкасается с противником, состояние не меняется.
WorldState bindDeclaredFrontToWar(
  WorldState state, {
  required String countryId,
  required String warId,
  String objectiveRegionId = '',
}) {
  if (warId.isEmpty) return state;
  final country = state.countries[countryId];
  if (country == null) return state;
  War? war;
  for (final item in state.wars) {
    if (item.id == warId) {
      war = item;
      break;
    }
  }
  if (war == null || !war.involves(countryId)) return state;

  final enemy = war.sideOf(war.opponentLeaderOf(countryId)).toSet();
  final homeFronts = <Front>[
    for (final front in state.fronts)
      if (front.countryId == countryId && front.warId.isEmpty && front.isActive)
        front,
  ];
  if (homeFronts.isEmpty) return state;

  var next = state;
  for (final front in homeFronts) {
    final regionIds =
        front.regionIds
            .where((id) => next.regions[id]?.controllerId == countryId)
            .toList(growable: false)
          ..sort();
    if (regionIds.isEmpty) continue;

    final touchesEnemy = regionIds.any((id) {
      final region = next.regions[id];
      if (region == null) return false;
      return region.neighbors.any(
        (neighborId) => enemy.contains(next.regions[neighborId]?.controllerId),
      );
    });
    if (!touchesEnemy) continue;

    // Уже есть боевой фронт с этим составом — не создаём второй.
    if (next.fronts.any(
      (item) =>
          item.countryId == countryId &&
          item.warId.isNotEmpty &&
          _sameRegions(item.regionIds, regionIds.toSet()),
    )) {
      continue;
    }

    next = _withFront(
      next,
      countryId,
      regionIds,
      warId: warId,
      stance: front.stance,
      share: front.share,
      keepOtherFronts: true,
      objectiveRegionId: objectiveRegionId.isNotEmpty
          ? objectiveRegionId
          : front.objectiveRegionId,
    );
  }
  return next;
}

Front? frontById(WorldState state, String frontId) {
  for (final front in state.fronts) {
    if (front.id == frontId) return front;
  }
  return null;
}

/// Фронт, в который входит регион.
Front? frontForRegion(WorldState state, String countryId, String regionId) {
  for (final front in state.fronts) {
    if (front.countryId == countryId && front.regionIds.contains(regionId)) {
      return front;
    }
  }
  return null;
}

/// Меняет приказ фронта.
WorldState setFrontStance(
  WorldState state,
  String frontId,
  FrontStance stance,
) {
  final fronts = <Front>[
    for (final front in state.fronts)
      if (front.id == frontId) front.copyWith(stance: stance) else front,
  ];
  return state.copyWith(fronts: fronts);
}

/// Войска фронта: гарнизоны его регионов плюс колонны, идущие в них.
double frontTroops(WorldState state, Front front) {
  var total = 0.0;
  final regions = front.regionIds.toSet();
  for (final regionId in regions) {
    final region = state.regions[regionId];
    if (region == null || region.controllerId != front.countryId) continue;
    total += region.troops;
  }
  for (final movement in state.movements) {
    if (movement.countryId != front.countryId) continue;
    if (!regions.contains(movement.destinationRegionId)) continue;
    total += movement.troops;
  }
  return total;
}

/// Сколько дней фронт не получает пополнение после отступления.
const int frontRetreatCooldownDays = 7;

/// Доля войск, которая уходит в тыл при отступлении.
const double frontRetreatShare = 0.65;

/// Отводит фронт в тыл: войска идут маршем в резерв, а не телепортируются.
///
/// Часть гарнизона остаётся как заслон, чтобы противник не занял регионы
/// бесплатно. Отступление не отменяет войну и не снимает оккупацию — это
/// именно сохранение армии, когда фронт разгромлен.
ArmyOrderResult retreatFront(
  WorldState state,
  String frontId, {
  double share = frontRetreatShare,
}) {
  final front = frontById(state, frontId);
  if (front == null) {
    return ArmyOrderResult(state: state, ok: false, message: 'Фронт не найден');
  }
  final country = state.countries[front.countryId];
  if (country == null || country.collapsed || !country.sovereign) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Страна не может отступать',
    );
  }
  final destinationId = stagingRegionFor(state, front.countryId);
  if (destinationId == null) {
    return ArmyOrderResult(
      state: state,
      ok: false,
      message: 'Нет своего региона для сбора отступающих',
    );
  }
  final shareClamped = share.clamp(0.2, 0.95).toDouble();
  var next = setFrontStance(state, front.id, FrontStance.withdraw);
  final movementIds = <String>[];
  var moved = 0.0;
  final regions = front.regionIds.toList(growable: false)..sort();
  for (final regionId in regions) {
    if (regionId == destinationId) continue;
    final region = next.regions[regionId];
    if (region == null || region.controllerId != front.countryId) continue;
    if (region.troops <= 0.5) continue;
    final amount = (region.troops * shareClamped).clamp(0.1, region.troops);
    if (amount <= 0.1) continue;
    final result = orderArmyMove(
      next,
      countryId: front.countryId,
      sourceRegionId: regionId,
      targetRegionId: destinationId,
      troops: amount,
      toReserve: true,
      ignoreDailyLimit: true,
      consumeStaff: false,
    );
    if (!result.ok) continue;
    next = result.state;
    movementIds.addAll(result.movementIds);
    moved += amount;
  }
  if (moved <= 0.1) {
    return ArmyOrderResult(
      state: next,
      ok: false,
      message: 'Войска уже в тылу или пути нет',
    );
  }
  next = next.copyWith(
    warningDays: {
      ...next.warningDays,
      'retreat|${front.countryId}|${front.warId}': next.day,
    },
  );
  return ArmyOrderResult(
    state: next,
    ok: true,
    message:
        'Фронт отходит: ${moved.toStringAsFixed(1)} тыс. '
        'в резерв, в пути ${movementIds.length} колонн.',
    movementIds: movementIds,
  );
}

/// Проверяет, идёт ли сейчас отступление фронта этой страны.
bool frontIsRetreating(WorldState state, String countryId, String warId) {
  final day = state.warningDays['retreat|$countryId|$warId'];
  if (day == null) return false;
  return state.day - day < frontRetreatCooldownDays;
}

RegionState? frontSourceForTarget(
  WorldState state,
  Front front,
  String targetRegionId,
) {
  RegionState? source;
  for (final regionId in front.regionIds) {
    final region = state.regions[regionId];
    if (region == null) continue;
    if (region.controllerId != front.countryId) continue;
    if (region.troops <= 0) continue;
    if (region.isOccupied && !region.isConsolidated) continue;
    if (!region.neighbors.contains(targetRegionId)) continue;
    if (source == null || region.troops > source.troops) {
      source = region;
    }
  }
  return source;
}

/// Регионы противника, которые фронт может атаковать прямо сейчас.
List<RegionState> frontAttackTargets(WorldState state, Front front) {
  War? war;
  for (final item in state.wars) {
    if (item.id == front.warId) {
      war = item;
      break;
    }
  }
  if (war == null) return const [];
  final enemy = war.sideOf(war.opponentLeaderOf(front.countryId)).toSet();
  final regions = front.regionIds.toSet();
  final result = <RegionState>[];
  final seen = <String>{};
  for (final regionId in regions) {
    final region = state.regions[regionId];
    if (region == null || region.controllerId != front.countryId) continue;
    for (final neighborId in region.neighbors) {
      final target = state.regions[neighborId];
      if (target == null || !enemy.contains(target.controllerId)) continue;
      if (!seen.add(target.id)) continue;
      result.add(target);
    }
  }
  result.sort((a, b) => b.gdp.compareTo(a.gdp));
  return result;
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
