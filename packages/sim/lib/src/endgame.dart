import 'dart:math' as math;

import 'models.dart';

class CountryScore {
  const CountryScore({
    required this.countryId,
    required this.score,
    required this.rank,
    required this.economy,
    required this.military,
    required this.tech,
    required this.alliances,
    required this.stability,
    required this.penalty,
  });

  final String countryId;
  final double score;
  final int rank;
  final double economy;
  final double military;
  final double tech;
  final double alliances;
  final double stability;
  final double penalty;
}

class WorldRanking {
  const WorldRanking(this.entries);

  final List<CountryScore> entries;

  CountryScore? scoreOf(String countryId) {
    for (final entry in entries) {
      if (entry.countryId == countryId) return entry;
    }
    return null;
  }

  int get total => entries.length;
}

class AmbitionResult {
  const AmbitionResult({
    required this.success,
    required this.title,
    required this.detail,
  });

  final bool success;
  final String title;
  final String detail;
}

double _percentile(double value, List<double> values) {
  if (values.isEmpty) return 0;
  if (values.length == 1) return 100;
  var less = 0;
  var equal = 0;
  for (final other in values) {
    if (other < value) {
      less += 1;
    } else if (other == value) {
      equal += 1;
    }
  }
  return ((less + equal * 0.5) / values.length * 100).clamp(0.0, 100.0);
}

double _alliancePower(WorldState state, String countryId) {
  var score = 0.0;
  for (final treaty in state.treaties) {
    if (!treaty.involves(countryId) || !treaty.isActiveOn(state.day)) {
      continue;
    }
    final weight = switch (treaty.type) {
      TreatyType.militaryAlliance => 4.0,
      TreatyType.economicUnion => 2.5,
      TreatyType.tradeAgreement => 1.0,
      TreatyType.nonAggressionPact => 0.5,
    };
    final other = treaty.other(countryId);
    final relation = relationBetween(state, countryId, other);
    score += weight * (0.5 + (relation + 100) / 200);
  }
  for (final alliance in state.alliances) {
    if (!alliance.involves(countryId)) continue;
    var relationSum = 0;
    for (final member in alliance.members) {
      if (member != countryId) {
        relationSum += relationBetween(state, countryId, member);
      }
    }
    final others = math.max(1, alliance.members.length - 1);
    final relation = relationSum / others;
    final weight = alliance.type == AllianceType.military
        ? math.min(10.0, 4.0 + (alliance.members.length - 1) * 0.35)
        : math.min(6.0, 2.5 + (alliance.members.length - 1) * 0.2);
    score += weight * (0.5 + (relation + 100) / 200);
  }
  return score;
}

double _militaryPower(CountryState country) {
  return country.army *
      (1 + country.tech * 0.03) *
      (1 + country.stability / 200);
}

double _penalty(WorldState state, String countryId) {
  var ownGdp = 0.0;
  var occupiedGdp = 0.0;
  for (final region in state.regions.values) {
    if (region.ownerId != countryId) continue;
    ownGdp += region.gdp;
    if (region.controllerId != countryId) {
      occupiedGdp += region.gdp;
    }
  }

  var penalty = ownGdp > 0 ? occupiedGdp / ownGdp * 25 : 0.0;
  final sanctions = state.sanctions
      .where(
        (sanction) =>
            sanction.targetId == countryId && sanction.isActiveOn(state.day),
      )
      .length;
  penalty += math.min(12, sanctions * 4);
  final country = state.countries[countryId];
  if (country != null && country.debtRatio > 1) {
    penalty += 5;
  }
  final wars = state.wars.where((war) => war.involves(countryId)).length;
  penalty += math.min(8, wars * 2);
  return penalty.clamp(0.0, 50.0);
}

