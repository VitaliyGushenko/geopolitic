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

  static String get appTitle => text('Геополитика', 'Geopolitica');
  static String get appSubtitle => text(
    'Современный мир · регионы · дипломатия',
    'Modern world · regions · diplomacy',
  );
  static String get settingsTitle => text('Настройки', 'Settings');
  static String get settingsLanguage => text('Язык', 'Language');
  static String get settingsDarkTheme => text('Тёмная тема', 'Dark theme');
  static String get settingsDarkThemeBody => text(
    'Карта, меню, карточки и диалоги в тёмной палитре.',
    'Map, menus, cards and dialogs in the dark palette.',
  );
  static String get settingsColorblind => text(
    'Цветобезопасная карта',
    'Color-blind friendly map',
  );
  static String get settingsColorblindBody => text(
    'Палитра и стороны конфликта различаются не только цветом.',
    'Palette and conflict sides differ by more than color.',
  );
  static String get settingsReduceMotion => text(
    'Уменьшить движение',
    'Reduce motion',
  );
  static String get settingsReduceMotionBody => text(
    'Отключает пульсацию и лишние анимации карты.',
    'Disables pulsing and extra map animations.',
  );
  static String get settingsSound => text('Звук', 'Sound');
  static String get settingsSoundBody => text(
    'Системные клики и сигналы важных событий.',
    'System clicks and important event signals.',
  );
  static String get settingsVibration => text('Вибрация', 'Vibration');
  static String get settingsVibrationBody => text(
    'Короткий отклик на действия и важные события.',
    'Short feedback on actions and important events.',
  );
  static String get settingsTextSize => text('Размер текста', 'Text size');
  static String get settingsTextSizeBody => text(
    'Масштаб текста применяется ко всему интерфейсу и карте.',
    'Text scale applies to the whole interface and map.',
  );
  static String get settingsClose => text('Закрыть', 'Close');
  static String get aboutCreditIdea => text('Идея и разработка', 'Idea and code');
  static String get aboutCreditEngine => text('Движок', 'Engine');
  static String get aboutCreditMap => text('Карта и данные', 'Map and data');
  static String get aboutCreditSound => text('Звук', 'Sound');
}
