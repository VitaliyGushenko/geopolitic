import 'dart:math' as math;

import 'models.dart';

/// Сколько казны в день стоит содержание тысячи пленных.
const double powUpkeepPerThousand = 0.0002;

/// Сколько платит страна происхождения за выкуп тысячи пленных.
const double powRansomPerThousand = 0.5;

/// Сколько стоит улучшение условий на тысячу пленных.
const double powImproveCostPerThousand = 0.02;

/// Насколько улучшаются условия за одну операцию.
const double powImproveCondition = 15;

/// Какая доля освобождённых возвращается в армию сразу.
const double powReleaseArmyShare = 0.30;

/// Какая доля освобождённых возвращается в людские ресурсы, млн.
const double powReleaseManpowerShare = 0.0003;

/// Результат политического решения по пленным.
class PowActionResult {
  const PowActionResult({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

/// Шанс взять пленного из потерь проигравшей стороны.
///
/// Окружение и мобильность повышают шанс, укрепления и технологическое
/// преимущество противника — понижают. Итог всегда в диапазоне 3–50%.
double powCaptureRate({
  required WorldState state,
  required RegionState region,
  required CountryState winner,
  required CountryState loser,
  required Set<String> winnerSide,
}) {
  final encirclement = powEncirclement(state, region, winnerSide);
  final mobility = ((winner.tech - loser.tech) / 5).clamp(0.0, 1.0);
  final loserTechEdge = ((loser.tech - winner.tech) / 5).clamp(0.0, 1.0);
  final fortification = region.fortification.clamp(0.0, 5.0);
  final rate =
      0.12 +
      0.18 * encirclement +
      0.10 * mobility -
      0.08 * fortification -
      0.05 * loserTechEdge;
  return rate.clamp(0.03, 0.50).toDouble();
}

/// Доля соседних регионов, которые уже контролирует победитель.
double powEncirclement(
  WorldState state,
  RegionState region,
  Set<String> winnerSide,
) {
  if (region.neighbors.isEmpty) return 0;
  var controlled = 0;
  for (final id in region.neighbors) {
    final neighbor = state.regions[id];
    if (neighbor != null && winnerSide.contains(neighbor.controllerId)) {
      controlled += 1;
    }
  }
  return controlled / region.neighbors.length;
}

/// Начисляет пленных за бой: победитель берёт их из потерь проигравшего.
///
/// Возвращает новое состояние и число захваченных тысяч человек.
({WorldState state, double count}) capturePowsAfterBattle(
  WorldState state, {
  required War war,
  required RegionState region,
  required CountryState attacker,
  required CountryState defender,
  required bool attackerWon,
  required double loserLosses,
  required int day,
}) {
  if (!loserLosses.isFinite || loserLosses <= 0) {
    return (state: state, count: 0);
  }
  final winner = attackerWon ? attacker : defender;
  final loser = attackerWon ? defender : attacker;
  final winnerSide = war.sideOf(winner.id).toSet();
  final rate = powCaptureRate(
    state: state,
    region: region,
    winner: winner,
    loser: loser,
    winnerSide: winnerSide,
  );
  final count = math.max(0.0, loserLosses * rate);
  if (count <= 0.001) return (state: state, count: 0);
  final officers = math.max(1, (count * 0.02).round());
  return (
    state: addPows(
      state,
      holderId: winner.id,
      originId: loser.id,
      count: count,
      officers: officers,
      day: day,
    ),
    count: count,
  );
}

/// Добавляет пленных в существующую когорту или создаёт новую.
WorldState addPows(
  WorldState state, {
  required String holderId,
  required String originId,
  required double count,
  required int officers,
  required int day,
}) {
  if (!count.isFinite || count <= 0.001) return state;
  final pows = <PowCohort>[...state.pows];
  final index = pows.indexWhere(
    (cohort) => cohort.holderId == holderId && cohort.originId == originId,
  );
  if (index >= 0) {
    final existing = pows[index];
    pows[index] = existing.copyWith(
      count: existing.count + count,
      officers: existing.officers + math.max(0, officers),
    );
  } else {
    pows.add(
      PowCohort(
        id: 'pow|$holderId|$originId|$day|${state.pows.length}',
        holderId: holderId,
        originId: originId,
        count: count,
        officers: math.max(0, officers),
        sinceDay: day,
      ),
    );
  }
  return state.copyWith(pows: pows.take(200).toList(growable: false));
}

/// Сколько пленных держит [holderId], опционально только из заданных стран.
double powsHeldBy(WorldState state, String holderId, {Set<String>? origins}) {
  var total = 0.0;
  for (final cohort in state.pows) {
    if (cohort.holderId != holderId) continue;
    if (origins != null && !origins.contains(cohort.originId)) continue;
    total += cohort.count;
  }
  return total;
}

/// Сколько пленных взято из страны [originId], опционально только заданными
/// держателями.
double powsTakenFrom(
  WorldState state,
  String originId, {
  Set<String>? holders,
}) {
  var total = 0.0;
  for (final cohort in state.pows) {
    if (cohort.originId != originId) continue;
    if (holders != null && !holders.contains(cohort.holderId)) continue;
    total += cohort.count;
  }
  return total;
}

/// Дневное содержание всех пленных страны.
double powDailyUpkeepFor(WorldState state, String holderId) =>
    powsHeldBy(state, holderId) * powUpkeepPerThousand;

/// Стоимость улучшения условий для всех пленных страны.
double powImproveCostFor(WorldState state, String holderId) =>
    powsHeldBy(state, holderId) * powImproveCostPerThousand;

/// Цена выкупа конкретной группы.
double powRansomPriceFor(PowCohort cohort) =>
    cohort.count * powRansomPerThousand;

/// Средние условия содержания пленных страны.
double powAverageCondition(WorldState state, String holderId) {
  var total = 0.0;
  var weighted = 0.0;
  for (final cohort in state.pows) {
    if (cohort.holderId != holderId) continue;
    total += cohort.count;
    weighted += cohort.count * cohort.condition;
  }
  return total <= 0 ? 0 : weighted / total;
}

/// Ежедневное содержание, условия, давление и репутация по пленным.
///
/// Давление считается по своим солдатам, которые находятся в плену
/// у других стран.
WorldState advancePowDay(WorldState state) {
  final countries = <String, CountryState>{...state.countries};
  final pows = <PowCohort>[...state.pows];
  final returns = <PowReturn>[];

  for (final item in state.powReturns) {
    final country = countries[item.countryId];
    if (country != null && !country.collapsed) {
      countries[item.countryId] = country.copyWith(
        army: country.army + item.armyPerDay,
        manpower: country.manpower + item.manpowerPerDay,
      );
    }
    if (item.daysLeft > 1) {
      returns.add(item.copyWith(daysLeft: item.daysLeft - 1));
    }
  }

  if (pows.isNotEmpty) {
    final indexesByHolder = <String, List<int>>{};
    for (var index = 0; index < pows.length; index += 1) {
      indexesByHolder.putIfAbsent(pows[index].holderId, () => []).add(index);
    }

    for (final entry in indexesByHolder.entries) {
      final holder = countries[entry.key];
      if (holder == null || holder.collapsed) continue;
      final indexes = entry.value;
      final total = indexes.fold<double>(
        0,
        (sum, index) => sum + pows[index].count,
      );
      final upkeep = total * powUpkeepPerThousand;
      final canPay = holder.treasury + 1e-9 >= upkeep;
      var conditionDeficit = 0.0;
      for (final index in indexes) {
        final cohort = pows[index];
        final condition = canPay
            ? (cohort.condition + 0.4).clamp(0.0, 100.0)
            : (cohort.condition - 2.0).clamp(0.0, 100.0);
        pows[index] = cohort.copyWith(condition: condition);
        conditionDeficit += cohort.count * (50 - condition).clamp(0.0, 50.0);
      }
      final reputationPenalty = conditionDeficit * 0.0001;
      final stabilityPenalty = conditionDeficit * 0.00005;
      countries[entry.key] = holder.copyWith(
        treasury: canPay ? math.max(0.0, holder.treasury - upkeep) : 0.0,
        reputation: (holder.reputation - reputationPenalty).clamp(0.0, 100.0),
        stability: (holder.stability - stabilityPenalty).clamp(0.0, 100.0),
        legitimacy: (holder.legitimacy - stabilityPenalty * 0.5).clamp(
          0.0,
          100.0,
        ),
      );
    }
  }

  final heldByOrigin = <String, double>{};
  for (final cohort in pows) {
    if (cohort.holderId == cohort.originId) continue;
    heldByOrigin[cohort.originId] =
        (heldByOrigin[cohort.originId] ?? 0) + cohort.count;
  }

  for (final country in [...countries.values]) {
    final held = heldByOrigin[country.id] ?? 0;
    final pressure = (held / math.max(country.army + held, 1) * 100).clamp(
      0.0,
      100.0,
    );
    final stability = (country.stability - pressure * 0.02).clamp(0.0, 100.0);
    final legitimacy = (country.legitimacy - pressure * 0.015).clamp(
      0.0,
      100.0,
    );
    if (pressure > 0 ||
        (country.powPressure - pressure).abs() > 1e-9 ||
        stability != country.stability ||
        legitimacy != country.legitimacy) {
      countries[country.id] = country.copyWith(
        powPressure: pressure,
        stability: stability,
        legitimacy: legitimacy,
      );
    }
  }

  return state.copyWith(pows: pows, countries: countries, powReturns: returns);
}

/// Освобождает пленных страны [originId] без выкупа.
PowActionResult releasePows(
  WorldState state, {
  required String holderId,
  required String originId,
  double? amount,
}) {
  final holder = state.countries[holderId];
  if (holder == null || holder.collapsed) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Страна не может освобождать пленных',
    );
  }
  final cohort = _cohortFor(state, holderId, originId);
  if (cohort == null) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Пленных этой страны нет',
    );
  }
  final released = (amount ?? cohort.count).clamp(0.0, cohort.count);
  if (released <= 0.001) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Нужно выбрать количество пленных',
    );
  }

  final pows = <PowCohort>[...state.pows];
  final index = pows.indexWhere(
    (item) => item.holderId == holderId && item.originId == originId,
  );
  if (released >= cohort.count - 1e-9) {
    pows.removeAt(index);
  } else {
    pows[index] = cohort.copyWith(count: cohort.count - released);
  }

  final countries = <String, CountryState>{...state.countries};
  countries[holderId] = holder.copyWith(
    reputation: (holder.reputation + (released * 0.15).clamp(0.5, 8.0)).clamp(
      0.0,
      100.0,
    ),
  );
  final origin = countries[originId];
  if (origin != null) {
    countries[originId] = origin.copyWith(
      army: origin.army + released * powReleaseArmyShare,
      manpower: origin.manpower + released * powReleaseManpowerShare,
    );
  }

  return PowActionResult(
    state: state.copyWith(pows: pows, countries: countries),
    ok: true,
    message:
        'Освобождено ${released.toStringAsFixed(1)} тыс. пленных '
        'из ${origin?.name ?? originId}.',
  );
}