WorldRanking buildWorldRanking(WorldState state) {
  final active = activeCountryIds(state);
  final countries = state.countries.values
      .where(
        (country) =>
            country.id == state.playerCountryId ||
            (country.sovereign &&
                !country.collapsed &&
                active.contains(country.id)),
      )
      .toList(growable: false);
  if (countries.isEmpty) return const WorldRanking([]);

  // Влияние — это абсолютная экономическая мощь, а не только доход на
  // душу. Иначе маленькая богатая страна обгоняет крупную державу, а
  // пассивный игрок оказывается в топе без единого решения.
  final economyValues = [for (final c in countries) c.gdp];
  final maxGdp = economyValues.fold<double>(
    0,
    (max, value) => math.max(max, value),
  );
  final militaryValues = [for (final c in countries) _militaryPower(c)];
  final maxMilitary = militaryValues.fold<double>(
    0,
    (max, value) => math.max(max, value),
  );
  final techValues = [for (final c in countries) c.tech];
  final allianceValues = [
    for (final c in countries) _alliancePower(state, c.id),
  ];
  final stabilityValues = [for (final c in countries) c.stability];

  final scores = <CountryScore>[];
  for (final country in countries) {
    final hasRegions = state.regions.values.any(
      (region) => region.ownerId == country.id,
    );
    final economy = _percentile(country.gdp, economyValues);
    // Для итогового влияния важна абсолютная экономическая масса, а не
    // только место в процентилях: иначе топ-10 богатых стран почти
    // неразличим и пассивная страна обгоняет сверхдержаву.
    final economyPower = maxGdp > 0 ? country.gdp / maxGdp * 100 : 0.0;
    final military = _percentile(_militaryPower(country), militaryValues);
    final militaryPower = maxMilitary > 0
        ? _militaryPower(country) / maxMilitary * 100
        : 0.0;
    final tech = _percentile(country.tech, techValues);
    final alliances = _percentile(
      _alliancePower(state, country.id),
      allianceValues,
    );
    final stability = _percentile(country.stability, stabilityValues);
    final penalty = _penalty(state, country.id);
    final score = hasRegions
        ? (economyPower * 0.35 +
                  militaryPower * 0.30 +
                  tech * 0.15 +
                  alliances * 0.10 +
                  stability * 0.10 -
                  penalty)
              .clamp(0.0, 100.0)
        : 0.0;
    scores.add(
      CountryScore(
        countryId: country.id,
        score: score,
        rank: 0,
        economy: economy,
        military: military,
        tech: tech,
        alliances: alliances,
        stability: stability,
        penalty: penalty,
      ),
    );
  }

  scores.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return a.countryId.compareTo(b.countryId);
  });

  return WorldRanking([
    for (var index = 0; index < scores.length; index += 1)
      CountryScore(
        countryId: scores[index].countryId,
        score: scores[index].score,
        rank: index + 1,
        economy: scores[index].economy,
        military: scores[index].military,
        tech: scores[index].tech,
        alliances: scores[index].alliances,
        stability: scores[index].stability,
        penalty: scores[index].penalty,
      ),
  ]);
}

String worldTitleForRank(int rank, int total) {
  if (rank <= 3) return 'Сверхдержава';
  if (rank <= 10) return 'Великая держава';
  if (rank <= 25) return 'Региональный лидер';
  if (rank <= math.max(25, (total * 0.6).round())) {
    return 'Стабильное государство';
  }
  return 'Осколок';
}

class AmbitionSubgoal {
  const AmbitionSubgoal({
    required this.label,
    required this.detail,
    required this.progress,
    required this.done,
  });

  final String label;
  final String detail;

  /// Прогресс от 0 до 1.
  final double progress;
  final bool done;
}

class AmbitionProgress {
  const AmbitionProgress({
    required this.title,
    required this.percent,
    required this.subgoals,
    required this.nextStep,
    required this.bonus,
  });

  final String title;
  final double percent;
  final List<AmbitionSubgoal> subgoals;
  final String nextStep;
  final String bonus;

  bool get complete => percent >= 99.5;
}

String ambitionBonusLabel(NationalAmbition ambition) {
  return switch (ambition) {
    NationalAmbition.survival => 'Выживание: +0,01 стабильности в день.',
    NationalAmbition.regionalLeader =>
      'Региональный лидер: +2 к улучшению отношений.',
    NationalAmbition.greatPower =>
      'Великая держава: +1 влияние в день в пределах лимита.',
    NationalAmbition.tradePower => 'Торговая держава: +10% дохода от торговли.',
  };
}

AmbitionSubgoal _subgoal(
  String label,
  String detail,
  double progress, {
  bool? done,
}) {
  final value = progress.clamp(0.0, 1.0);
  return AmbitionSubgoal(
    label: label,
    detail: detail,
    progress: value,
    done: done ?? value >= 0.999,
  );
}

double _rankProgress(int rank, int target) {
  if (rank <= target) return 1;
  return (target / rank).clamp(0.0, 0.99);
}

int _militaryAllianceCount(WorldState state, String countryId) => state.treaties
    .where(
      (treaty) =>
          treaty.involves(countryId) &&
          treaty.type == TreatyType.militaryAlliance &&
          treaty.isActiveOn(state.day),
    )
    .length;

