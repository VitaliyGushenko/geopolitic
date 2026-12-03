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
    final result = applyCountryDay(country, state.config, day: state.day + 1);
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

  return WorldTickResult(
    state: state.copyWith(
      day: state.day + 1,
      countries: countries,
      news: news,
      influence: influence,
    ),
    summary: summary,
  );
}