/// Продаёт пленных стране происхождения за выкуп.
PowActionResult ransomPows(
  WorldState state, {
  required String holderId,
  required String originId,
  double? amount,
}) {
  final holder = state.countries[holderId];
  final origin = state.countries[originId];
  if (holder == null || holder.collapsed) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Страна не может продавать пленных',
    );
  }
  if (origin == null || origin.collapsed) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Страна происхождения пленных недоступна',
    );
  }
  final cohort = _cohortFor(state, holderId, originId);
  if (cohort == null) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Пленных этой страны нет',
    );
  }
  final released = (amount ?? cohort.count).clamp(0.0, cohort.count);
  if (released <= 0.001) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Нужно выбрать количество пленных',
    );
  }
  final price = released * powRansomPerThousand;
  if (origin.treasury + 1e-9 < price) {
    return PowActionResult(
      state: state,
      ok: false,
      message:
          'В казне ${origin.name} не хватает на выкуп: '
          '${origin.treasury.toStringAsFixed(1)} из '
          '${price.toStringAsFixed(1)} млрд',
    );
  }

  final pows = <PowCohort>[...state.pows];
  final index = pows.indexWhere(
    (item) => item.holderId == holderId && item.originId == originId,
  );
  if (released >= cohort.count - 1e-9) {
    pows.removeAt(index);
  } else {
    pows[index] = cohort.copyWith(count: cohort.count - released);
  }

  final countries = <String, CountryState>{...state.countries};
  countries[holderId] = holder.copyWith(treasury: holder.treasury + price);
  countries[originId] = origin.copyWith(
    treasury: math.max(0.0, origin.treasury - price),
    army: origin.army + released * powReleaseArmyShare,
    manpower: origin.manpower + released * powReleaseManpowerShare,
  );

  return PowActionResult(
    state: state.copyWith(pows: pows, countries: countries),
    ok: true,
    message:
        'Выкуп: ${released.toStringAsFixed(1)} тыс. пленных '
        'за ${price.toStringAsFixed(1)} млрд.',
  );
}

