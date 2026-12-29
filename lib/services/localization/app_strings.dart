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

  static String get menuQuickSave => text('Быстрое сохранение', 'Quick save');
  static String get menuSaveSlots => text('Слоты сохранения', 'Save slots');
  static String get menuMapLayers => text('Слои карты', 'Map layers');
  static String get menuChronicle => text('Хроника мира', 'World chronicle');
  static String get menuDaySummary => text('Итоги дня', 'Day summary');
  static String get menuAdvisor => text('Советник', 'Advisor');
  static String get menuVoiceOverview => text(
    'Озвучить обзор',
    'Read overview',
  );
  static String get menuSettings => text('Настройки', 'Settings');
  static String get menuHelp => text(
    'Помощь и обучение',
    'Help & tutorial',
  );
  static String get menuAbout => text('О игре', 'About');
  static String get menuWorldCode => text('Код мира', 'World code');
  static String get menuSave => text('Сохранить', 'Save');
  static String get menuLoad => text('Загрузить', 'Load');

  static String get exitTitle => text('Выйти из партии?', 'Leave the game?');
  static String get exitUnsaved => text(
    'В партии есть несохранённые изменения.',
    'There are unsaved changes in this game.',
  );
  static String get exitStay => text('Остаться', 'Stay');
  static String get exitDiscard => text(
    'Выйти без сохранения',
    'Leave without saving',
  );
  static String get exitSave => text(
    'Сохранить и выйти',
    'Save and leave',
  );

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

  // Стартовая страница.
  static String get startContinue => text('Продолжить', 'Continue');
  static String get startNewGame => text('Новая игра', 'New game');
  static String get startLoad => text('Загрузить', 'Load');
  static String get startNoSaves => text(
    'Сохранений пока нет',
    'No saves yet',
  );
  static String get startHistory => text(
    'История и достижения',
    'History & achievements',
  );
  static String get startHowToPlay => text('Как играть', 'How to play');
  static String get startSettings => text('Настройки', 'Settings');
  static String get startAbout => text('Об игре', 'About');
  static String get startUpdates => text('Обновления', 'Updates');
  static String get back => text('Назад', 'Back');
  static String get close => text('Закрыть', 'Close');
  static String get cancel => text('Отмена', 'Cancel');
  static String get delete => text('Удалить', 'Delete');
  static String get day => text('день', 'day');

  // Новая игра и сложность.
  static String get newGameTitle => text('Новая игра', 'New game');
  static String get chooseDifficulty => text(
    'Выбери сложность',
    'Choose difficulty',
  );
  static String get difficultyHint => text(
    'Сложность меняет экономику игрока и качество решений ИИ. '
        'В ходе партии её изменить нельзя.',
    'Difficulty changes the player economy and the quality of AI '
        'decisions. It cannot be changed mid-game.',
  );
  static String get difficultyEconomy => text('Экономика', 'Economy');
  static String get difficultyAi => text('ИИ', 'AI');
  static String get advanced => text('Дополнительно', 'Advanced');
  static String get scenarioLabel => text('Сценарий мира', 'World scenario');
  static String get challengeLabel => text('Испытание', 'Challenge');
  static String get horizonLabel => text('Длина партии', 'Game length');
  static String get seedLabel => text(
    'Код мира (необязательно)',
    'World code (optional)',
  );
  static String get seedHint => text('например, 2E7X9K', 'e.g. 2E7X9K');
  static String get seedHelper => text(
    'Один и тот же код — один и тот же мир.',
    'Same code — same world.',
  );
  static String get chooseCountry => text(
    'Выбрать страну',
    'Choose country',
  );
  static String get newGameMapHint => text(
    'Выбери страну на карте',
    'Pick a country on the map',
  );
  static String get difficultyLocked => text(
    'Сложность партии',
    'Game difficulty',
  );

  // Загрузка сохранений.
  static String get loadTitle => text('Загрузка', 'Load game');
  static String get loadEmpty => text('Сохранений нет', 'No saves');
  static String get autoSave => text('Автосохранение', 'Autosave');
  static String get slot => text('Слот', 'Slot');
  static String get emptySlot => text('Пусто', 'Empty');
  static String get deleteSaveTitle => text(
    'Удалить сохранение?',
    'Delete save?',
  );
  static String get deleteAutosaveBody => text(
    'Автосохранение будет удалено. Партию нельзя будет продолжить.',
    'Autosave will be deleted. This run will not be available to continue.',
  );
  static String get saveOverwriteTitle => text(
    'Начать новую игру?',
    'Start a new game?',
  );
  static String get saveOverwriteBody => text(
    'Автосохранение текущей партии будет заменено.',
    'The current autosave will be replaced.',
  );
  static String get saveToSlotAndStart => text(
    'Сохранить в слот и начать',
    'Save to slot and start',
  );
  static String get startWithoutSaving => text(
    'Начать без сохранения',
    'Start without saving',
  );
  static String get noFreeSlot => text(
    'Свободных слотов нет: можно начать только без сохранения '
        'или отменить.',
    'No free slots: you can only start without saving or cancel.',
  );
}

