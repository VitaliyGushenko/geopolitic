import 'dart:math' as math;

import 'ai.dart';
import 'alliances.dart';
import 'army_orders.dart';
import 'diplomacy.dart';
import 'difficulty.dart';
import 'economy.dart';
import 'endgame.dart';
import 'events.dart';
import 'initiative.dart';
import 'intel.dart';
import 'memory.dart';
import 'models.dart';
import 'negotiation.dart';
import 'newspaper.dart';
import 'politics.dart';
import 'pows.dart';
import 'projection.dart';
import 'resources.dart';
import 'tension.dart';
import 'war.dart';
import 'war_council.dart';
import 'war_join.dart';

class WorldTickResult {
  const WorldTickResult({required this.state, required this.summary});

  final WorldState state;
  final DaySummary? summary;
}

WorldTickResult advanceDay(WorldState state) {
  final playerId = state.playerCountryId;
  final openingTreasury = state.countries[playerId]?.treasury ?? 0;
  final openingDebt = state.countries[playerId]?.debt ?? 0;

  state = autoResolvePendingEvent(state);
  state = decayMemories(state);
  state = advanceRegionalUnrest(state);
  final countries = <String, CountryState>{};
  final regions = <String, RegionState>{...state.regions};
  final regionsByOwner = <String, List<RegionState>>{};
  final occupationIncomeByCountry = <String, double>{};
  final occupationUpkeepByCountry = <String, double>{};
  final rebelLossByCountry = <String, double>{};
  final unrestSumByCountry = <String, double>{};
  final unrestCountByCountry = <String, int>{};
  for (final region in state.regions.values) {
    regionsByOwner.putIfAbsent(region.ownerId, () => []).add(region);
    if (region.isOccupied) {
      occupationIncomeByCountry[region.occupierId] =
          (occupationIncomeByCountry[region.occupierId] ?? 0) +
          region.gdp * occupationIncomeDailyShare;
      occupationUpkeepByCountry[region.occupierId] =
          (occupationUpkeepByCountry[region.occupierId] ?? 0) +
          region.gdp * occupationUpkeepDailyShare;
    }
    if (region.rebelControl) {
      rebelLossByCountry[region.ownerId] =
          (rebelLossByCountry[region.ownerId] ?? 0) +
          region.gdp * rebelLossDailyShare;
    }
    unrestSumByCountry[region.ownerId] =
        (unrestSumByCountry[region.ownerId] ?? 0) + region.unrest;
    unrestCountByCountry[region.ownerId] =
        (unrestCountByCountry[region.ownerId] ?? 0) + 1;
  }
  double unrestPenalty(String countryId) {
    final count = unrestCountByCountry[countryId] ?? 0;
    if (count == 0) return 0;
    return -((unrestSumByCountry[countryId] ?? 0) / count) / 100 * 0.01;
  }

  DaySummary? playerSummary;

  for (final country in state.countries.values) {
    if (country.collapsed) {
      countries[country.id] = country;
      continue;
    }
    final atWar = state.wars.any((war) => war.involves(country.id));
    final occupationRevenue = occupationIncomeByCountry[country.id] ?? 0;
    final tradeRevenue = tradeIncome(state, country.id);
    final resourceRevenue = resourceExportIncome(state, country.id);
    final occupationSpending = occupationUpkeepByCountry[country.id] ?? 0;
    final rebelSpending = rebelLossByCountry[country.id] ?? 0;
    final isPlayer = country.id == state.playerCountryId;
    final difficultyRules = difficultyRulesFor(state.aiDifficulty);
    final result = applyCountryDay(
      country,
      state.config,
      day: state.day + 1,
      growthBonus:
          diplomacyGrowthBonus(state, country.id) -
          intelGrowthPenalty(state, country.id) +
          resourceGrowthBonus(state, country.id) -
          (country.civilWar ? 0.02 : 0),
      techBonus: diplomacyTechBonus(state, country.id),
      stabilityBonus:
          -intelStabilityPenalty(state, country.id) -
          warWeariness(state, country.id) -
          unrestPenalty(country.id) -
          (country.civilWar ? 0.05 : 0) +
          (country.id == state.playerCountryId &&
                  state.ambition == NationalAmbition.survival
              ? 0.01
              : 0),
      extraRevenue: occupationRevenue + tradeRevenue + resourceRevenue,
      extraSpending: occupationSpending + rebelSpending,
      tradeRevenue: tradeRevenue,
      resourceRevenue: resourceRevenue,
      occupationRevenue: occupationRevenue,
      occupationSpending: occupationSpending,
      rebelSpending: rebelSpending,
      armyShareCap: atWar ? wartimeArmyShare : peacetimeArmyShare,
      taxBaseShare: 1 - occupiedGdpShare(state, country.id),
      taxMultiplier: isPlayer ? difficultyRules.taxMultiplier : 1.0,
      spendingMultiplier: isPlayer ? difficultyRules.spendingMultiplier : 1.0,
      interestRateDelta: isPlayer ? difficultyRules.interestRateDelta : 0.0,
    );
    countries[country.id] = result.country;
    if (country.id == state.playerCountryId) {
      playerSummary = result.summary;
    }

    // ВВП страны распределяется между регионами по их развитию и
    // недовольству. Сумма регионов всегда равна ВВП страны.
    final owned = regionsByOwner[country.id] ?? const <RegionState>[];
    if (owned.isEmpty) continue;
    final weights = <String, double>{
      for (final region in owned) region.id: regionalEconomicWeight(region),
    };
    final totalWeight = weights.values.fold<double>(0, (sum, w) => sum + w);
    final populationFactor = country.population > 0
        ? result.country.population / country.population
        : 1.0;
    final developmentStep = ((result.country.infraShare - 0.03) * 1.5).clamp(
      -0.03,
      0.08,
    );
    for (final region in owned) {
      final weight = weights[region.id] ?? 0;
      final gdp = totalWeight > 0
          ? result.country.gdp * weight / totalWeight
          : result.country.gdp / owned.length;
      regions[region.id] = region.copyWith(
        gdp: math.max(0.0, gdp),
        population: math.max(0.0, region.population * populationFactor),
        development: (region.development + developmentStep).clamp(0.0, 100.0),
      );
    }
  }

  if (playerSummary == null) {
    throw StateError('Страна игрока ${state.playerCountryId} не найдена');
  }

  var summary = playerSummary;
  final balancePrefix = summary.balance >= 0 ? '+' : '';
  final newsItem = NewsItem(
    day: state.day + 1,
    title: 'Экономический отчёт',
    body:
        'Доходы: ${summary.revenue.toStringAsFixed(2)} млрд, '
        'расходы: ${(summary.spending + summary.interest).toStringAsFixed(2)} '
        'млрд, операционный баланс: '
        '$balancePrefix${summary.balance.toStringAsFixed(2)} млрд.\n'
        'ВВП: ${summary.gdp.toStringAsFixed(1)} млрд, '
        'стабильность: ${summary.stability.toStringAsFixed(0)}. '
        'События, войны и политика могут изменить казну после расчёта — '
        'подробности в «Итогах дня».',
    type: 'economy',
  );

  final news = [newsItem, ...state.news].take(80).toList(growable: false);
  final influencePerDay =
      WorldState.influencePerDay +
      (state.ambition == NationalAmbition.greatPower ? 1 : 0);
  final influence = (state.influence + influencePerDay)
      .clamp(0, WorldState.maxInfluence)
      .toInt();

  final nextDay = state.day + 1;
  final history = _lastPoints([
    ...state.history,
    HistoryPoint(
      day: nextDay,
      gdp: summary.gdp,
      treasury: summary.treasury,
      debt: summary.debt,
      stability: summary.stability,
      army: countries[state.playerCountryId]?.army ?? 0,
      influence: influence,
    ),
  ], math.max(1825, state.horizonDays));
  var next = state.copyWith(
    day: nextDay,
    countries: countries,
    regions: regions,
    news: news,
    history: history,
    influence: influence,
  );

  // Сверка казны: всё, что происходит после налогово-бюджетного расчёта,
  // тоже должно попадать в отчёт. Иначе игрок видит «+40 млн», а казна
  // уменьшается из-за событий, пленных или решений ИИ.
  final postDayLines = <EconomyLine>[];
  if ((summary.treasuryBeforeEconomy - openingTreasury).abs() >= 1e-9) {
    postDayLines.add(
      EconomyLine(
        'pre_day',
        'Решения и события до расчёта',
        summary.treasuryBeforeEconomy - openingTreasury,
      ),
    );
  }

  double playerTreasury(WorldState value) =>
      value.countries[playerId]?.treasury ?? 0;

  void recordPhase(
    String code,
    String label,
    WorldState before,
    WorldState after,
  ) {
    final delta = playerTreasury(after) - playerTreasury(before);
    if (delta.abs() >= 1e-9) {
      postDayLines.add(EconomyLine(code, label, delta));
    }
  }

  var phaseBefore = next;
  next = _expireDiplomacy(next, nextDay);
  next = _expireIntel(next, nextDay);

  phaseBefore = next;
  next = advancePowDay(next);
  recordPhase('pows', 'Содержание пленных', phaseBefore, next);

  phaseBefore = next;
  next = advanceArmyMovements(next);
  next = resolveNavalLandings(next);
  recordPhase('army_orders', 'Приказы армии', phaseBefore, next);

  phaseBefore = next;
  next = advanceWarDay(next, nextDay);
  recordPhase('war', 'Война и оккупация', phaseBefore, next);

  phaseBefore = next;
  next = advanceAlliances(
    next,
    threatenedIds: {..._threatenedIds(next), ..._coalitionThreatenedIds(next)},
  );
  next = advanceAllianceWarJoins(next);
  next = maybeAiOffensiveAllianceJoins(next);
  recordPhase('alliances', 'Союзы и совместные операции', phaseBefore, next);

  phaseBefore = next;
  next = advanceAi(next);
  recordPhase('ai', 'Действия держав и ИИ-дипломатия', phaseBefore, next);

  phaseBefore = next;
  next = advanceWarCouncils(next);
  recordPhase('war_councils', 'Военные советы', phaseBefore, next);

  phaseBefore = next;
  next = maybeCoalitionWar(next);
  recordPhase('coalitions', 'Коалиции', phaseBefore, next);

  phaseBefore = next;
  next = advanceCivilWar(next);
  recordPhase('civil_war', 'Гражданская война', phaseBefore, next);

  phaseBefore = next;
  next = advanceInternalPolitics(next);
  recordPhase('politics', 'Внутренняя политика', phaseBefore, next);

  phaseBefore = next;
  next = expireNegotiations(next);
  recordPhase('negotiations', 'Переговоры', phaseBefore, next);

  if (next.day % 2 == 0) {
    phaseBefore = next;
    next = advancePostures(next);
    recordPhase('postures', 'Военные приготовления', phaseBefore, next);
  }

  phaseBefore = next;
  next = maybeTriggerEvent(next);
  next = maybeStartEventChain(next);
  next = advanceEventChains(next);
  recordPhase('events', 'Случайные события', phaseBefore, next);

  final digest = weeklyDigestFor(next);
  if (digest != null) {
    next = next.copyWith(
      news: [digest, ...next.news].take(80).toList(growable: false),
    );
  }
  next = updateGameEnd(next);
  next = _archiveChronicle(next);
  next = markCollapsedCountries(next);
  next = _recordWorldHistory(next);

  final closingTreasury = next.countries[playerId]?.treasury ?? openingTreasury;
  final closingDebt = next.countries[playerId]?.debt ?? openingDebt;

  // Страховка: если между фазами что-то изменило казну напрямую, показываем
  // это отдельной строкой, а не прячем в расхождении.
  final accounted =
      openingTreasury +
      summary.treasuryChangeFromEconomy +
      postDayLines.fold<double>(0, (sum, line) => sum + line.amount);
  final unaccounted = closingTreasury - accounted;
  if (unaccounted.abs() >= 1e-7) {
    postDayLines.add(EconomyLine('other', 'Прочие операции', unaccounted));
  }

  summary = summary.copyWith(
    treasuryOpening: openingTreasury,
    treasuryClosing: closingTreasury,
    debtOpening: openingDebt,
    debtClosing: closingDebt,
    postDayLines: postDayLines,
  );

  // История должна хранить казну на конец дня, а не промежуточное значение
  // сразу после налогово-бюджетного расчёта.
  if (next.history.isNotEmpty) {
    final last = next.history.last;
    final player = next.countries[playerId];
    final corrected = HistoryPoint(
      day: last.day,
      gdp: player?.gdp ?? last.gdp,
      treasury: closingTreasury,
      debt: closingDebt,
      stability: player?.stability ?? last.stability,
      army: player?.army ?? last.army,
      influence: last.influence,
    );
    next = next.copyWith(
      history: [...next.history.take(next.history.length - 1), corrected],
    );
  }

  return WorldTickResult(state: next, summary: summary);
}

