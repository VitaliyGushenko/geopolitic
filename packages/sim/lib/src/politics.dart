import 'dart:math' as math;

import 'models.dart';
import 'rng.dart';

const Set<String> _democracies = {
  'USA',
  'CAN',
  'GBR',
  'FRA',
  'DEU',
  'ITA',
  'ESP',
  'PRT',
  'NLD',
  'BEL',
  'LUX',
  'DNK',
  'NOR',
  'ISL',
  'SWE',
  'FIN',
  'IRL',
  'AUT',
  'CHE',
  'JPN',
  'KOR',
  'AUS',
  'NZL',
  'IND',
  'BRA',
  'ARG',
  'CHL',
  'URY',
  'ZAF',
  'ISR',
  'TWN',
  'CZE',
  'POL',
  'EST',
  'LVA',
  'LTU',
  'SVN',
  'HRV',
  'GRC',
  'BGR',
  'ROU',
  'SVK',
};

const Set<String> _authoritarian = {
  'RUS',
  'CHN',
  'PRK',
  'IRN',
  'SAU',
  'ARE',
  'QAT',
  'KWT',
  'BHR',
  'OMN',
  'BLR',
  'VEN',
  'CUB',
  'SYR',
  'TKM',
  'UZB',
  'TJK',
  'AZE',
  'ERI',
  'MMR',
  'AFG',
  'KHM',
};

GovernmentType governmentFor(String countryId) {
  if (_democracies.contains(countryId)) return GovernmentType.democracy;
  if (_authoritarian.contains(countryId)) return GovernmentType.authoritarian;
  return GovernmentType.hybrid;
}

enum PoliticalAction {
  antiCorruption('Антикоррупционная кампания'),
  elitePatronage('Поддержка элит'),
  publicCampaign('Публичная кампания');

  const PoliticalAction(this.label);

  final String label;
}

class PoliticalActionOutcome {
  const PoliticalActionOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

double politicalActionCostFor(
  WorldState state,
  String countryId,
  PoliticalAction action,
) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  final share = switch (action) {
    PoliticalAction.antiCorruption => 0.0008,
    PoliticalAction.elitePatronage => 0.0005,
    PoliticalAction.publicCampaign => 0.0006,
  };
  return math.max(0.001, country.gdp * share);
}

double politicalActionCost(WorldState state, PoliticalAction action) =>
    politicalActionCostFor(state, state.playerCountryId, action);

PoliticalActionOutcome performPoliticalAction(
  WorldState state,
  PoliticalAction action,
) => performPoliticalActionFor(
  state,
  state.playerCountryId,
  action,
  withNews: true,
);

PoliticalActionOutcome performPoliticalActionFor(
  WorldState state,
  String countryId,
  PoliticalAction action, {
  bool withNews = false,
}) {
  final country = state.countries[countryId];
  if (country == null) {
    return PoliticalActionOutcome(
      state: state,
      ok: false,
      message: 'Страна не найдена',
    );
  }
  final cost = politicalActionCostFor(state, countryId, action);
  if (country.treasury < cost) {
    return PoliticalActionOutcome(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств',
    );
  }

  final updated = switch (action) {
    PoliticalAction.antiCorruption => country.copyWith(
      corruption: (country.corruption - 8).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 3).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 2).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
    ),
    PoliticalAction.elitePatronage => country.copyWith(
      eliteSupport: (country.eliteSupport + 8).clamp(0.0, 100.0),
      corruption: (country.corruption + 4).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy - 1).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
    ),
    PoliticalAction.publicCampaign => country.copyWith(
      legitimacy: (country.legitimacy + 5).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 1).clamp(0.0, 100.0),
      corruption: (country.corruption - 1).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
    ),
  };

  var next = state.copyWith(
    countries: {...state.countries, countryId: updated},
  );
  if (withNews) {
    next = next.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: action.label,
          body:
              '${updated.name}: ${action.label.toLowerCase()} обошлась в '
              '${cost.toStringAsFixed(2)} млрд.',
          type: 'politics',
          importance: NewsImportance.normal,
        ),
        ...next.news,
      ].take(80).toList(growable: false),
    );
  }
  return PoliticalActionOutcome(
    state: next,
    ok: true,
    message: '${action.label}: выполнено.',
  );
}

const int politicalCrisisCooldownDays = 180;
const int politicalCrisisEscalationDays = 7;
const int politicalCrisisDurationDays = 21;

PoliticalCrisis? politicalCrisisOf(WorldState state, String countryId) {
  for (final crisis in state.crises) {
    if (crisis.countryId == countryId) return crisis;
  }
  return null;
}

double politicalCrisisSeverity(WorldState state, String countryId) =>
    politicalCrisisOf(state, countryId)?.severity ?? 0;

