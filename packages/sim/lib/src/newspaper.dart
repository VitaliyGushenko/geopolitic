import 'models.dart';

class NewspaperIssue {
  const NewspaperIssue({
    required this.day,
    required this.headline,
    required this.lead,
    required this.analytics,
    required this.rumor,
    required this.main,
    required this.secondary,
    required this.type,
    required this.importance,
  });

  final int day;
  final String headline;
  final String lead;
  final String analytics;
  final String rumor;
  final NewsItem main;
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
    analytics: _analyticsFor(state, main),
    rumor: _rumorFor(state),
    main: main,
    secondary: secondary,
    type: main.type,
    importance: main.importance,
  );
}

String _analyticsFor(WorldState state, NewsItem main) {
  final player = state.countries[state.playerCountryId];
  final gdp = player?.gdp.toStringAsFixed(0) ?? '—';
  final wars = state.wars.length;
  final sanctions = state.sanctions
      .where((sanction) => sanction.isActiveOn(state.day))
      .length;
  final variants = switch (main.type) {
    'war' || 'military' => [
      'Военные расходы растут быстрее экономики. Войн в мире: $wars; '
          'каждая новая неделя делает восстановление дороже.',
      'Командование обещает перелом, но тыл уже считает потери. '
          'Эксперты советуют заранее готовить план восстановления.',
      'Пока фронт требует ресурсов, гражданские отрасли теряют '
          'инвестиции. Санкций в силе: $sanctions.',
    ],
    'economy' => [
      'Экономисты спорят, хватит ли запаса прочности. ВВП страны — '
          '$gdp млрд, но стоимость денег и долг важнее заголовков.',
      'Рынки реагируют неровно. Бизнес ждёт понятных правил, а не '
          'разовых вливаний.',
      'Бюджетный маневр возможен, но у него есть цена: либо налоги, '
          'либо долг, либо отложенные расходы.',
    ],
    'diplomacy' || 'alliance' => [
      'Переговоры идут тяжело: у каждой стороны свои красные линии. '
          'Влияние сейчас важнее громких заявлений.',
      'Партнёры готовы торговаться, но требуют гарантий. Ошибка в '
          'формулировке может стоить месяцев переговоров.',
      'Внешний баланс хрупок. Санкций в силе: $sanctions; '
          'это ограничивает пространство для сделок.',
    ],
    'politics' => [
      'Внутренний баланс важнее лозунгов. Элиты, регионы и улица '
          'тянут страну в разные стороны.',
      'Политические партнёры проверяют устойчивость власти. '
          'Компромисс сейчас дешевле кризиса потом.',
      'Общество устало от неопределённости. Решения, которые '
          'выглядят слабыми, быстро становятся дорогими.',
    ],
    _ => [
      'Событие выходит за рамки одной отрасли. Последствия проявятся '
          'в бюджете, стабильности и переговорах.',
      'Аналитики советуют смотреть на второй порядок эффектов: '
          'быстрая выгода может обернуться долгой нагрузкой.',
      'У новости есть цена, даже если она не указана в заголовке. '
          'Проверь казну, долг и поддержку элит.',
    ],
  };
  return variants[(state.day + main.title.length) % variants.length];
}

String _rumorFor(WorldState state) {
  final player = state.countries[state.playerCountryId];
  final country = player?.name ?? 'страна';
  final pool = [
    'Говорят, в кулуарах уже обсуждают следующий шаг $country.',
    'По слухам, часть элит ищет запасной канал связи с партнёрами.',
    'В коридорах власти шепчутся о новой бюджетной реформе.',
    'Не подтверждено: якобы готовится кадровая перестановка.',
    'Собеседники в бизнесе намекают на скорую сделку.',
    'Источники в дипломатических кругах не исключают нового саммита.',
  ];
  return pool[(state.day * 7 + state.news.length) % pool.length];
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