/// Улучшает условия содержания всех пленных страны.
PowActionResult improvePowConditions(
  WorldState state, {
  required String holderId,
}) {
  final holder = state.countries[holderId];
  if (holder == null || holder.collapsed) {
    return PowActionResult(
      state: state,
      ok: false,
      message: 'Страна не может улучшить условия',
    );
  }
  final indexes = <int>[];
  var total = 0.0;
  for (var index = 0; index < state.pows.length; index += 1) {
    final cohort = state.pows[index];
    if (cohort.holderId != holderId) continue;
    indexes.add(index);
    total += cohort.count;
  }
  if (indexes.isEmpty || total <= 0.001) {
    return PowActionResult(state: state, ok: false, message: 'Пленных нет');
  }
  final cost = total * powImproveCostPerThousand;
  if (holder.treasury + 1e-9 < cost) {
    return PowActionResult(
      state: state,
      ok: false,
      message:
          'Не хватает средств: нужно ${cost.toStringAsFixed(1)} млрд, '
          'в казне ${holder.treasury.toStringAsFixed(1)}',
    );
  }

  final pows = <PowCohort>[...state.pows];
  for (final index in indexes) {
    final cohort = pows[index];
    pows[index] = cohort.copyWith(
      condition: (cohort.condition + powImproveCondition).clamp(0.0, 100.0),
    );
  }
  final countries = <String, CountryState>{...state.countries};
  countries[holderId] = holder.copyWith(
    treasury: math.max(0.0, holder.treasury - cost),
  );

  return PowActionResult(
    state: state.copyWith(pows: pows, countries: countries),
    ok: true,
    message:
        'Условия содержания улучшены: '
        '+${powImproveCondition.toStringAsFixed(0)} к состоянию '
        '${total.toStringAsFixed(1)} тыс. пленных за '
        '${cost.toStringAsFixed(1)} млрд.',
  );
}