/// Насколько страна близка к политическому кризису: 0–100.
double politicalCrisisPressure(WorldState state, CountryState country) {
  var pressure = 0.0;
  if (country.legitimacy < 40) pressure += (40 - country.legitimacy) * 1.2;
  if (country.stability < 45) pressure += 45 - country.stability;
  if (country.corruption > 55) pressure += (country.corruption - 55) * 0.6;
  if (country.eliteSupport < 35) pressure += (35 - country.eliteSupport) * 0.9;
  if (state.wars.any((war) => war.involves(country.id))) pressure += 12;
  if (country.revanchism > 50) pressure += (country.revanchism - 50) * 0.12;
  if (country.government == GovernmentType.democracy) pressure -= 6;
  if (country.government == GovernmentType.authoritarian) pressure += 4;
  return pressure.clamp(0.0, 100.0).toDouble();
}

PoliticalCrisisCause politicalCrisisCauseFor(
  WorldState state,
  CountryState country,
) {
  if (state.wars.any((war) => war.involves(country.id))) {
    return PoliticalCrisisCause.war;
  }
  if (country.corruption >= 60) return PoliticalCrisisCause.corruption;
  if (country.eliteSupport < 30) return PoliticalCrisisCause.repression;
  if (country.legitimacy < 30) return PoliticalCrisisCause.legitimacy;
  return PoliticalCrisisCause.inequality;
}

/// Начать политический кризис вручную: используется тиком и тестами.
WorldState beginPoliticalCrisis(
  WorldState state,
  String countryId, {
  PoliticalCrisisCause? cause,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed) return state;
  if (politicalCrisisOf(state, countryId) != null) return state;

  final pressure = politicalCrisisPressure(state, country);
  final crisis = PoliticalCrisis(
    countryId: countryId,
    startDay: state.day,
    stage: PoliticalCrisisStage.protests,
    severity: pressure.clamp(30.0, 85.0).toDouble(),
    cause: cause ?? politicalCrisisCauseFor(state, country),
  );
  final updated = country.copyWith(lastCrisisDay: state.day);
  return state.copyWith(
    countries: {...state.countries, countryId: updated},
    crises: [...state.crises, crisis],
    news: [
      NewsItem(
        day: state.day,
        title: 'Протесты',
        body:
            '${country.name}: ${crisis.cause.label.toLowerCase()} вывела людей '
            'на улицы. Начался политический кризис.',
        type: 'politics',
        importance: NewsImportance.major,
      ),
      ...state.news,
    ].take(80).toList(growable: false),
  );
}