int _tradeLinkCount(WorldState state, String countryId) {
  var links = 0;
  for (final treaty in state.treaties) {
    if (!treaty.involves(countryId) || !treaty.isActiveOn(state.day)) continue;
    if (treaty.type == TreatyType.tradeAgreement ||
        treaty.type == TreatyType.economicUnion) {
      links += 1;
    }
  }
  for (final alliance in state.alliances) {
    if (alliance.type == AllianceType.trade && alliance.involves(countryId)) {
      links += 2;
    }
  }
  return links;
}

AmbitionProgress ambitionProgress(WorldState state, WorldRanking ranking) {
  final country = state.player;
  final score = ranking.scoreOf(country.id);
  final hasRegions = state.regions.values.any(
    (region) => region.ownerId == country.id,
  );
  final owned = state.regions.values
      .where((region) => region.ownerId == country.id)
      .toList(growable: false);
  final averageUnrest = owned.isEmpty
      ? 100.0
      : owned.fold<double>(0, (sum, region) => sum + region.unrest) /
            owned.length;
  final capital = state.regions[country.capitalRegionId];
  final capitalHeld = capital != null && capital.controllerId == country.id;
  final debtProgress = 1 - ((country.debtRatio - 1).clamp(0.0, 1.0)).toDouble();
  final stabilityProgress = country.stability / 50;
  final economy = score?.economy ?? 0;
  final military = score?.military ?? 0;
  final continent = country.continent;
  final regional = ranking.entries
      .where((entry) {
        final other = state.countries[entry.countryId];
        return other != null &&
            (continent.isEmpty || other.continent == continent);
      })
      .toList(growable: false);
  var regionalRank = regional.length;
  for (var index = 0; index < regional.length; index += 1) {
    if (regional[index].countryId == country.id) {
      regionalRank = index + 1;
      break;
    }
  }
  final worldRank = score?.rank ?? ranking.total;

  final List<AmbitionSubgoal> subgoals;
  switch (state.ambition) {
    case NationalAmbition.survival:
      subgoals = [
        _subgoal(
          'Государство существует',
          hasRegions ? 'Регионы под контролем' : 'Потеряны все регионы',
          hasRegions ? 1 : 0,
        ),
        _subgoal(
          'Стабильность не ниже 50',
          '${country.stability.toStringAsFixed(0)} / 50',
          stabilityProgress,
        ),
        _subgoal(
          'Долг не выше 100% ВВП',
          '${(country.debtRatio * 100).toStringAsFixed(0)}% ВВП',
          debtProgress,
        ),
        _subgoal(
          'Столица под контролем',
          capitalHeld ? 'Столица удержана' : 'Столица потеряна',
          capitalHeld ? 1 : 0,
        ),
      ];
    case NationalAmbition.regionalLeader:
      subgoals = [
        _subgoal(
          'Топ-3 на континенте',
          'Место $regionalRank из ${regional.length}',
          _rankProgress(regionalRank, 3),
        ),
        _subgoal(
          'Экономика: 70-й процентиль',
          '${economy.toStringAsFixed(0)} / 70',
          economy / 70,
        ),
        _subgoal(
          'Армия: 60-й процентиль',
          '${military.toStringAsFixed(0)} / 60',
          military / 60,
        ),
        _subgoal(
          'Два военных союза',
          '${_militaryAllianceCount(state, country.id)} / 2',
          _militaryAllianceCount(state, country.id) / 2,
        ),
      ];
    case NationalAmbition.greatPower:
      subgoals = [
        _subgoal(
          'Топ-10 мира',
          'Место $worldRank из ${ranking.total}',
          _rankProgress(worldRank, 10),
        ),
        _subgoal(
          'Экономика: 90-й процентиль',
          '${economy.toStringAsFixed(0)} / 90',
          economy / 90,
        ),
        _subgoal(
          'Армия: 80-й процентиль',
          '${military.toStringAsFixed(0)} / 80',
          military / 80,
        ),
        _subgoal(
          'Технологии 8.0',
          '${country.tech.toStringAsFixed(1)} / 8.0',
          country.tech / 8,
        ),
        _subgoal(
          'Стабильность 60',
          '${country.stability.toStringAsFixed(0)} / 60',
          country.stability / 60,
        ),
      ];
    case NationalAmbition.tradePower:
      final tradeLinks = _tradeLinkCount(state, country.id);
      final tradeAlliances = state.alliances
          .where(
            (alliance) =>
                alliance.type == AllianceType.trade &&
                alliance.involves(country.id),
          )
          .length;
      subgoals = [
        _subgoal(
          'Экономика: 80-й процентиль',
          '${economy.toStringAsFixed(0)} / 80',
          economy / 80,
        ),
        _subgoal('Три торговые связи', '$tradeLinks / 3', tradeLinks / 3),
        _subgoal(
          'Торговый союз',
          '$tradeAlliances / 1',
          tradeAlliances.toDouble(),
        ),
        _subgoal(
          'Стабильность 60',
          '${country.stability.toStringAsFixed(0)} / 60',
          country.stability / 60,
        ),
        _subgoal(
          'Недовольство не выше 55%',
          '${averageUnrest.toStringAsFixed(0)}% / 55%',
          (100 - averageUnrest) / 45,
        ),
      ];
  }

  final percent =
      subgoals.fold<double>(0, (sum, goal) => sum + goal.progress) /
      subgoals.length *
      100;
  final weakest = subgoals.reduce((a, b) => a.progress <= b.progress ? a : b);
  final nextStep = weakest.done
      ? 'Цель выполнена. Можно продолжать или подвести итоги.'
      : 'Следующий шаг: ${weakest.label.toLowerCase()}. ${weakest.detail}.';
  return AmbitionProgress(
    title: state.ambition.label,
    percent: percent,
    subgoals: subgoals,
    nextStep: nextStep,
    bonus: ambitionBonusLabel(state.ambition),
  );
}