/// Сохраняет важные события дня в долгую хронику, не обрезая её до 80.
WorldState _archiveChronicle(WorldState state) {
  final keys = {
    for (final item in state.chronicle)
      '${item.day}|${item.title}|${item.body}',
  };
  final additions = state.news
      .where(
        (item) =>
            item.day == state.day &&
            item.importance.weight >= NewsImportance.major.weight &&
            !keys.contains('${item.day}|${item.title}|${item.body}'),
      )
      .toList(growable: false);
  if (additions.isEmpty) return state;
  return state.copyWith(
    chronicle: [
      ...additions,
      ...state.chronicle,
    ].take(400).toList(growable: false),
  );
}

WorldState _recordWorldHistory(WorldState state) {
  var worldGdp = 0.0;
  var stability = 0.0;
  var count = 0;
  for (final country in state.countries.values) {
    if (country.collapsed) continue;
    worldGdp += country.gdp;
    stability += country.stability;
    count += 1;
  }
  final playerGdp = state.countries[state.playerCountryId]?.gdp ?? 0;
  final point = WorldHistoryPoint(
    day: state.day,
    worldGdp: worldGdp,
    averageStability: count == 0 ? 0 : stability / count,
    wars: state.wars.length,
    alliances: state.alliances.length,
    sanctions: state.sanctions.length,
    crises: state.crises.length,
    embargoes: state.embargoes.length,
    playerGdp: playerGdp,
    playerShare: worldGdp > 0
        ? (playerGdp / worldGdp).clamp(0.0, 1.0).toDouble()
        : 0,
  );
  // Последний год храним по дням, более старые точки — по неделям:
  // так пятилетний график остаётся читаемым, а сохранение — компактным.
  final recentCutoff = state.day - 365;
  final kept = <WorldHistoryPoint>[];
  for (final item in [...state.worldHistory, point]) {
    if (item.day >= recentCutoff || item.day % 7 == 0) {
      kept.add(item);
    }
  }
  return state.copyWith(
    worldHistory: _lastPoints(kept, math.max(1825, state.horizonDays)),
  );
}