/// Планирует возврат бывших пленных в армию и людские ресурсы за 30 дней.
WorldState schedulePowReturn(
  WorldState state,
  String countryId,
  double count, {
  int days = 30,
}) {
  if (!count.isFinite || count <= 0.001) return state;
  final horizon = days.clamp(1, 120);
  final item = PowReturn(
    id: 'pow-return|$countryId|${state.day}|${state.powReturns.length}',
    countryId: countryId,
    armyPerDay: count * 0.5 / horizon,
    manpowerPerDay: count * 0.0008 / horizon,
    daysLeft: horizon,
  );
  return state.copyWith(
    powReturns: [...state.powReturns, item].take(200).toList(growable: false),
  );
}

/// Обменивает пленных между двумя странами и планирует их возврат.
WorldState exchangePows(
  WorldState state, {
  required String aId,
  required String bId,
  required double aReceivesFromB,
  required double bReceivesFromA,
}) {
  final aReceives = math.min(
    math.max(0.0, aReceivesFromB),
    powsHeldBy(state, bId, origins: {aId}),
  );
  final bReceives = math.min(
    math.max(0.0, bReceivesFromA),
    powsHeldBy(state, aId, origins: {bId}),
  );
  if (aReceives <= 0.001 && bReceives <= 0.001) return state;

  var next = _removePowCount(
    state,
    holderId: bId,
    originId: aId,
    amount: aReceives,
  );
  next = _removePowCount(next, holderId: aId, originId: bId, amount: bReceives);
  next = schedulePowReturn(next, aId, aReceives);
  next = schedulePowReturn(next, bId, bReceives);
  return next;
}

WorldState _removePowCount(
  WorldState state, {
  required String holderId,
  required String originId,
  required double amount,
}) {
  if (amount <= 0.001) return state;
  final pows = <PowCohort>[...state.pows];
  final index = pows.indexWhere(
    (item) => item.holderId == holderId && item.originId == originId,
  );
  if (index < 0) return state;
  final cohort = pows[index];
  if (amount >= cohort.count - 1e-9) {
    pows.removeAt(index);
  } else {
    pows[index] = cohort.copyWith(count: cohort.count - amount);
  }
  return state.copyWith(pows: pows);
}

PowCohort? _cohortFor(WorldState state, String holderId, String originId) {
  for (final cohort in state.pows) {
    if (cohort.holderId == holderId && cohort.originId == originId) {
      return cohort;
    }
  }
  return null;
}
