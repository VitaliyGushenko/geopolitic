import 'models.dart';

class NewspaperIssue {
  const NewspaperIssue({
    required this.day,
    required this.headline,
    required this.lead,
    required this.secondary,
    required this.type,
    required this.importance,
  });

  final int day;
  final String headline;
  final String lead;
  final List<NewsItem> secondary;
  final String type;
  final NewsImportance importance;
}

NewspaperIssue? newspaperIssueFor(WorldState state) {
  if (state.newspaperReadDay == state.day) return null;
  final fresh = state.news
      .where(
        (item) =>
            item.day == state.day &&
            item.importance.weight >= NewsImportance.major.weight,
      )
      .toList(growable: false);
  if (fresh.isEmpty) return null;

  final sorted = [...fresh]
    ..sort((a, b) {
      final byImportance = b.importance.weight.compareTo(a.importance.weight);
      if (byImportance != 0) return byImportance;
      return state.news.indexOf(a).compareTo(state.news.indexOf(b));
    });
  final main = sorted.first;
  final secondary = sorted.skip(1).take(3).toList(growable: false);
  final lead = main.body.length > 360
      ? '${main.body.substring(0, 357).trimRight()}…'
      : main.body;

  return NewspaperIssue(
    day: state.day,
    headline: main.title,
    lead: lead,
    secondary: secondary,
    type: main.type,
    importance: main.importance,
  );
}

/// Еженедельная сводка мира: короткая причинная рамка для игрока.
NewsItem? weeklyDigestFor(WorldState state) {
  if (state.day == 0 || state.day % 7 != 0) return null;
  final wars = state.wars.length;
  final crises = state.crises.length;
  final treaties = state.treaties
      .where((treaty) => treaty.isActiveOn(state.day))
      .length;
  final sanctions = state.sanctions
      .where((sanction) => sanction.isActiveOn(state.day))
      .length;
  final major = state.news
      .where(
        (item) =>
            item.day >= state.day - 7 &&
            item.importance.weight >= NewsImportance.major.weight,
      )
      .take(3)
      .map((item) => item.title)
      .toList(growable: false);
  final majorText = major.isEmpty
      ? 'Главных событий не было.'
      : 'Главное: ${major.join('; ')}.';
  return NewsItem(
    day: state.day,
    title: 'Неделя в мире',
    body:
        'Войн: $wars, кризисов: $crises, договоров: $treaties, '
        'санкций: $sanctions. $majorText',
    type: 'world',
    importance: NewsImportance.normal,
  );
}

WorldState markNewspaperRead(WorldState state) {
  if (state.newspaperReadDay == state.day) return state;
  return state.copyWith(newspaperReadDay: state.day);
}