WorldState advanceInternalPolitics(WorldState state) {
  final countries = <String, CountryState>{...state.countries};
  Map<String, RegionState>? regions;
  var news = state.news;
  var crises = <PoliticalCrisis>[...state.crises];
  var changed = false;

  for (final entry in state.countries.entries) {
    final country = state.countries[entry.key];
    if (country == null || country.collapsed) continue;

    var elite = country.eliteSupport;
    if (country.corruption > 50) elite -= 0.01;
    if (country.corruption < 20) elite += 0.003;
    if (country.legitimacy > 60) elite += 0.005;
    if (country.legitimacy < 30) elite -= 0.01;
    if (country.stability < 35) elite -= 0.01;
    if (country.stability > 70) elite += 0.003;
    if (country.socialShare < 0.08) elite -= 0.005;
    if (country.taxRate > 0.35) elite -= 0.005;
    elite = elite.clamp(0.0, 100.0);
    var current = country.copyWith(eliteSupport: elite);

    if (current.government == GovernmentType.democracy &&
        state.day - current.lastElectionDay >= 365) {
      final election = _runElection(state, current);
      current = election.$1;
      news = [election.$2, ...news].take(80).toList(growable: false);
    }

    var crisisIndex = crises.indexWhere(
      (crisis) => crisis.countryId == current.id,
    );
    var crisis = crisisIndex >= 0 ? crises[crisisIndex] : null;

    // Новый кризис начинается только у ИИ и только при высоком давлении.
    if (current.id != state.playerCountryId &&
        crisis == null &&
        (current.lastCrisisDay < 0 ||
            state.day - current.lastCrisisDay >=
                politicalCrisisCooldownDays)) {
      final pressure = politicalCrisisPressure(state, current);
      if (pressure >= 50) {
        final chance = ((pressure - 40) / 1200).clamp(0.0, 0.06);
        if (random01(
              state.seed,
              state.day,
              'crisis-start|${current.id}',
            ) <
            chance) {
          final started = beginPoliticalCrisis(
            state.copyWith(
              countries: {...countries, current.id: current},
              crises: crises,
              news: news,
            ),
            current.id,
          );
          current = started.countries[current.id]!;
          crises = [...started.crises];
          news = started.news;
          crisisIndex = crises.indexWhere(
            (item) => item.countryId == current.id,
          );
          crisis = crisisIndex >= 0 ? crises[crisisIndex] : null;
          changed = true;
        }
      }
    }

    if (crisis != null) {
      final age = state.day - crisis.startDay;
      final pressure = politicalCrisisPressure(state, current);
      var stage = crisis.stage;
      var severity = (crisis.severity +
              0.3 +
              math.max(0.0, pressure - 40) * 0.02)
          .clamp(0.0, 100.0)
          .toDouble();

      if (stage == PoliticalCrisisStage.protests &&
          age >= politicalCrisisEscalationDays) {
        stage = PoliticalCrisisStage.crisis;
        current = current.copyWith(
          stability: (current.stability - 4).clamp(0.0, 100.0),
          legitimacy: (current.legitimacy - 3).clamp(0.0, 100.0),
          eliteSupport: (current.eliteSupport - 2).clamp(0.0, 100.0),
        );
        news = [
          NewsItem(
            day: state.day,
            title: 'Политический кризис',
            body:
                '${current.name}: протесты переросли в политический кризис. '
                'Причина: ${crisis.cause.label.toLowerCase()}.',
            type: 'politics',
            importance: NewsImportance.major,
          ),
          ...news,
        ].take(80).toList(growable: false);
      }

      final escalated = stage == PoliticalCrisisStage.crisis;
      current = current.copyWith(
        stability: (current.stability - (escalated ? 0.2 : 0.12)).clamp(
          0.0,
          100.0,
        ),
        legitimacy: (current.legitimacy - (escalated ? 0.08 : 0.05)).clamp(
          0.0,
          100.0,
        ),
        eliteSupport: (current.eliteSupport - (escalated ? 0.05 : 0.03)).clamp(
          0.0,
          100.0,
        ),
        corruption: (current.corruption + (escalated ? 0.03 : 0.02)).clamp(
          0.0,
          100.0,
        ),
      );

      regions ??= {...state.regions};
      final unrestGain = escalated ? 0.1 : 0.06;
      for (final region in state.regions.values) {
        if (region.ownerId != current.id) continue;
        regions[region.id] = region.copyWith(
          unrest: (region.unrest + unrestGain).clamp(0.0, 100.0),
        );
      }

      if (age >= politicalCrisisDurationDays || severity <= 12) {
        final resolution = _resolvePoliticalCrisis(
          state,
          current,
          crisis.copyWith(stage: stage, severity: severity),
        );
        current = resolution.$1;
        news = [resolution.$2, ...news].take(80).toList(growable: false);
        crises.removeAt(crisisIndex);
        crisis = null;
        changed = true;
      } else {
        crises[crisisIndex] = crisis.copyWith(
          stage: stage,
          severity: severity,
        );
        changed = true;
      }
    }

    if (crisis == null &&
        current.eliteSupport < 15 &&
        current.legitimacy < 30 &&
        random01(state.seed, state.day, 'coup-risk|${current.id}') < 0.08) {
      current = current.copyWith(
        stability: (current.stability - 12).clamp(0.0, 100.0),
        legitimacy: (current.legitimacy - 10).clamp(0.0, 100.0),
        eliteSupport: (current.eliteSupport - 5).clamp(0.0, 100.0),
        corruption: (current.corruption + 5).clamp(0.0, 100.0),
      );
      news = [
        NewsItem(
          day: state.day,
          title: 'Попытка переворота',
          body:
              '${current.name}: силовики и часть элит попытались '
              'сменить власть. Режим удержался, но потерял контроль.',
          type: 'politics',
          importance: NewsImportance.major,
        ),
        ...news,
      ].take(80).toList(growable: false);
    }

    // ИИ реагирует на политические проблемы; в кризис — активнее.
    final actionChance = crisis == null ? 0.06 : 0.30;
    if (current.id != state.playerCountryId &&
        random01(state.seed, state.day, 'ai-politics|${current.id}') <
            actionChance) {
      final action = crisis != null
          ? _crisisAction(crisis)
          : current.corruption > 55
          ? PoliticalAction.antiCorruption
          : current.eliteSupport < 30
          ? PoliticalAction.elitePatronage
          : current.legitimacy < 35
          ? PoliticalAction.publicCampaign
          : null;
      if (action != null) {
        final actionState = state.copyWith(
          countries: {...countries, current.id: current},
        );
        final outcome = performPoliticalActionFor(
          actionState,
          current.id,
          action,
        );
        if (outcome.ok) {
          current = outcome.state.countries[current.id]!;
          changed = true;
        }
      }
    }

    if (current.eliteSupport != country.eliteSupport ||
        current.stability != country.stability ||
        current.legitimacy != country.legitimacy ||
        current.corruption != country.corruption ||
        current.lastElectionDay != country.lastElectionDay ||
        current.lastCrisisDay != country.lastCrisisDay) {
      countries[entry.key] = current;
      changed = true;
    }
  }

  return changed
      ? state.copyWith(
          countries: countries,
          regions: regions,
          news: news,
          crises: crises,
        )
      : state;
}

