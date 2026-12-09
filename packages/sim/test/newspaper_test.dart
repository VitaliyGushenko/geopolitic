import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

WorldState _world(List<NewsItem> news, {int day = 5, int readDay = -1}) {
  return WorldState(
    seed: 1,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': const CountryState(
        id: 'AAA',
        name: 'AAA',
        population: 10,
        gdp: 100,
        taxRate: 0.28,
        militaryShare: 0.02,
        socialShare: 0.12,
        intelShare: 0.005,
        infraShare: 0.03,
        debt: 40,
        treasury: 3,
        stability: 60,
        infrastructure: 50,
        tech: 5,
        manpower: 0.1,
      ),
    },
    regions: const {},
    news: news,
    config: EconomyConfig.defaults,
    newspaperReadDay: readDay,
  );
}

void main() {
  test('важная новость создаёт выпуск газеты', () {
    final state = _world([
      const NewsItem(
        day: 5,
        title: 'Война объявлена',
        body: 'Страна A напала на страну B.',
        type: 'war',
        importance: NewsImportance.breaking,
      ),
      const NewsItem(
        day: 5,
        title: 'Экономический отчёт',
        body: 'Всё стабильно.',
        type: 'economy',
      ),
    ]);

    final issue = newspaperIssueFor(state);

    expect(issue, isNotNull);
    expect(issue!.headline, 'Война объявлена');
    expect(issue.importance, NewsImportance.breaking);
    expect(issue.analytics, isNotEmpty);
    expect(issue.rumor, isNotEmpty);
    expect(issue.secondary, isEmpty);
  });

  test('аналитика и слух меняются от выпуска к выпуску', () {
    NewspaperIssue build(int day) {
      return newspaperIssueFor(
        _world([
          NewsItem(
            day: day,
            title: 'Война объявлена',
            body: 'Страна A напала на страну B.',
            type: 'war',
            importance: NewsImportance.breaking,
          ),
        ], day: day),
      )!;
    }

    final first = build(5);
    final second = build(6);
    expect(first.analytics, isNot(second.analytics));
    expect(first.rumor, isNot(second.rumor));
  });

  test('рутинные новости не создают выпуск', () {
    final state = _world([
      const NewsItem(
        day: 5,
        title: 'Экономический отчёт',
        body: 'Всё стабильно.',
        type: 'economy',
      ),
    ]);

    expect(newspaperIssueFor(state), isNull);
  });

  test('прочитанный выпуск не показывается повторно', () {
    final state = _world([
      const NewsItem(
        day: 5,
        title: 'Мир',
        body: 'Стороны подписали мир.',
        type: 'diplomacy',
        importance: NewsImportance.major,
      ),
    ], readDay: 5);

    expect(newspaperIssueFor(state), isNull);
  });

  test('старое сохранение читает важность по умолчанию', () {
    final json = SaveCodec.encode(
      _world([
        const NewsItem(day: 5, title: 'Новость', body: 'Текст', type: 'news'),
      ]),
    );
    json['schemaVersion'] = 11;
    final rawNews = json['news'] as List;
    for (final item in rawNews) {
      (item as Map<String, dynamic>).remove('importance');
    }
    json.remove('alliances');
    json.remove('newspaperReadDay');

    final decoded = SaveCodec.decode(json);

    expect(decoded.news.first.importance, NewsImportance.normal);
    expect(decoded.newspaperReadDay, -1);
    expect(decoded.schemaVersion, currentSaveSchemaVersion);
  });
}