AmbitionResult evaluateAmbition(WorldState state, WorldRanking ranking) {
  final country = state.player;
  final playerScore = ranking.scoreOf(country.id);
  final hasRegions = state.regions.values.any(
    (region) => region.ownerId == country.id,
  );

  switch (state.ambition) {
    case NationalAmbition.survival:
      final survived =
          hasRegions && state.gameEnd?.reason != GameEndReason.collapsed;
      return AmbitionResult(
        success: survived,
        title: 'Выживание',
        detail: survived
            ? 'Государство сохранилось до конца партии.'
            : 'Государство не пережило партию.',
      );

    case NationalAmbition.regionalLeader:
      final continent = country.continent;
      final regional = ranking.entries
          .where((entry) {
            final other = state.countries[entry.countryId];
            return other != null &&
                (continent.isEmpty || other.continent == continent);
          })
          .toList(growable: false);
      var regionalRank = regional.length;
      for (var i = 0; i < regional.length; i += 1) {
        if (regional[i].countryId == country.id) {
          regionalRank = i + 1;
          break;
        }
      }
      final success = regionalRank <= 3;
      return AmbitionResult(
        success: success,
        title: 'Региональный лидер',
        detail: success
            ? 'Топ-3 на континенте: место $regionalRank.'
            : 'Место $regionalRank на континенте — вне топ-3.',
      );

    case NationalAmbition.greatPower:
      final rank = playerScore?.rank ?? ranking.total;
      final success = rank <= 10;
      return AmbitionResult(
        success: success,
        title: 'Великая держава',
        detail: success
            ? 'Топ-10 мира: место $rank.'
            : 'Место $rank в мире — вне топ-10.',
      );

    case NationalAmbition.tradePower:
      final economy = playerScore?.economy ?? 0;
      final tradeTreaties = state.treaties
          .where(
            (treaty) =>
                treaty.involves(country.id) &&
                treaty.type == TreatyType.tradeAgreement &&
                treaty.isActiveOn(state.day),
          )
          .length;
      final tradeAlliances = state.alliances
          .where(
            (alliance) =>
                alliance.involves(country.id) &&
                alliance.type == AllianceType.trade,
          )
          .length;
      final tradeLinks = tradeTreaties + tradeAlliances * 2;
      final success = economy >= 80 && tradeLinks >= 3;
      return AmbitionResult(
        success: success,
        title: 'Торговая держава',
        detail:
            'Экономика: ${economy.toStringAsFixed(0)}-й процентиль, '
            'торговых связей: $tradeLinks.',
      );
  }
}

WorldState endGame(WorldState state, GameEndReason reason) {
  if (state.gameEnd != null) return state;
  final ranking = buildWorldRanking(state);
  final player = ranking.scoreOf(state.playerCountryId);
  if (player == null) return state;

  final end = GameEnd(
    reason: reason,
    day: state.day,
    score: player.score,
    rank: player.rank,
    totalCountries: ranking.total,
    economyScore: player.economy,
    militaryScore: player.military,
    techScore: player.tech,
    allianceScore: player.alliances,
    stabilityScore: player.stability,
    penalty: player.penalty,
    title: worldTitleForRank(player.rank, ranking.total),
  );
  return state.copyWith(
    gameEnd: end,
    gameEndAcknowledged: false,
    clearPendingEvent: true,
    clearPendingPeace: true,
    clearPendingNote: true,
  );
}