PoliticalAction _crisisAction(PoliticalCrisis crisis) {
  return switch (crisis.cause) {
    PoliticalCrisisCause.corruption => PoliticalAction.antiCorruption,
    PoliticalCrisisCause.repression => PoliticalAction.elitePatronage,
    _ => PoliticalAction.publicCampaign,
  };
}

(CountryState, NewsItem) _resolvePoliticalCrisis(
  WorldState state,
  CountryState country,
  PoliticalCrisis crisis,
) {
  if (country.government == GovernmentType.democracy) {
    final election = _runElection(state, country);
    return (
      election.$1.copyWith(lastCrisisDay: state.day),
      NewsItem(
        day: state.day,
        title: 'Досрочные выборы',
        body:
            '${country.name}: на фоне кризиса прошли досрочные выборы. '
            '${election.$2.body}',
        type: 'politics',
        importance: NewsImportance.major,
      ),
    );
  }

  if (country.government == GovernmentType.authoritarian) {
    final coup =
        crisis.severity >= 80 &&
        country.eliteSupport < 20 &&
        random01(state.seed, state.day, 'crisis-coup|${country.id}') < 0.35;
    if (coup) {
      return (
        country.copyWith(
          stability: (country.stability - 12).clamp(0.0, 100.0),
          legitimacy: 35,
          eliteSupport: 45,
          corruption: (country.corruption + 8).clamp(0.0, 100.0),
          lastCrisisDay: state.day,
        ),
        NewsItem(
          day: state.day,
          title: 'Переворот',
          body:
              '${country.name}: на фоне кризиса силовики отстранили власть. '
              'Новое руководство обещает порядок.',
          type: 'politics',
          importance: NewsImportance.major,
        ),
      );
    }
    return (
      country.copyWith(
        stability: (country.stability - 5).clamp(0.0, 100.0),
        legitimacy: (country.legitimacy - 3).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport + 3).clamp(0.0, 100.0),
        corruption: (country.corruption + 4).clamp(0.0, 100.0),
        lastCrisisDay: state.day,
      ),
      NewsItem(
        day: state.day,
        title: 'Разгон протестов',
        body:
            '${country.name}: власть подавила протесты силой. '
            'Порядок восстановлен ценой доверия.',
        type: 'politics',
        importance: NewsImportance.major,
      ),
    );
  }

  return (
    country.copyWith(
      stability: (country.stability + 4).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 8).clamp(0.0, 100.0),
      corruption: (country.corruption - 5).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 3).clamp(0.0, 100.0),
      lastCrisisDay: state.day,
    ),
    NewsItem(
      day: state.day,
      title: 'Реформы',
      body:
          '${country.name}: власть пошла на уступки и объявила реформы. '
          'Кризис пошёл на спад.',
      type: 'politics',
      importance: NewsImportance.major,
    ),
  );
}

(CountryState, NewsItem) _runElection(WorldState state, CountryState country) {
  final mood = randomInt(
    state.seed,
    state.day,
    'election|${country.id}',
    -10,
    10,
  );
  final score =
      country.legitimacy * 0.45 +
      country.eliteSupport * 0.30 +
      (100 - country.corruption) * 0.15 +
      (country.stability - 50) * 0.10 +
      mood;
  if (score >= 50) {
    return (
      country.copyWith(
        lastElectionDay: state.day,
        legitimacy: (country.legitimacy + 3).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport + 3).clamp(0.0, 100.0),
        stability: (country.stability + 2).clamp(0.0, 100.0),
      ),
      NewsItem(
        day: state.day,
        title: 'Выборы',
        body: '${country.name}: правящая сила сохранила большинство.',
        type: 'politics',
        importance: NewsImportance.normal,
      ),
    );
  }
  return (
    country.copyWith(
      lastElectionDay: state.day,
      legitimacy: (country.legitimacy * 0.5 + 45).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport + 5).clamp(0.0, 100.0),
      corruption: (country.corruption - 4).clamp(0.0, 100.0),
      stability: (country.stability - 2).clamp(0.0, 100.0),
    ),
    NewsItem(
      day: state.day,
      title: 'Смена власти',
      body: '${country.name}: оппозиция победила на выборах и обещает реформы.',
      type: 'politics',
      importance: NewsImportance.major,
    ),
  );
}
