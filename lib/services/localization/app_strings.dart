/// Минимальный слой локализации для новых экранов.
///
/// Полный вынос строк игры — отдельная задача; здесь собраны ключи,
/// которые уже готовы к переключению на английский без правок вёрстки.
enum AppLanguage {
  ru('ru', 'Русский'),
  en('en', 'English');

  const AppLanguage(this.code, this.label);

  final String code;
  final String label;
}

class AppStrings {
  const AppStrings._();

  static AppLanguage language = AppLanguage.ru;

  static bool get isEnglish => language == AppLanguage.en;

  static String text(String ru, String en) => isEnglish ? en : ru;

  static String get aboutTitle => text('О игре', 'About');
  static String get aboutIntro => text(
    '«Геополитика» — стратегическая песочница о политике, экономике, '
        'дипломатии и войнах. Одна карта, много стран и разные пути к цели.',
    'Geopolitica is a strategy sandbox about politics, economy, diplomacy '
        'and war. One map, many countries and different paths to your goal.',
  );
  static String get aboutVersion => text('Версия', 'Version');
  static String get aboutCredits => text('Кредиты', 'Credits');
  static String get aboutClose => text('Закрыть', 'Close');
  static String get aboutIdea => text('Идея и разработка', 'Idea and code');
  static String get aboutEngine => text('Движок', 'Engine');
  static String get aboutMap => text('Карта и данные', 'Map and data');
  static String get aboutSound => text('Звук', 'Sound');
  static String get aboutThanks => text(
    'Спасибо всем, кто тестировал партии, присылал отчёты '
        'и помогал делать мир живее.',
    'Thanks to everyone who playtested, sent reports and helped '
        'make the world feel alive.',
  );
  static String get newspaperAnalytics => text('АНАЛИТИКА', 'ANALYSIS');
  static String get newspaperRumors => text('СЛУХИ', 'RUMORS');
}
