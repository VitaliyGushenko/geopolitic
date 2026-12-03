import 'diplomacy.dart';
import 'economy.dart';
import 'models.dart';

class WorldTickResult {
  const WorldTickResult({required this.state, required this.summary});

  final WorldState state;
  final DaySummary? summary;
}

WorldTickResult advanceDay(WorldState state) {
  final countries = <String, CountryState>{};
  DaySummary? playerSummary;

  for (final country in state.countries.values) {
    final result = applyCountryDay(
      country,
      state.config,
      day: state.day + 1,
      growthBonus: diplomacyGrowthBonus(state, country.id),
      techBonus: diplomacyTechBonus(state, country.id),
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

  return WorldTickResult(state: next, summary: summary);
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
