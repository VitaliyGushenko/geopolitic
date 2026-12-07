import 'dart:math' as math;

import 'models.dart';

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