List<T> _lastPoints<T>(List<T> points, int max) {
  if (points.length <= max) return points;
  return points.sublist(points.length - max);
}

/// Страны ИИ, у границ которых стоят чужие войска: они активнее ищут союзы.
Set<String> _threatenedIds(WorldState state) {
  final picture = borderPicture(state);
  final active = activeCountryIds(state);
  final result = <String>{};
  for (final id in state.countries.keys) {
    if (id == state.playerCountryId) continue;
    if (state.countries[id]?.sovereign != true) continue;
    if (!active.contains(id)) continue;
    if (threatsTo(state, id, picture: picture).isNotEmpty) result.add(id);
  }
  return result;
}

/// Страны, которым угрожает чрезмерное усиление одного гегемона.
///
/// Это не приказ, а сигнал для союзной логики: такие страны активнее ищут
/// военных партнёров и голосуют за коллективную оборону.
Set<String> _coalitionThreatenedIds(WorldState state) {
  final active = activeCountryIds(state);
  CountryState? hegemon;
  var worldGdp = 0.0;
  for (final country in state.countries.values) {
    if (country.collapsed || !country.sovereign) continue;
    if (!active.contains(country.id)) continue;
    worldGdp += country.gdp;
    if (hegemon == null || country.gdp > hegemon.gdp) hegemon = country;
  }
  if (hegemon == null || worldGdp <= 0 || hegemon.gdp / worldGdp < 0.22) {
    return const {};
  }
  final hegemonId = hegemon.id;
  final result = <String>{};
  for (final country in state.countries.values) {
    if (country.id == hegemonId) continue;
    if (country.collapsed || !country.sovereign) continue;
    if (!active.contains(country.id)) continue;
    if (country.gdp / worldGdp < 0.015) continue;
    if (relationBetween(state, country.id, hegemonId) > -15) continue;
    if (state.wars.any(
      (war) => war.involves(hegemonId) && war.involves(country.id),
    )) {
      continue;
    }
    result.add(country.id);
  }
  return result;
}

