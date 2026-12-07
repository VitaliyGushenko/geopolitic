import 'models.dart';

/// Меняет доверие страны [countryId] к [otherId].
WorldState adjustTrust(
  WorldState state,
  String countryId,
  String otherId,
  int delta,
) {
  if (countryId == otherId) return state;
  final country = state.countries[countryId];
  if (country == null) return state;
  final trust = <String, int>{...country.memory.trust};
  trust[otherId] = ((trust[otherId] ?? 0) + delta).clamp(-100, 100);
  return state.copyWith(
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        memory: country.memory.copyWith(trust: trust),
      ),
    },
  );
}

/// Меняет обиду страны [countryId] на [otherId].
WorldState adjustGrudge(
  WorldState state,
  String countryId,
  String otherId,
  int delta,
) {
  if (countryId == otherId) return state;
  final country = state.countries[countryId];
  if (country == null) return state;
  final grudges = <String, int>{...country.memory.grudges};
  grudges[otherId] = ((grudges[otherId] ?? 0) + delta).clamp(0, 100);
  return state.copyWith(
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        memory: country.memory.copyWith(grudges: grudges),
      ),
    },
  );
}

/// Запоминает начало войны обеими сторонами.
WorldState rememberWarStart(
  WorldState state,
  String attackerId,
  String defenderId,
) {
  var next = adjustGrudge(state, defenderId, attackerId, 30);
  next = adjustGrudge(next, attackerId, defenderId, 8);
  next = adjustTrust(next, defenderId, attackerId, -25);
  next = adjustTrust(next, attackerId, defenderId, -10);
  final attacker = next.countries[attackerId];
  final defender = next.countries[defenderId];
  if (attacker == null || defender == null) return next;
  return next.copyWith(
    countries: {
      ...next.countries,
      attackerId: attacker.copyWith(
        memory: attacker.memory.copyWith(lastWarDay: state.day),
      ),
      defenderId: defender.copyWith(
        memory: defender.memory.copyWith(lastWarDay: state.day),
      ),
    },
  );
}

/// Запоминает итог войны.
WorldState rememberWarEnd(
  WorldState state,
  String winnerId,
  String loserId,
) {
  var next = adjustGrudge(state, loserId, winnerId, 35);
  next = adjustTrust(next, loserId, winnerId, -20);
  next = adjustTrust(next, winnerId, loserId, 5);
  final winner = next.countries[winnerId];
  final loser = next.countries[loserId];
  if (winner == null || loser == null) return next;
  return next.copyWith(
    countries: {
      ...next.countries,
      winnerId: winner.copyWith(
        memory: winner.memory.copyWith(
          warWins: winner.memory.warWins + 1,
        ),
      ),
      loserId: loser.copyWith(
        memory: loser.memory.copyWith(
          warLosses: loser.memory.warLosses + 1,
        ),
      ),
    },
  );
}

/// Меняет международную репутацию страны.
WorldState adjustReputation(
  WorldState state,
  String countryId,
  double delta,
) {
  final country = state.countries[countryId];
  if (country == null) return state;
  return state.copyWith(
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        reputation: (country.reputation + delta).clamp(0.0, 100.0),
      ),
    },
  );
}

/// Запоминает нарушение договора.
WorldState rememberBetrayal(
  WorldState state,
  String betrayerId,
  String victimId,
) {
  var next = adjustTrust(state, victimId, betrayerId, -40);
  next = adjustGrudge(next, victimId, betrayerId, 40);
  next = adjustReputation(next, betrayerId, -15);
  final victim = next.countries[victimId];
  if (victim == null) return next;
  return next.copyWith(
    countries: {
      ...next.countries,
      victimId: victim.copyWith(
        memory: victim.memory.copyWith(
          brokenTreaties: victim.memory.brokenTreaties + 1,
        ),
      ),
    },
  );
}

/// Итоговое отношение с учётом доверия и старых обид.
int relationWithMemory(WorldState state, String fromId, String toId, int base) {
  final from = state.countries[fromId];
  if (from == null) return base;
  final memoryShift = from.memory.trustOf(toId) ~/ 4;
  final grudgeShift = from.memory.grudgeOf(toId) ~/ 5;
  return (base + memoryShift - grudgeShift).clamp(-100, 100);
}

/// Постепенное затухание доверия и обид.
///
/// Без него одна война создаёт вечную вражду, и мир застревает в
/// бесконечных повторных конфликтах. Доверие возвращается к нулю быстрее,
/// обида — медленнее.
WorldState decayMemories(WorldState state) {
  if (state.day % 10 != 0) return state;
  var changed = false;
  final countries = <String, CountryState>{...state.countries};
  for (final entry in state.countries.entries) {
    final country = entry.value;
    final memory = country.memory;
    var localChanged = false;
    final trust = <String, int>{};
    memory.trust.forEach((id, value) {
      if (value == 0) {
        trust[id] = 0;
        return;
      }
      trust[id] = value > 0 ? value - 1 : value + 1;
      localChanged = true;
    });
    final grudges = <String, int>{};
    memory.grudges.forEach((id, value) {
      final next = value > 0 ? value - 1 : 0;
      if (next != value) localChanged = true;
      if (next > 0) grudges[id] = next;
    });
    if (!localChanged) continue;
    countries[entry.key] = country.copyWith(
      memory: memory.copyWith(trust: trust, grudges: grudges),
    );
    changed = true;
  }
  return changed ? state.copyWith(countries: countries) : state;
}