WorldState updateGameEnd(WorldState state) {
  if (state.gameEnd != null) return state;

  final player = state.player;
  final hasRegions = state.regions.values.any(
    (region) => region.ownerId == player.id,
  );
  final lowDays = player.stability <= 0.01 ? state.lowStabilityDays + 1 : 0;
  var next = state.copyWith(lowStabilityDays: lowDays);

  if (!hasRegions) {
    return endGame(next, GameEndReason.collapsed);
  }
  if (lowDays >= 30) {
    return endGame(next, GameEndReason.coup);
  }
  if (next.day >= next.horizonDays) {
    return endGame(next, GameEndReason.timeLimit);
  }
  return next;
}

/// Помечает страны, потерявшие все регионы, и убирает их из активной
/// мировой политики. Нужно, чтобы после аннексии не оставались «призраки»
/// в союзах, войнах и голосованиях.
WorldState markCollapsedCountries(WorldState state) {
  final active = activeCountryIds(state);
  final collapsed = state.countries.keys
      .where(
        (id) =>
            id != state.playerCountryId &&
            !active.contains(id) &&
            state.countries[id]?.collapsed != true,
      )
      .toSet();
  if (collapsed.isEmpty) return state;

  final countries = <String, CountryState>{...state.countries};
  for (final id in collapsed) {
    final country = countries[id];
    if (country == null) continue;
    countries[id] = country.copyWith(
      collapsed: true,
      gdp: 0,
      army: 0,
      manpower: 0,
      mobilization: MobilizationLevel.none,
      mobilizationRaised: 0,
    );
  }

  final alliances = <Alliance>[];
  for (final alliance in state.alliances) {
    final members = alliance.members
        .where((id) => !collapsed.contains(id))
        .toList(growable: false);
    if (members.length < 2) continue;
    final requests = alliance.requests
        .where(
          (request) =>
              !collapsed.contains(request.countryId) &&
              !collapsed.contains(request.initiatorId),
        )
        .toList(growable: false);
    alliances.add(
      alliance.copyWith(
        members: members,
        founderId: collapsed.contains(alliance.founderId)
            ? members.first
            : alliance.founderId,
        requests: requests,
      ),
    );
  }

  final wars = <War>[];
  for (final war in state.wars) {
    if (collapsed.contains(war.attackerId) ||
        collapsed.contains(war.defenderId)) {
      continue;
    }
    wars.add(
      war.copyWith(
        attackerAllies: war.attackerAllies
            .where((id) => !collapsed.contains(id))
            .toList(growable: false),
        defenderAllies: war.defenderAllies
            .where((id) => !collapsed.contains(id))
            .toList(growable: false),
      ),
    );
  }

  final regions = <String, RegionState>{...state.regions};
  for (final entry in state.regions.entries) {
    if (!collapsed.contains(entry.value.controllerId)) continue;
    regions[entry.key] = entry.value.copyWith(
      occupierId: '',
      troops: 0,
      unrest: 50,
      control: 100,
    );
  }

  final treaties = state.treaties
      .where(
        (treaty) =>
            !collapsed.contains(treaty.a) && !collapsed.contains(treaty.b),
      )
      .toList(growable: false);
  final sanctions = state.sanctions
      .where(
        (sanction) =>
            !collapsed.contains(sanction.senderId) &&
            !collapsed.contains(sanction.targetId),
      )
      .toList(growable: false);

  var next = state.copyWith(
    countries: countries,
    regions: regions,
    alliances: alliances,
    wars: wars,
    treaties: treaties,
    sanctions: sanctions,
  );
  final peace = next.pendingPeace;
  if (peace != null && collapsed.contains(peace.fromCountryId)) {
    next = next.copyWith(clearPendingPeace: true);
  }
  final note = next.pendingNote;
  if (note != null && collapsed.contains(note.fromCountryId)) {
    next = next.copyWith(clearPendingNote: true);
  }
  final event = next.pendingEvent;
  if (event != null && collapsed.contains(event.targetCountryId)) {
    next = next.copyWith(clearPendingEvent: true);
  }
  return next;
}

bool canFinishGameEarly(WorldState state) {
  return state.gameEnd == null && state.day >= 365;
}

WorldState finishGameEarly(WorldState state) {
  if (!canFinishGameEarly(state)) return state;
  return endGame(state, GameEndReason.playerEnded);
}

WorldState acknowledgeGameEnd(WorldState state) {
  if (state.gameEnd == null || state.gameEndAcknowledged) return state;
  return state.copyWith(gameEndAcknowledged: true);
}