WorldState _expireIntel(WorldState state, int day) {
  final expiredReveals = state.intelReveals
      .where((reveal) => !reveal.isActiveOn(day))
      .toList(growable: false);
  final activeReveals = state.intelReveals
      .where((reveal) => reveal.isActiveOn(day))
      .toList(growable: false);
  final expiredEffects = state.intelEffects
      .where((effect) => !effect.isActiveOn(day))
      .toList(growable: false);
  final activeEffects = state.intelEffects
      .where((effect) => effect.isActiveOn(day))
      .toList(growable: false);

  if (expiredReveals.isEmpty && expiredEffects.isEmpty) {
    return state;
  }

  var news = state.news;
  final playerId = state.playerCountryId;

  for (final reveal in expiredReveals) {
    if (reveal.actorId != playerId) continue;
    final target = state.countries[reveal.targetId]?.name ?? reveal.targetId;
    news = [
      NewsItem(
        day: day,
        title: 'Разведданные устарели',
        body: 'Срок данных о $target истёк.',
        type: 'intel',
      ),
      ...news,
    ].take(80).toList(growable: false);
  }

  for (final effect in expiredEffects) {
    String? body;
    if (effect.actorId == playerId) {
      final target = state.countries[effect.targetId]?.name ?? effect.targetId;
      body = effect.type == IntelEffectType.sabotage
          ? 'Экономический саботаж против $target завершён.'
          : 'Дестабилизация $target завершена.';
    } else if (effect.targetId == playerId) {
      final actor = state.countries[effect.actorId]?.name ?? effect.actorId;
      body = effect.type == IntelEffectType.sabotage
          ? 'Экономическая диверсия $actor против вас завершена.'
          : 'Дестабилизация со стороны $actor завершена.';
    }
    if (body == null) continue;
    news = [
      NewsItem(
        day: day,
        title: 'Операция завершена',
        body: body,
        type: 'intel',
      ),
      ...news,
    ].take(80).toList(growable: false);
  }

  return state.copyWith(
    intelReveals: activeReveals,
    intelEffects: activeEffects,
    news: news,
  );
}

