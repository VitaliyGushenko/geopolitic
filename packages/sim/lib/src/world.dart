import 'ai.dart';
import 'alliances.dart';
import 'diplomacy.dart';
import 'economy.dart';
import 'endgame.dart';
import 'events.dart';
import 'intel.dart';
import 'models.dart';
import 'tension.dart';
import 'war.dart';
import 'war_join.dart';

class WorldTickResult {
  const WorldTickResult({required this.state, required this.summary});

  final WorldState state;
  final DaySummary? summary;
}

WorldTickResult advanceDay(WorldState state) {
  state = autoResolvePendingEvent(state);
  final countries = <String, CountryState>{};
  DaySummary? playerSummary;

  for (final country in state.countries.values) {
    final result = applyCountryDay(
      country,
      state.config,
      day: state.day + 1,
      growthBonus:
          diplomacyGrowthBonus(state, country.id) -
          intelGrowthPenalty(state, country.id),
      techBonus: diplomacyTechBonus(state, country.id),
      stabilityBonus:
          -intelStabilityPenalty(state, country.id) -
          warWeariness(state, country.id),
      extraRevenue: occupationIncome(state, country.id),
      extraSpending: occupationLoss(state, country.id),
    );
    countries[country.id] = result.country;
    if (country.id == state.playerCountryId) {
      playerSummary = result.summary;
    }
  }

  if (playerSummary == null) {
    throw StateError('Страна игрока ${state.playerCountryId} не найдена');
  }

  final summary = playerSummary;
  final balancePrefix = summary.balance >= 0 ? '+' : '';
  final newsItem = NewsItem(
    day: state.day + 1,
    title: 'Экономический отчёт',
    body:
        'Доходы: ${summary.revenue.toStringAsFixed(2)} млрд, '
        'расходы: ${summary.spending.toStringAsFixed(2)} млрд, '
        'баланс: $balancePrefix${summary.balance.toStringAsFixed(2)} млрд.\n'
        'ВВП: ${summary.gdp.toStringAsFixed(1)} млрд, '
        'стабильность: ${summary.stability.toStringAsFixed(0)}.',
    type: 'economy',
  );

  final news = [newsItem, ...state.news].take(80).toList(growable: false);
  final influence = (state.influence + WorldState.influencePerDay)
      .clamp(0, WorldState.maxInfluence)
      .toInt();

  final nextDay = state.day + 1;
  var next = state.copyWith(
    day: nextDay,
    countries: countries,
    news: news,
    influence: influence,
  );
  next = _expireDiplomacy(next, nextDay);
  next = _expireIntel(next, nextDay);
  next = advanceWarDay(next, nextDay);
  next = advanceAlliances(next, threatenedIds: _threatenedIds(next));
  next = advanceAllianceWarJoins(next);
  next = advanceAi(next);
  next = maybeTriggerEvent(next);
  next = updateGameEnd(next);

  return WorldTickResult(state: next, summary: summary);
}

/// Страны ИИ, у границ которых стоят чужие войска: они активнее ищут союзы.
Set<String> _threatenedIds(WorldState state) {
  final picture = borderPicture(state);
  final result = <String>{};
  for (final id in state.countries.keys) {
    if (id == state.playerCountryId) continue;
    if (threatsTo(state, id, picture: picture).isNotEmpty) result.add(id);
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

  if (expiredTreaties.isEmpty && expiredSanctions.isEmpty) {
    return state;
  }

  return state.copyWith(
    treaties: activeTreaties,
    sanctions: activeSanctions,
    news: news,
  );
}
