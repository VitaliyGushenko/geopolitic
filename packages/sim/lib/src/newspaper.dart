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

WorldState markNewspaperRead(WorldState state) {
  if (state.newspaperReadDay == state.day) return state;
  return state.copyWith(newspaperReadDay: state.day);
}