WorldState _expireDiplomacy(WorldState state, int day) {
  final expiredTreaties = state.treaties
      .where((treaty) => !treaty.isActiveOn(day))
      .toList(growable: false);
  final activeTreaties = state.treaties
      .where((treaty) => treaty.isActiveOn(day))
      .toList(growable: false);
  final expiredSanctions = state.sanctions
      .where((sanction) => !sanction.isActiveOn(day))
      .toList(growable: false);
  final activeSanctions = state.sanctions
      .where((sanction) => sanction.isActiveOn(day))
      .toList(growable: false);
  final expiredEmbargoes = state.embargoes
      .where((embargo) => !embargo.isActiveOn(day))
      .toList(growable: false);
  final activeEmbargoes = state.embargoes
      .where((embargo) => embargo.isActiveOn(day))
      .toList(growable: false);

  var news = state.news;
  final playerId = state.playerCountryId;

  for (final treaty in expiredTreaties) {
    if (!treaty.involves(playerId)) continue;
    final other =
        state.countries[treaty.other(playerId)]?.name ?? treaty.other(playerId);
    news = [
      NewsItem(
        day: day,
        title: 'Договор истёк',
        body: '${treaty.type.label} с $other больше не действует.',
        type: 'diplomacy',
      ),
      ...news,
    ].take(80).toList(growable: false);
  }

  for (final sanction in expiredSanctions) {
    String? body;
    if (sanction.senderId == playerId) {
      final target =
          state.countries[sanction.targetId]?.name ?? sanction.targetId;
      body = 'Санкции против $target истекли.';
    } else if (sanction.targetId == playerId) {
      final sender =
          state.countries[sanction.senderId]?.name ?? sanction.senderId;
      body = 'Санкции $sender против вас истекли.';
    }
    if (body == null) continue;
    news = [
      NewsItem(
        day: day,
        title: 'Санкции истекли',
        body: body,
        type: 'diplomacy',
      ),
      ...news,
    ].take(80).toList(growable: false);
  }

  for (final embargo in expiredEmbargoes) {
    String? body;
    if (embargo.senderId == playerId) {
      final target =
          state.countries[embargo.targetId]?.name ?? embargo.targetId;
      body = 'Эмбарго против $target истекло.';
    } else if (embargo.targetId == playerId) {
      final sender =
          state.countries[embargo.senderId]?.name ?? embargo.senderId;
      body = 'Эмбарго $sender против вас истекло.';
    }
    if (body == null) continue;
    news = [
      NewsItem(
        day: day,
        title: 'Эмбарго истекло',
        body: body,
        type: 'diplomacy',
      ),
      ...news,
    ].take(80).toList(growable: false);
  }

  if (expiredTreaties.isEmpty &&
      expiredSanctions.isEmpty &&
      expiredEmbargoes.isEmpty) {
    return state;
  }

  return state.copyWith(
    treaties: activeTreaties,
    sanctions: activeSanctions,
    embargoes: activeEmbargoes,
    news: news,
  );
}
