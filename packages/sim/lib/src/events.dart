import 'dart:math' as math;

import 'models.dart';
import 'resources.dart';
import 'rng.dart';
import 'war.dart';

class EventEffects {
  const EventEffects({
    this.treasuryShare = 0,
    this.gdpShare = 0,
    this.debtShare = 0,
    this.stability = 0,
    this.legitimacy = 0,
    this.corruption = 0,
    this.eliteSupport = 0,
    this.taxRate = 0,
    this.militaryShare = 0,
    this.socialShare = 0,
    this.intelShare = 0,
    this.infraShare = 0,
    this.infrastructure = 0,
    this.armyShare = 0,
    this.influence = 0,
    this.relationDelta = 0,
  });

  /// Доля ВВП, которая уходит в казну или тратится.
  final double treasuryShare;

  /// Немедленное изменение ВВП, доля.
  final double gdpShare;

  /// Дополнительный долг, доля ВВП.
  final double debtShare;

  final double stability;
  final double legitimacy;
  final double corruption;
  final double eliteSupport;
  final double taxRate;
  final double militaryShare;
  final double socialShare;
  final double intelShare;
  final double infraShare;
  final double infrastructure;
  final double armyShare;
  final int influence;
  final int relationDelta;
}

class EventChoice {
  const EventChoice({
    required this.label,
    required this.description,
    required this.effects,
    this.flag,
  });

  final String label;
  final String description;
  final EventEffects effects;

  /// Флаг цепочки, который запоминает этот выбор.
  final String? flag;
}

class GameEvent {
  const GameEvent({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.choices,
    this.weight = 10,
    this.minDay = 0,
    this.minStability,
    this.maxStability,
    this.minDebtRatio,
    this.requiresWar = false,
    this.requiresPeace = false,
    this.targetNeighbor = false,
    this.continent = '',
    this.resource,
    this.minTech,
    this.requiresEnergyImport = false,
    this.requiresAlliance = false,
    this.ambition,
    this.government,
    this.minCorruption,
    this.minInflation,
    this.maxInflation,
    this.countryIds = const <String>{},
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final List<EventChoice> choices;
  final int weight;
  final int minDay;
  final double? minStability;
  final double? maxStability;
  final double? minDebtRatio;
  final bool requiresWar;
  final bool requiresPeace;
  final bool targetNeighbor;

  /// Событие только для страны этого континента; пусто — для всех.
  final String continent;

  /// Событие для экспортёра ресурса; null — без ограничения.
  final ResourceKind? resource;

  final double? minTech;

  /// Событие для страны, которая импортирует энергоносители.
  final bool requiresEnergyImport;

  /// Событие для страны в военном союзе.
  final bool requiresAlliance;

  /// Событие только для выбранной национальной цели.
  final NationalAmbition? ambition;

  /// Событие только для этого типа правления.
  final GovernmentType? government;

  final double? minCorruption;
  final double? minInflation;
  final double? maxInflation;

  /// Событие только для этих стран; пусто — для всех подходящих.
  final Set<String> countryIds;
}

class EventTrigger {
  const EventTrigger(this.event, this.targetCountryId);

  final GameEvent event;
  final String targetCountryId;
}

const List<GameEvent> gameEvents = [
  GameEvent(
    id: 'oil_price_jump',
    title: 'Скачок цен на нефть',
    body:
        'Мировые цены на энергоносители резко выросли. '
        'Промышленность жалуется на дорогое топливо, а население — на счета.',
    type: 'economy',
    weight: 9,
    choices: [
      EventChoice(
        label: 'Субсидировать топливо',
        description: 'Дорого для казны, но спокойнее для людей.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 3,
          socialShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Отпустить цены',
        description: 'Рынок справится, бюджет сохранит средства.',
        effects: EventEffects(
          treasuryShare: 0.006,
          stability: -4,
          gdpShare: -0.004,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'economic_crisis',
    title: 'Экономический кризис',
    body:
        'Замедление мировой экономики добралось до страны. '
        'Бизнес просит поддержки, оппозиция требует решительных мер.',
    type: 'economy',
    weight: 8,
    minDebtRatio: 0.55,
    choices: [
      EventChoice(
        label: 'Пакет стимулирования',
        description: 'Деньги в экономику, но дефицит вырастет.',
        effects: EventEffects(
          treasuryShare: -0.02,
          gdpShare: 0.012,
          stability: 2,
          debtShare: 0.01,
        ),
      ),
      EventChoice(
        label: 'Жёсткая экономия',
        description: 'Бюджет стабилизируется, но людям будет тяжело.',
        effects: EventEffects(
          treasuryShare: 0.01,
          stability: -5,
          socialShare: -0.01,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'protests',
    title: 'Протесты',
    body:
        'На улицах крупных городов собираются тысячи людей. '
        'Повод — рост цен и недоверие к власти.',
    type: 'politics',
    weight: 10,
    maxStability: 45,
    choices: [
      EventChoice(
        label: 'Начать диалог',
        description: 'Уступки и переговоры снизят напряжение.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 5,
          socialShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Разогнать митинг',
        description: 'Быстро, но общество запомнит.',
        effects: EventEffects(stability: -4, influence: -1, armyShare: 0.01),
      ),
    ],
  ),
  GameEvent(
    id: 'corruption_scandal',
    title: 'Коррупционный скандал',
    body:
        'Журналисты обнаружили схему хищений в правительстве. '
        'Общество требует имен и наказаний.',
    type: 'politics',
    weight: 9,
    choices: [
      EventChoice(
        label: 'Показательное расследование',
        description: 'Ударит по репутации элит, но укрепит доверие.',
        effects: EventEffects(
          treasuryShare: -0.005,
          stability: 3,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Замять дело',
        description: 'Элиты спокойны, общество — нет.',
        effects: EventEffects(
          treasuryShare: 0.004,
          stability: -4,
          influence: -1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'natural_disaster',
    title: 'Стихийное бедствие',
    body:
        'Сильное наводнение разрушило дороги и дома в нескольких регионах. '
        'Люди ждут помощи.',
    type: 'disaster',
    weight: 9,
    choices: [
      EventChoice(
        label: 'Крупная помощь',
        description: 'Дорого, но восстанавливает доверие.',
        effects: EventEffects(
          treasuryShare: -0.015,
          stability: 4,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Минимальные меры',
        description: 'Сэкономит бюджет, но вызовет недовольство.',
        effects: EventEffects(
          treasuryShare: -0.004,
          stability: -3,
          infrastructure: -1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'migration_crisis',
    title: 'Миграционный кризис',
    body:
        'На границе скопились беженцы. Соседи просят помощи, '
        'а внутри страны растёт напряжение.',
    type: 'politics',
    weight: 7,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Принять беженцев',
        description: 'Гуманитарный жест и рост экономики.',
        effects: EventEffects(gdpShare: 0.006, stability: -3, relationDelta: 8),
      ),
      EventChoice(
        label: 'Закрыть границу',
        description: 'Внутреннее спокойствие ценой отношений.',
        effects: EventEffects(stability: 2, relationDelta: -8),
      ),
    ],
  ),
  GameEvent(
    id: 'tech_breakthrough',
    title: 'Технологический прорыв',
    body:
        'Лаборатории страны совершили прорыв. '
        'Правительство решает, как распорядиться результатом.',
    type: 'tech',
    weight: 7,
    minStability: 50,
    choices: [
      EventChoice(
        label: 'Вложиться в развитие',
        description: 'Долгий эффект для экономики.',
        effects: EventEffects(
          treasuryShare: -0.01,
          gdpShare: 0.015,
          infraShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Продать лицензию',
        description: 'Быстрые деньги, меньше долгосрочной выгоды.',
        effects: EventEffects(treasuryShare: 0.012, gdpShare: 0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'cyberattack',
    title: 'Кибератака',
    body:
        'Хакеры атаковали государственные системы. '
        'Пострадали банки и инфраструктура.',
    type: 'tech',
    weight: 8,
    choices: [
      EventChoice(
        label: 'Усилить киберзащиту',
        description: 'Инвестиции в безопасность.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 2,
          intelShare: 0.002,
        ),
      ),
      EventChoice(
        label: 'Не поддаваться панике',
        description: 'Минимальные расходы, но риск повторения.',
        effects: EventEffects(
          treasuryShare: -0.002,
          stability: -2,
          gdpShare: -0.002,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'diplomatic_incident',
    title: 'Дипломатический инцидент',
    body:
        'На границе произошёл инцидент с участием соседней страны. '
        'Обе стороны обвиняют друг друга.',
    type: 'diplomacy',
    weight: 9,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Принести извинения',
        description: 'Конфликт угаснет, но оппозиция назовёт это слабостью.',
        effects: EventEffects(relationDelta: 10, stability: -1),
      ),
      EventChoice(
        label: 'Занять жёсткую позицию',
        description: 'Внутренняя поддержка и испорченные отношения.',
        effects: EventEffects(
          relationDelta: -12,
          stability: 2,
          armyShare: 0.01,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'ultimatum',
    title: 'Ультиматум',
    body:
        'Соседняя страна выдвинула ультиматум. '
        'Уступки сохранят мир, отказ — покажет характер.',
    type: 'diplomacy',
    weight: 6,
    minDay: 30,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Пойти на переговоры',
        description: 'Мир и отношения дороже.',
        effects: EventEffects(
          treasuryShare: -0.01,
          relationDelta: 8,
          stability: 1,
        ),
      ),
      EventChoice(
        label: 'Отказаться',
        description: 'Гордость и армия, но риск войны.',
        effects: EventEffects(
          relationDelta: -15,
          stability: 3,
          armyShare: 0.02,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'elections',
    title: 'Выборы',
    body:
        'Приближаются выборы. Кампания может укрепить власть '
        'или обернуться потерями.',
    type: 'politics',
    weight: 6,
    minDay: 60,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Активная кампания',
        description: 'Дорого, но повышает шансы.',
        effects: EventEffects(treasuryShare: -0.01, stability: 4, influence: 1),
      ),
      EventChoice(
        label: 'Полагаться на результат',
        description: 'Без лишних трат, но с риском.',
        effects: EventEffects(stability: -2, influence: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'coup_attempt',
    title: 'Попытка переворота',
    body:
        'Часть армии и элит готовит переворот. '
        'Нужно действовать быстро.',
    type: 'politics',
    weight: 7,
    minDay: 60,
    maxStability: 30,
    choices: [
      EventChoice(
        label: 'Чистка силовиков',
        description: 'Жёстко, но устраняет угрозу.',
        effects: EventEffects(stability: -2, armyShare: -0.03, influence: 1),
      ),
      EventChoice(
        label: 'Переговоры с заговорщиками',
        description: 'Дорого, но без крови.',
        effects: EventEffects(
          treasuryShare: -0.01,
          stability: 3,
          socialShare: 0.005,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'drought',
    title: 'Засуха',
    body:
        'Урожай погиб из-за жары. Цены на продукты растут, '
        'фермеры требуют поддержки.',
    type: 'disaster',
    weight: 8,
    choices: [
      EventChoice(
        label: 'Импортировать продовольствие',
        description: 'Дорого, но полки не опустеют.',
        effects: EventEffects(treasuryShare: -0.012, stability: 2),
      ),
      EventChoice(
        label: 'Ввести нормирование',
        description: 'Экономия, но недовольство.',
        effects: EventEffects(
          treasuryShare: 0.004,
          stability: -3,
          gdpShare: -0.004,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'flood',
    title: 'Наводнение',
    body:
        'Реки вышли из берегов. Разрушены мосты и дороги, '
        'пострадали десятки тысяч людей.',
    type: 'disaster',
    weight: 8,
    choices: [
      EventChoice(
        label: 'Экстренные фонды',
        description: 'Быстрая помощь и восстановление.',
        effects: EventEffects(
          treasuryShare: -0.015,
          stability: 4,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Восстанавливать постепенно',
        description: 'Меньше расходов сейчас.',
        effects: EventEffects(
          treasuryShare: -0.004,
          stability: -3,
          infrastructure: -2,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'earthquake',
    title: 'Землетрясение',
    body:
        'Мощное землетрясение разрушило город. '
        'Нужны спасатели, деньги и техника.',
    type: 'disaster',
    weight: 6,
    choices: [
      EventChoice(
        label: 'Мобилизовать ресурсы',
        description: 'Максимальная помощь пострадавшим.',
        effects: EventEffects(
          treasuryShare: -0.018,
          stability: 5,
          infrastructure: -1,
        ),
      ),
      EventChoice(
        label: 'Ограничиться базовыми мерами',
        description: 'Бюджет важнее, но люди видят разницу.',
        effects: EventEffects(
          treasuryShare: -0.005,
          stability: -4,
          infrastructure: -2,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'pandemic_scare',
    title: 'Угроза эпидемии',
    body:
        'В соседних странах вспыхнула опасная инфекция. '
        'Врачи просят ввести меры заранее.',
    type: 'disaster',
    weight: 7,
    choices: [
      EventChoice(
        label: 'Ввести ограничения',
        description: 'Сдержит болезнь, но ударит по экономике.',
        effects: EventEffects(
          gdpShare: -0.008,
          stability: 3,
          socialShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Пока не паниковать',
        description: 'Экономика работает, риск выше.',
        effects: EventEffects(stability: -3, gdpShare: -0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'energy_crisis',
    title: 'Энергетический кризис',
    body:
        'Энергосистема на пределе. Отключения уже начались '
        'в промышленных районах.',
    type: 'economy',
    weight: 7,
    choices: [
      EventChoice(
        label: 'Инвестировать в генерацию',
        description: 'Дорого, но решает проблему.',
        effects: EventEffects(
          treasuryShare: -0.012,
          gdpShare: 0.006,
          infraShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Ввести график отключений',
        description: 'Сэкономит деньги, но замедлит экономику.',
        effects: EventEffects(stability: -3, gdpShare: -0.006),
      ),
    ],
  ),
  GameEvent(
    id: 'port_strike',
    title: 'Транспортная забастовка',
    body:
        'Водители и логисты остановили перевозки. '
        'Экспорт под угрозой.',
    type: 'economy',
    weight: 6,
    choices: [
      EventChoice(
        label: 'Поднять зарплаты',
        description: 'Быстрое соглашение с профсоюзом.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 3,
          socialShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Заменить бастующих',
        description: 'Грузы пойдут, но конфликт останется.',
        effects: EventEffects(stability: -2, gdpShare: 0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'bank_failure',
    title: 'Крах банка',
    body:
        'Один из крупнейших банков на грани банкротства. '
        'Вкладчики выстраиваются в очереди.',
    type: 'economy',
    weight: 6,
    minDebtRatio: 0.5,
    choices: [
      EventChoice(
        label: 'Спасти банк',
        description: 'Дорого, но защищает сбережения.',
        effects: EventEffects(
          treasuryShare: -0.02,
          debtShare: 0.01,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Позволить обанкротиться',
        description: 'Рынок сам разберётся, но паника возможна.',
        effects: EventEffects(
          gdpShare: -0.01,
          stability: -4,
          treasuryShare: 0.004,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'currency_crisis',
    title: 'Валютный кризис',
    body:
        'Национальная валюта резко ослабла. '
        'Импорт дорожает, инвесторы нервничают.',
    type: 'economy',
    weight: 6,
    choices: [
      EventChoice(
        label: 'Поднять ставку',
        description: 'Поддержит валюту, но затормозит рост.',
        effects: EventEffects(
          treasuryShare: 0.005,
          gdpShare: -0.005,
          stability: -1,
        ),
      ),
      EventChoice(
        label: 'Печатать деньги',
        description: 'Зальёт дыры, но разгонит цены.',
        effects: EventEffects(gdpShare: 0.008, stability: -4, debtShare: 0.005),
      ),
    ],
  ),
  GameEvent(
    id: 'refugee_wave',
    title: 'Волна беженцев',
    body:
        'Через границу идут тысячи людей, спасающихся от войны. '
        'Лагеря переполнены.',
    type: 'politics',
    weight: 6,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Разместить беженцев',
        description: 'Гуманитарная ответственность и расходы.',
        effects: EventEffects(
          treasuryShare: -0.01,
          stability: -2,
          relationDelta: 8,
        ),
      ),
      EventChoice(
        label: 'Усилить границу',
        description: 'Спокойнее внутри, хуже с соседями.',
        effects: EventEffects(stability: 2, relationDelta: -8, armyShare: 0.01),
      ),
    ],
  ),
  GameEvent(
    id: 'border_skirmish',
    title: 'Пограничная перестрелка',
    body:
        'На границе произошла перестрелка. '
        'Обе стороны заявляют о провокации.',
    type: 'military',
    weight: 6,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Снизить напряжение',
        description: 'Совместное расследование и переговоры.',
        effects: EventEffects(relationDelta: 8, stability: -1),
      ),
      EventChoice(
        label: 'Ответить силой',
        description: 'Внутренняя поддержка и риск войны.',
        effects: EventEffects(
          relationDelta: -15,
          stability: 3,
          armyShare: 0.02,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'arms_deal',
    title: 'Выгодная оружейная сделка',
    body:
        'Иностранный партнёр предлагает крупный контракт на закупку вооружений. '
        'Армия ждёт решения.',
    type: 'military',
    weight: 6,
    requiresWar: true,
    choices: [
      EventChoice(
        label: 'Купить вооружение',
        description: 'Дорого, но усилит армию.',
        effects: EventEffects(
          treasuryShare: -0.015,
          armyShare: 0.06,
          militaryShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Развивать своё производство',
        description: 'Медленнее, но полезнее для экономики.',
        effects: EventEffects(
          gdpShare: 0.005,
          armyShare: 0.02,
          infraShare: 0.005,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'spy_scandal',
    title: 'Шпионский скандал',
    body:
        'Контрразведка задержала агентов соседней страны. '
        'Пресса требует реакции.',
    type: 'diplomacy',
    weight: 6,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Выслать дипломатов',
        description: 'Жёсткий ответ и внутренняя поддержка.',
        effects: EventEffects(relationDelta: -10, stability: 2, influence: 1),
      ),
      EventChoice(
        label: 'Тихая сделка',
        description: 'Обменять агентов без шума.',
        effects: EventEffects(
          treasuryShare: -0.005,
          relationDelta: 5,
          intelShare: 0.002,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'terrorist_attack',
    title: 'Теракт',
    body:
        'В крупном городе произошёл теракт. '
        'Общество требует ответа и защиты.',
    type: 'security',
    weight: 5,
    choices: [
      EventChoice(
        label: 'Усилить безопасность',
        description: 'Больше полномочий и расходов.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 3,
          armyShare: 0.01,
          intelShare: 0.003,
        ),
      ),
      EventChoice(
        label: 'Работать с причинами',
        description: 'Социальные программы вместо репрессий.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 4,
          socialShare: 0.008,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'infrastructure_collapse',
    title: 'Обрушение инфраструктуры',
    body:
        'Из-за износа обрушился мост. Есть пострадавшие. '
        'Эксперты предупреждают о других аварийных объектах.',
    type: 'disaster',
    weight: 6,
    choices: [
      EventChoice(
        label: 'Срочная реконструкция',
        description: 'Дорого, но безопасно.',
        effects: EventEffects(
          treasuryShare: -0.018,
          infrastructure: 2,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Отложить ремонт',
        description: 'Сэкономит бюджет, риск остаётся.',
        effects: EventEffects(
          treasuryShare: -0.003,
          infrastructure: -2,
          stability: -3,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'corruption_probe',
    title: 'Антикоррупционное расследование',
    body:
        'Прокуратура начала дело против ближайших соратников. '
        'Решение может изменить расстановку сил.',
    type: 'politics',
    weight: 6,
    choices: [
      EventChoice(
        label: 'Сотрудничать',
        description: 'Прозрачность укрепит доверие.',
        effects: EventEffects(
          stability: 3,
          influence: 1,
          treasuryShare: -0.004,
        ),
      ),
      EventChoice(
        label: 'Заблокировать дело',
        description: 'Сохранит команду, но ударит по репутации.',
        effects: EventEffects(
          stability: -3,
          influence: -1,
          treasuryShare: 0.003,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'opposition_rise',
    title: 'Рост оппозиции',
    body:
        'Оппозиция набирает популярность и требует досрочных выборов. '
        'Игнорировать её становится всё сложнее.',
    type: 'politics',
    weight: 7,
    maxStability: 50,
    choices: [
      EventChoice(
        label: 'Предложить коалицию',
        description: 'Разделит ответственность и снизит напряжение.',
        effects: EventEffects(stability: 4, taxRate: 0.01, socialShare: 0.005),
      ),
      EventChoice(
        label: 'Ужесточить контроль',
        description: 'Быстро, но поляризует общество.',
        effects: EventEffects(stability: -3, influence: 1, armyShare: 0.01),
      ),
    ],
  ),
  GameEvent(
    id: 'general_strike',
    title: 'Всеобщая забастовка',
    body:
        'Профсоюзы остановили транспорт и предприятия. '
        'Экономика теряет деньги каждый день.',
    type: 'economy',
    weight: 6,
    maxStability: 50,
    choices: [
      EventChoice(
        label: 'Повысить зарплаты',
        description: 'Компромисс и возвращение к работе.',
        effects: EventEffects(
          treasuryShare: -0.01,
          stability: 3,
          socialShare: 0.01,
        ),
      ),
      EventChoice(
        label: 'Сломать забастовку',
        description: 'Экономика заработает, общество запомнит.',
        effects: EventEffects(stability: -4, gdpShare: 0.005, armyShare: 0.005),
      ),
    ],
  ),
  GameEvent(
    id: 'investment_boom',
    title: 'Инвестиционный бум',
    body:
        'Иностранные инвесторы проявляют интерес к стране. '
        'Можно вложиться в инфраструктуру или зафиксировать прибыль.',
    type: 'economy',
    weight: 7,
    minStability: 60,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Направить в инфраструктуру',
        description: 'Долгосрочный рост.',
        effects: EventEffects(
          treasuryShare: -0.008,
          gdpShare: 0.012,
          infraShare: 0.005,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Пополнить бюджет',
        description: 'Быстрые деньги.',
        effects: EventEffects(treasuryShare: 0.012, gdpShare: 0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'tourism_boom',
    title: 'Туристический бум',
    body:
        'Страна стала популярным направлением. '
        'Отели переполнены, а местные жалуются на цены.',
    type: 'economy',
    weight: 6,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Развивать туризм',
        description: 'Инвестиции в сервис и рекламу.',
        effects: EventEffects(
          treasuryShare: -0.005,
          gdpShare: 0.008,
          infraShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Ввести туристический налог',
        description: 'Деньги в бюджет, но поток может снизиться.',
        effects: EventEffects(treasuryShare: 0.008, stability: -1),
      ),
    ],
  ),
  GameEvent(
    id: 'resource_discovery',
    title: 'Крупное месторождение',
    body:
        'Геологи нашли перспективное месторождение. '
        'Нужно решить, разрабатывать его самостоятельно или с иностранцами.',
    type: 'economy',
    weight: 5,
    choices: [
      EventChoice(
        label: 'Государственная разработка',
        description: 'Дорого, но прибыль останется в стране.',
        effects: EventEffects(
          treasuryShare: -0.012,
          gdpShare: 0.015,
          infraShare: 0.005,
        ),
      ),
      EventChoice(
        label: 'Иностранная концессия',
        description: 'Быстрые инвестиции и доля прибыли.',
        effects: EventEffects(
          treasuryShare: 0.015,
          gdpShare: 0.006,
          relationDelta: 5,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'trade_deal_offer',
    title: 'Предложение торговой сделки',
    body:
        'Соседняя страна предлагает расширить торговлю. '
        'Это укрепит связи, но откроет рынок конкуренции.',
    type: 'diplomacy',
    weight: 8,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Подписать соглашение',
        description: 'Рост экономики и отношения.',
        effects: EventEffects(
          relationDelta: 10,
          gdpShare: 0.008,
          treasuryShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Отказаться',
        description: 'Защита рынка, но холод в отношениях.',
        effects: EventEffects(relationDelta: -5, stability: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'sanctions_threat',
    title: 'Угроза санкций',
    body:
        'Соседняя страна готовит санкции. '
        'Можно пойти на уступки или ответить зеркально.',
    type: 'diplomacy',
    weight: 6,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Провести переговоры',
        description: 'Снимет угрозу, но потребует расходов.',
        effects: EventEffects(
          treasuryShare: -0.005,
          relationDelta: 6,
          stability: 1,
        ),
      ),
      EventChoice(
        label: 'Ответить зеркально',
        description: 'Покажет силу, но торговля пострадает.',
        effects: EventEffects(
          relationDelta: -10,
          stability: 2,
          gdpShare: -0.004,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'peace_initiative',
    title: 'Мирная инициатива',
    body:
        'Международные посредники предлагают начать переговоры '
        'о прекращении войны.',
    type: 'diplomacy',
    weight: 6,
    requiresWar: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Поддержать переговоры',
        description: 'Мирный путь и рост влияния.',
        effects: EventEffects(stability: 3, influence: 1, relationDelta: 8),
      ),
      EventChoice(
        label: 'Продолжать войну',
        description: 'Армия и решимость.',
        effects: EventEffects(
          stability: -2,
          armyShare: 0.02,
          relationDelta: -5,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'military_exercise',
    title: 'Военные учения',
    body:
        'Генеральный штаб предлагает провести крупные учения '
        'у границы соседа.',
    type: 'military',
    weight: 6,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Провести учения',
        description: 'Демонстрация силы и рост армии.',
        effects: EventEffects(
          treasuryShare: -0.006,
          armyShare: 0.03,
          relationDelta: -5,
        ),
      ),
      EventChoice(
        label: 'Отменить',
        description: 'Экономия и спокойные отношения.',
        effects: EventEffects(
          stability: 1,
          relationDelta: 3,
          treasuryShare: 0.002,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'coup_suppressed',
    title: 'Подавленный мятеж',
    body:
        'Службы предотвратили мятеж. '
        'Нужно решить, как поступить с участниками и обществом.',
    type: 'politics',
    weight: 5,
    minDay: 60,
    maxStability: 40,
    choices: [
      EventChoice(
        label: 'Наградить лояльных',
        description: 'Укрепит армию и власть.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 3,
          armyShare: 0.01,
        ),
      ),
      EventChoice(
        label: 'Провести реформы',
        description: 'Снизит причины недовольства.',
        effects: EventEffects(stability: 4, socialShare: 0.01, taxRate: 0.01),
      ),
    ],
  ),
  GameEvent(
    id: 'tech_leak',
    title: 'Утечка технологий',
    body:
        'Секретные разработки попали в руки конкурентов. '
        'Скандал может ударить по репутации.',
    type: 'tech',
    weight: 5,
    choices: [
      EventChoice(
        label: 'Провести расследование',
        description: 'Прозрачность и контрразведка.',
        effects: EventEffects(
          treasuryShare: -0.005,
          stability: 2,
          intelShare: 0.002,
        ),
      ),
      EventChoice(
        label: 'Скрыть утечку',
        description: 'Меньше шума, но риск повторения.',
        effects: EventEffects(
          stability: -2,
          gdpShare: 0.003,
          intelShare: -0.001,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'food_crisis',
    title: 'Продовольственный кризис',
    body:
        'Цены на продукты растут быстрее зарплат. '
        'Люди требуют действий.',
    type: 'economy',
    weight: 7,
    choices: [
      EventChoice(
        label: 'Импортировать продукты',
        description: 'Стабилизирует рынок.',
        effects: EventEffects(treasuryShare: -0.012, stability: 3),
      ),
      EventChoice(
        label: 'Заморозить цены',
        description: 'Поможет людям, но ударит по производителям.',
        effects: EventEffects(
          stability: -2,
          treasuryShare: 0.003,
          gdpShare: -0.003,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'climate_summit',
    title: 'Климатический саммит',
    body:
        'Страну приглашают присоединиться к климатическому соглашению. '
        'Это репутация и обязательства.',
    type: 'diplomacy',
    weight: 5,
    requiresPeace: true,
    targetNeighbor: true,
    choices: [
      EventChoice(
        label: 'Присоединиться',
        description: 'Экология и международный авторитет.',
        effects: EventEffects(
          treasuryShare: -0.008,
          relationDelta: 8,
          stability: 2,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Отказаться',
        description: 'Свобода рук и экономия.',
        effects: EventEffects(
          treasuryShare: 0.004,
          relationDelta: -5,
          stability: -1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'energy_boom',
    title: 'Энергетический бум',
    body:
        'Мировые цены на энергоносители выросли. Экспортёры получают '
        'сверхдоходы, но общество требует вложить их в развитие.',
    type: 'economy',
    weight: 8,
    countryIds: {'SAU', 'ARE', 'QAT', 'KWT', 'IRN', 'IRQ', 'KAZ', 'AZE', 'TKM', 'OMN', 'BRN', 'IDN', 'MYS'},
    resource: ResourceKind.energy,
    choices: [
      EventChoice(
        label: 'Создать фонд развития',
        description: 'Долгосрочная инфраструктура вместо быстрых денег.',
        effects: EventEffects(
          treasuryShare: 0.012,
          infrastructure: 2,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Раздать субсидии',
        description: 'Люди довольны, инфраструктура ждёт.',
        effects: EventEffects(
          treasuryShare: 0.006,
          stability: 4,
          socialShare: 0.005,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'harvest_failure',
    title: 'Неурожай',
    body:
        'Засуха уничтожила часть урожая. Продовольствие дорожает, '
        'соседи предлагают помощь на своих условиях.',
    type: 'economy',
    weight: 8,
    countryIds: {'ZAF', 'NGA', 'ETH', 'KEN', 'EGY', 'MAR', 'DZA', 'TUN', 'GHA', 'CIV', 'SEN', 'TZA', 'UGA', 'ZMB', 'ZWE', 'MOZ', 'MDG', 'SDN', 'SDS'},
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Закупить продовольствие',
        description: 'Дорого, но рынок стабилен.',
        effects: EventEffects(treasuryShare: -0.014, stability: 3),
      ),
      EventChoice(
        label: 'Ввести карточки',
        description: 'Дешевле, но общество напряжено.',
        effects: EventEffects(
          treasuryShare: -0.004,
          stability: -5,
          socialShare: -0.005,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'tech_breakthrough_regional',
    title: 'Технологический прорыв',
    body:
        'Лаборатории страны совершили прорыв. Нужно решить, '
        'продавать технологию или вкладывать в собственное производство.',
    type: 'tech',
    weight: 6,
    minTech: 7,
    choices: [
      EventChoice(
        label: 'Внедрить у себя',
        description: 'Долгий рост производительности.',
        effects: EventEffects(
          gdpShare: 0.008,
          infrastructure: 1,
          treasuryShare: -0.006,
        ),
      ),
      EventChoice(
        label: 'Продать лицензии',
        description: 'Быстрые деньги и внешнее влияние.',
        effects: EventEffects(
          treasuryShare: 0.012,
          influence: 1,
          relationDelta: 2,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'migration_route',
    title: 'Миграционный маршрут',
    body:
        'Через страну пошёл новый миграционный маршрут. '
        'Города просят поддержки, приграничные регионы — контроля.',
    type: 'politics',
    weight: 7,
    countryIds: {'DEU', 'FRA', 'GBR', 'ITA', 'ESP', 'GRC', 'SWE', 'AUT', 'NLD', 'BEL', 'POL', 'HUN', 'SRB', 'BIH', 'MKD', 'ALB', 'BGR', 'ROU', 'HRV', 'SVN', 'CHE', 'DNK', 'NOR', 'FIN', 'MLT', 'CYP', 'UKR', 'MDA'},
    choices: [
      EventChoice(
        label: 'Принять и интегрировать',
        description: 'Демография и рабочая сила, но расходы.',
        effects: EventEffects(
          treasuryShare: -0.01,
          gdpShare: 0.004,
          stability: -2,
          socialShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Усилить границу',
        description: 'Порядок ценой репутации.',
        effects: EventEffects(
          treasuryShare: -0.006,
          stability: 2,
          relationDelta: -3,
          armyShare: 0.004,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'resource_nationalization',
    title: 'Национализация ресурсов',
    body:
        'Общество требует забрать ресурсные отрасли у иностранных '
        'компаний. Инвесторы предупреждают о последствиях.',
    type: 'economy',
    weight: 6,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Национализировать',
        description: 'Больше доходов, меньше доверия инвесторов.',
        effects: EventEffects(
          treasuryShare: 0.014,
          gdpShare: -0.003,
          relationDelta: -6,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Оставить рынку',
        description: 'Инвестиции и репутация.',
        effects: EventEffects(
          treasuryShare: 0.003,
          gdpShare: 0.003,
          relationDelta: 3,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'water_crisis',
    title: 'Водный кризис',
    body:
        'Запасы воды на критическом уровне. Сельское хозяйство и города '
        'конкурируют за один и тот же ресурс.',
    type: 'disaster',
    weight: 7,
    countryIds: {'EGY', 'LBY', 'DZA', 'TUN', 'MAR', 'MRT', 'MLI', 'NER', 'TCD', 'SDN', 'SDS', 'ETH', 'ERI', 'SOM', 'KEN', 'DJI'},
    choices: [
      EventChoice(
        label: 'Аварийные поставки',
        description: 'Дорого, но без гуманитарной катастрофы.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 3,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Ограничить потребление',
        description: 'Экономия и недовольство.',
        effects: EventEffects(stability: -4, gdpShare: -0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'port_strike_regional',
    title: 'Забастовка логистики',
    body:
        'Логистические компании остановили перевозки. Экспорт и снабжение '
        'под угрозой, бизнес требует вмешательства.',
    type: 'economy',
    weight: 6,
    countryIds: {'BRA', 'ARG', 'CHL', 'PER', 'COL', 'VEN', 'URY', 'PRY', 'ECU', 'BOL', 'GUY', 'SUR'},
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Поднять зарплаты',
        description: 'Быстрое решение, рост расходов.',
        effects: EventEffects(
          treasuryShare: -0.009,
          stability: 3,
          socialShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Заменить забастовщиков',
        description: 'Порядок, но конфликт с обществом.',
        effects: EventEffects(
          stability: -3,
          gdpShare: 0.002,
          relationDelta: -2,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'energy_import_shock',
    title: 'Импорт энергии дорожает',
    body:
        'Поставщики подняли цены на энергоносители. Промышленность '
        'предупреждает о росте издержек, а домохозяйства — о счетах.',
    type: 'economy',
    weight: 13,
    minDay: 14,
    requiresEnergyImport: true,
    choices: [
      EventChoice(
        label: 'Дотации на топливо',
        description: 'Поддержать людей и бизнес за счёт казны.',
        effects: EventEffects(
          treasuryShare: -0.014,
          stability: 4,
          socialShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Заключить новый контракт',
        description: 'Дороже сейчас, зато стабильнее поставки.',
        effects: EventEffects(
          treasuryShare: -0.006,
          relationDelta: 4,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Пережить скачок',
        description: 'Сохранить бюджет, но люди будут недовольны.',
        effects: EventEffects(stability: -4, gdpShare: -0.005),
      ),
    ],
  ),
  GameEvent(
    id: 'fuel_smuggling',
    title: 'Топливный чёрный рынок',
    body:
        'Из-за высоких цен вырос контрабандный ввоз топлива. '
        'Силовики просят расширить полномочия, бизнес — упростить правила.',
    type: 'security',
    weight: 8,
    minDay: 45,
    requiresEnergyImport: true,
    choices: [
      EventChoice(
        label: 'Ударить по контрабанде',
        description: 'Больше порядка, меньше серого рынка.',
        effects: EventEffects(
          treasuryShare: -0.005,
          stability: 2,
          corruption: -3,
        ),
      ),
      EventChoice(
        label: 'Легализовать параллельный импорт',
        description: 'Цены ниже, но контроль слабее.',
        effects: EventEffects(
          treasuryShare: 0.004,
          stability: 3,
          corruption: 3,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'resource_export_boom',
    title: 'Экспортный бум',
    body:
        'Мировые цены на энергоносители выросли. Экспортёры получают '
        'сверхдоходы, но регионы требуют своей доли.',
    type: 'economy',
    weight: 11,
    minDay: 30,
    resource: ResourceKind.energy,
    choices: [
      EventChoice(
        label: 'Инвестировать в регионы',
        description: 'Часть сверхдоходов — в инфраструктуру.',
        effects: EventEffects(
          treasuryShare: 0.012,
          infrastructure: 2,
          stability: 3,
        ),
      ),
      EventChoice(
        label: 'Пополнить резервы',
        description: 'Сберечь деньги на будущее.',
        effects: EventEffects(treasuryShare: 0.02, debtShare: -0.01),
      ),
    ],
  ),
  GameEvent(
    id: 'metal_price_slump',
    title: 'Металлы дешевеют',
    body:
        'Цены на металлы упали. Горнодобывающие регионы теряют доходы '
        'и требуют поддержки от центра.',
    type: 'economy',
    weight: 10,
    minDay: 60,
    resource: ResourceKind.metals,
    choices: [
      EventChoice(
        label: 'Поддержать регионы',
        description: 'Субсидии сохранят занятость, но ударят по казне.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 3,
          socialShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Дать рынку скорректироваться',
        description: 'Бюджет в порядке, регионы в напряжении.',
        effects: EventEffects(stability: -4, gdpShare: -0.006),
      ),
    ],
  ),
  GameEvent(
    id: 'food_export_contract',
    title: 'Крупный продовольственный контракт',
    body:
        'Иностранные покупатели предлагают долгосрочный контракт на поставку '
        'продовольствия. Условия выгодны, но связывают страну.',
    type: 'diplomacy',
    weight: 9,
    minDay: 45,
    resource: ResourceKind.food,
    choices: [
      EventChoice(
        label: 'Подписать контракт',
        description: 'Деньги и влияние, но зависимость от партнёра.',
        effects: EventEffects(
          treasuryShare: 0.012,
          relationDelta: 6,
          stability: 1,
        ),
      ),
      EventChoice(
        label: 'Оставить рынок открытым',
        description: 'Гибкость важнее гарантированного дохода.',
        effects: EventEffects(stability: 1, gdpShare: 0.003),
      ),
    ],
  ),
  GameEvent(
    id: 'water_shortage',
    title: 'Нехватка воды',
    body:
        'Засуха ударила по регионам. Фермеры теряют урожай, города '
        'вводят ограничения, а соседи спорят о водных источниках.',
    type: 'disaster',
    weight: 8,
    minDay: 30,
    countryIds: {'EGY', 'LBY', 'DZA', 'TUN', 'MAR', 'MRT', 'MLI', 'NER', 'TCD', 'SDN', 'SDS', 'ETH', 'ERI', 'SOM', 'KEN', 'DJI', 'ZAF', 'NAM', 'BWA', 'ZWE', 'MOZ', 'MWI', 'ZMB', 'AGO'},
    choices: [
      EventChoice(
        label: 'Строить водную инфраструктуру',
        description: 'Дорого, но надолго.',
        effects: EventEffects(
          treasuryShare: -0.015,
          infrastructure: 3,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Ввести жёсткие ограничения',
        description: 'Сэкономить воду, но вызвать недовольство.',
        effects: EventEffects(stability: -4, gdpShare: -0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'regional_boom',
    title: 'Регион становится локомотивом',
    body:
        'Один из регионов показывает быстрый рост. Местные элиты просят '
        'больше полномочий и инвестиций.',
    type: 'economy',
    weight: 7,
    minDay: 90,
    choices: [
      EventChoice(
        label: 'Дать региону больше свободы',
        description: 'Рост ускорится, центр потеряет часть контроля.',
        effects: EventEffects(gdpShare: 0.006, stability: 2, legitimacy: -2),
      ),
      EventChoice(
        label: 'Забрать доходы в центр',
        description: 'Больше бюджета, меньше местной поддержки.',
        effects: EventEffects(treasuryShare: 0.008, stability: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'border_incident_context',
    title: 'Пограничный инцидент',
    body:
        'На границе произошла перестрелка. Сосед обвиняет твою страну, '
        'хотя стороны расходятся в описании событий.',
    type: 'security',
    weight: 9,
    minDay: 60,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Предложить совместное расследование',
        description: 'Снизить напряжение и сохранить лицо.',
        effects: EventEffects(relationDelta: 4, stability: 1),
      ),
      EventChoice(
        label: 'Ответить жёстко',
        description: 'Показать силу, рискуя эскалацией.',
        effects: EventEffects(
          relationDelta: -8,
          stability: 2,
          militaryShare: 0.002,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'separatist_rumor',
    title: 'Слухи о сепаратизме',
    body:
        'В регионах распространяются слухи о подготовке отделения. '
        'Пока это только разговоры, но они быстро набирают силу.',
    type: 'politics',
    weight: 8,
    minDay: 50,
    maxStability: 55,
    choices: [
      EventChoice(
        label: 'Провести открытые слушания',
        description: 'Снять напряжение диалогом.',
        effects: EventEffects(
          stability: 4,
          legitimacy: 2,
          treasuryShare: -0.004,
        ),
      ),
      EventChoice(
        label: 'Усилить контроль',
        description: 'Порядок сейчас, недоверие потом.',
        effects: EventEffects(stability: 2, legitimacy: -3, corruption: 2),
      ),
    ],
  ),
  GameEvent(
    id: 'regional_development',
    title: 'Проект развития регионов',
    body:
        'Появилась возможность запустить программу развития отстающих '
        'регионов. Часть денег придётся взять из других статей.',
    type: 'economy',
    weight: 7,
    minDay: 120,
    choices: [
      EventChoice(
        label: 'Запустить программу',
        description: 'Долгий эффект для экономики и стабильности.',
        effects: EventEffects(
          treasuryShare: -0.018,
          infrastructure: 3,
          stability: 2,
          gdpShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Отложить проект',
        description: 'Сберечь бюджет и вернуться позже.',
        effects: EventEffects(treasuryShare: 0.005),
      ),
    ],
  ),
  GameEvent(
    id: 'ambition_trade_route',
    title: 'Новый торговый маршрут',
    body:
        'Партнёры предлагают открыть торговый коридор. Это шанс укрепить '
        'торговую державу, но потребует гарантий и инвестиций.',
    type: 'diplomacy',
    weight: 12,
    minDay: 60,
    ambition: NationalAmbition.tradePower,
    choices: [
      EventChoice(
        label: 'Вложиться в коридор',
        description: 'Торговля ускорится, казна понесёт расходы.',
        effects: EventEffects(
          treasuryShare: -0.01,
          gdpShare: 0.008,
          relationDelta: 5,
        ),
      ),
      EventChoice(
        label: 'Сохранить бюджет',
        description: 'Без риска, но и без нового рынка.',
        effects: EventEffects(stability: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'ambition_great_power_summit',
    title: 'Саммит великих держав',
    body:
        'Тебя приглашают на закрытый саммит. Место за столом даёт влияние, '
        'но требует твёрдой позиции по спорным вопросам.',
    type: 'diplomacy',
    weight: 12,
    minDay: 120,
    ambition: NationalAmbition.greatPower,
    choices: [
      EventChoice(
        label: 'Играть на равных',
        description: 'Влияние и репутация, но возможны конфликты.',
        effects: EventEffects(influence: 2, relationDelta: -3, legitimacy: 2),
      ),
      EventChoice(
        label: 'Остаться наблюдателем',
        description: 'Безопасно, но менее заметно.',
        effects: EventEffects(relationDelta: 2),
      ),
    ],
  ),
  GameEvent(
    id: 'ambition_regional_summit',
    title: 'Региональный саммит',
    body:
        'Соседи собираются на региональный саммит. Формат позволяет '
        'закрепить лидерство на континенте.',
    type: 'diplomacy',
    weight: 11,
    minDay: 90,
    ambition: NationalAmbition.regionalLeader,
    choices: [
      EventChoice(
        label: 'Взять инициативу',
        description: 'Больше влияния, больше обязательств.',
        effects: EventEffects(
          influence: 2,
          treasuryShare: -0.006,
          relationDelta: 4,
        ),
      ),
      EventChoice(
        label: 'Поддержать общее решение',
        description: 'Спокойные отношения без лидерства.',
        effects: EventEffects(relationDelta: 6, stability: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'ambition_survival_aid',
    title: 'Экстренная внешняя помощь',
    body:
        'Страна на грани. Партнёры готовы предоставить помощь, но '
        'на условиях, которые ограничивают свободу решений.',
    type: 'economy',
    weight: 12,
    minDay: 40,
    ambition: NationalAmbition.survival,
    maxStability: 50,
    choices: [
      EventChoice(
        label: 'Принять помощь',
        description: 'Деньги сейчас, обязательства потом.',
        effects: EventEffects(
          treasuryShare: 0.02,
          stability: 3,
          legitimacy: -3,
        ),
      ),
      EventChoice(
        label: 'Отказаться',
        description: 'Сохранить самостоятельность, но рискнуть.',
        effects: EventEffects(stability: -2, legitimacy: 3),
      ),
    ],
  ),
  GameEvent(
    id: 'war_refugees',
    title: 'Поток беженцев',
    body:
        'Военные действия выгнали людей из домов. Лагеря переполнены, '
        'а местные жители требуют ограничить приток.',
    type: 'war',
    weight: 12,
    requiresWar: true,
    choices: [
      EventChoice(
        label: 'Разместить и помочь',
        description: 'Гуманно, но дорого и социально напряжённо.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: -2,
          legitimacy: 4,
        ),
      ),
      EventChoice(
        label: 'Закрыть границы',
        description: 'Меньше расходов, больше критики.',
        effects: EventEffects(stability: 2, legitimacy: -3),
      ),
    ],
  ),
  GameEvent(
    id: 'war_bonds',
    title: 'Военные облигации',
    body:
        'Для финансирования войны можно выпустить военные облигации. '
        'Это даст деньги сейчас и нагрузку на бюджет позже.',
    type: 'economy',
    weight: 11,
    minDay: 20,
    requiresWar: true,
    choices: [
      EventChoice(
        label: 'Выпустить облигации',
        description: 'Быстрые деньги под будущие проценты.',
        effects: EventEffects(treasuryShare: 0.02, debtShare: 0.02),
      ),
      EventChoice(
        label: 'Повысить налоги',
        description: 'Без долга, но с недовольством.',
        effects: EventEffects(
          treasuryShare: 0.012,
          taxRate: 0.005,
          stability: -4,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'war_peace_protest',
    title: 'Требования мира',
    body:
        'Усталость от войны растёт. На улицах требуют переговоров, '
        'а командование настаивает на продолжении.',
    type: 'politics',
    weight: 11,
    requiresWar: true,
    maxStability: 55,
    choices: [
      EventChoice(
        label: 'Начать переговоры',
        description: 'Снизить напряжение и искать мир.',
        effects: EventEffects(stability: 5, legitimacy: 2),
      ),
      EventChoice(
        label: 'Продолжить войну',
        description: 'Сохранить курс, но подавить протест.',
        effects: EventEffects(stability: -5, legitimacy: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'post_war_reconstruction',
    title: 'Восстановление после войны',
    body:
        'Разрушенные регионы ждут восстановления. Без инвестиций '
        'недовольство вернётся быстрее, чем экономика.',
    type: 'economy',
    weight: 10,
    minDay: 180,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Большая программа восстановления',
        description: 'Дорого, но стабилизирует страну.',
        effects: EventEffects(
          treasuryShare: -0.02,
          infrastructure: 3,
          stability: 3,
          gdpShare: 0.004,
        ),
      ),
      EventChoice(
        label: 'Постепенное восстановление',
        description: 'Экономия бюджета, медленный эффект.',
        effects: EventEffects(
          treasuryShare: -0.008,
          infrastructure: 1,
          stability: 1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'veterans_pension',
    title: 'Пенсии ветеранам',
    body:
        'Ветераны требуют обещанных выплат. Отказ ударит по поддержке '
        'силовиков и патриотических групп.',
    type: 'politics',
    weight: 9,
    minDay: 240,
    requiresPeace: true,
    choices: [
      EventChoice(
        label: 'Выплатить полностью',
        description: 'Дорого, но армия и общество довольны.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 3,
          eliteSupport: 3,
        ),
      ),
      EventChoice(
        label: 'Отложить выплаты',
        description: 'Сберечь бюджет, но потерять доверие силовиков.',
        effects: EventEffects(stability: -2, eliteSupport: -4),
      ),
    ],
  ),
  GameEvent(
    id: 'election_campaign',
    title: 'Предвыборная кампания',
    body:
        'До выборов осталось немного. Штабы предлагают разные стратегии: '
        'мобилизовать сторонников или купить элиты.',
    type: 'politics',
    weight: 10,
    minDay: 120,
    requiresPeace: true,
    government: GovernmentType.democracy,
    choices: [
      EventChoice(
        label: 'Кампания для людей',
        description: 'Дорого, но легитимно.',
        effects: EventEffects(
          treasuryShare: -0.01,
          legitimacy: 4,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Договориться с элитами',
        description: 'Дешевле, но грязнее.',
        effects: EventEffects(
          treasuryShare: -0.004,
          eliteSupport: 4,
          corruption: 3,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'coalition_crisis',
    title: 'Кризис коалиции',
    body:
        'Партнёры по коалиции угрожают выйти. Компромисс возможен, '
        'но потребует уступок по бюджету.',
    type: 'politics',
    weight: 8,
    minDay: 150,
    government: GovernmentType.hybrid,
    choices: [
      EventChoice(
        label: 'Пойти на компромисс',
        description: 'Сохранить коалицию ценой расходов.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 3,
          legitimacy: 1,
        ),
      ),
      EventChoice(
        label: 'Распустить коалицию',
        description: 'Свобода решений, но политическая турбулентность.',
        effects: EventEffects(stability: -4, legitimacy: -2, eliteSupport: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'corruption_investigation',
    title: 'Антикоррупционное расследование',
    body:
        'Журналисты нашли схемы в госзакупках. Общество требует наказать '
        'виновных, элиты просят не торопиться.',
    type: 'politics',
    weight: 9,
    minDay: 60,
    minCorruption: 45,
    choices: [
      EventChoice(
        label: 'Показательное расследование',
        description: 'Удар по коррупции, напряжение с элитами.',
        effects: EventEffects(corruption: -6, legitimacy: 4, eliteSupport: -3),
      ),
      EventChoice(
        label: 'Замять дело',
        description: 'Элиты спокойны, общество возмущено.',
        effects: EventEffects(corruption: 3, legitimacy: -4, stability: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'street_protests',
    title: 'Уличные протесты',
    body:
        'Недовольство вышло на улицы. Часть общества требует отставок, '
        'другая — жёсткого порядка.',
    type: 'politics',
    weight: 10,
    minDay: 30,
    maxStability: 40,
    choices: [
      EventChoice(
        label: 'Диалог и уступки',
        description: 'Снизить напряжение, потратив бюджет.',
        effects: EventEffects(
          treasuryShare: -0.01,
          stability: 5,
          legitimacy: 2,
        ),
      ),
      EventChoice(
        label: 'Разогнать протесты',
        description: 'Порядок сейчас, недоверие потом.',
        effects: EventEffects(stability: 2, legitimacy: -4, corruption: 2),
      ),
    ],
  ),
  GameEvent(
    id: 'alliance_summit',
    title: 'Саммит союзников',
    body:
        'Союзники предлагают совместную программу. Участие укрепит блок, '
        'но потребует взносов и обязательств.',
    type: 'diplomacy',
    weight: 9,
    minDay: 100,
    requiresPeace: true,
    requiresAlliance: true,
    choices: [
      EventChoice(
        label: 'Поддержать программу',
        description: 'Крепче союз, больше расходов.',
        effects: EventEffects(
          treasuryShare: -0.008,
          relationDelta: 6,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Сохранить дистанцию',
        description: 'Меньше обязательств, прохладнее отношения.',
        effects: EventEffects(relationDelta: -3, stability: 1),
      ),
    ],
  ),
  // Региональные колоды: климат, география и хозяйственный уклад.
  GameEvent(
    id: 'monsoon_asia',
    title: 'Муссонные дожди',
    body:
        'Сезон муссонов выдался сильным. Урожай под угрозой, города и '
        'дороги подтапливает, а крестьяне ждут помощи.',
    type: 'disaster',
    weight: 9,
    minDay: 15,
    countryIds: {'IND', 'PAK', 'BGD', 'NPL', 'LKA', 'BTN', 'MMR', 'THA', 'LAO', 'KHM', 'VNM', 'MYS', 'IDN', 'PHL'},
    choices: [
      EventChoice(
        label: 'Экстренные дамбы и помощь',
        description: 'Дорого, но спасёт урожай и доверие.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 3,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Эвакуация по плану',
        description: 'Без лишних трат, но потери урожая ударят по росту.',
        effects: EventEffects(gdpShare: -0.006, stability: -1),
      ),
    ],
  ),
  GameEvent(
    id: 'sahel_drought',
    title: 'Засуха в Сахеле',
    body:
        'Дождей почти не было. Пастбища высохли, скот гибнет, а беженцы '
        'тянутся к городам.',
    type: 'disaster',
    weight: 9,
    minDay: 15,
    countryIds: {'MRT', 'MLI', 'NER', 'TCD', 'SDN', 'BFA', 'SEN', 'NGA', 'ERI', 'ETH'},
    choices: [
      EventChoice(
        label: 'Гуманитарная программа',
        description: 'Помощь спасёт людей, но обойдётся казне.',
        effects: EventEffects(
          treasuryShare: -0.015,
          stability: 3,
          legitimacy: 2,
        ),
      ),
      EventChoice(
        label: 'Ограничить расходы',
        description: 'Бюджет сохранён, недовольство растёт.',
        effects: EventEffects(stability: -5, legitimacy: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'amazon_fire',
    title: 'Пожары в Амазонии',
    body:
        'Леса горят, дым виден из космоса. Международное сообщество '
        'требует действий, а фермеры — земли.',
    type: 'economy',
    weight: 8,
    minDay: 20,
    countryIds: {'BRA', 'BOL', 'PER', 'COL', 'ECU', 'VEN', 'GUY', 'SUR'},
    choices: [
      EventChoice(
        label: 'Ввести мораторий на вырубку',
        description: 'Экология и репутация важнее быстрых денег.',
        effects: EventEffects(
          gdpShare: -0.004,
          legitimacy: 2,
          relationDelta: 4,
        ),
      ),
      EventChoice(
        label: 'Разрешить освоение земель',
        description: 'Аграрный сектор доволен, мир — нет.',
        effects: EventEffects(
          gdpShare: 0.004,
          relationDelta: -5,
          stability: -1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'european_energy',
    title: 'Европейский энергорынок',
    body:
        'Соседи обсуждают общий энергорынок. Участие даст доступ к '
        'ресурсам, но потребует уступок по тарифам.',
    type: 'diplomacy',
    weight: 8,
    minDay: 20,
    countryIds: {'AUT', 'BEL', 'BGR', 'HRV', 'CYP', 'CZE', 'DNK', 'EST', 'FIN', 'FRA', 'DEU', 'GRC', 'HUN', 'IRL', 'ITA', 'LVA', 'LTU', 'LUX', 'MLT', 'NLD', 'POL', 'PRT', 'ROU', 'SVK', 'SVN', 'ESP', 'SWE', 'GBR', 'NOR', 'CHE', 'ISL', 'UKR', 'MDA', 'SRB', 'BIH', 'MNE', 'MKD', 'ALB'},
    choices: [
      EventChoice(
        label: 'Присоединиться к рынку',
        description: 'Стабильные поставки и рост торговли.',
        effects: EventEffects(
          treasuryShare: -0.006,
          relationDelta: 5,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Сохранить национальный контроль',
        description: 'Свобода тарифов, но меньше партнёрства.',
        effects: EventEffects(stability: 1, relationDelta: -3),
      ),
    ],
  ),
  GameEvent(
    id: 'pacific_cyclone',
    title: 'Тропический циклон',
    body:
        'Циклон прошёл по островам и побережью. Порты повреждены, '
        'связь нарушена, люди ждут восстановления.',
    type: 'disaster',
    weight: 9,
    minDay: 15,
    countryIds: {'PHL', 'VNM', 'THA', 'MYS', 'IDN', 'JPN', 'TWN', 'PNG', 'SLB', 'VUT', 'FJI', 'WSM', 'TON', 'TUV', 'KIR', 'MHL', 'FSM', 'PLW', 'NRU', 'AUS', 'NZL'},
    choices: [
      EventChoice(
        label: 'Восстановить порты',
        description: 'Дорого, но торговля и флот вернутся быстро.',
        effects: EventEffects(
          treasuryShare: -0.012,
          infrastructure: 2,
          stability: 2,
        ),
      ),
      EventChoice(
        label: 'Латать самое необходимое',
        description: 'Экономия ценой недовольства и разрухи.',
        effects: EventEffects(stability: -3, infrastructure: -1),
      ),
    ],
  ),
  GameEvent(
    id: 'north_american_storm',
    title: 'Снежный шторм',
    body:
        'Мощный шторм обрушился на восточное побережье. Энергосети '
        'перегружены, транспорт встал.',
    type: 'disaster',
    weight: 8,
    minDay: 15,
    countryIds: {'USA', 'CAN'},
    choices: [
      EventChoice(
        label: 'Модернизировать сети',
        description: 'Инвестиции в устойчивость инфраструктуры.',
        effects: EventEffects(
          treasuryShare: -0.01,
          infrastructure: 2,
          stability: 1,
        ),
      ),
      EventChoice(
        label: 'Переждать шторм',
        description: 'Без трат, но потери бизнеса и доверия.',
        effects: EventEffects(gdpShare: -0.004, stability: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'arctic_shipping',
    title: 'Арктический маршрут',
    body:
        'Лёд отступил, и северный морской путь открылся раньше обычного. '
        'Порты и флот претендуют на новые маршруты.',
    type: 'economy',
    weight: 7,
    minDay: 30,
    countryIds: {'RUS', 'NOR', 'ISL', 'GRL', 'DNK', 'CAN', 'USA', 'FIN', 'SWE'},
    choices: [
      EventChoice(
        label: 'Развивать северные порты',
        description: 'Долгая ставка на торговлю и логистику.',
        effects: EventEffects(
          treasuryShare: -0.01,
          gdpShare: 0.004,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Ограничить маршрут',
        description: 'Экология и контроль важнее выгоды.',
        effects: EventEffects(stability: 2, relationDelta: -2),
      ),
    ],
  ),
  GameEvent(
    id: 'andes_earthquake',
    title: 'Землетрясение в Андах',
    body:
        'Подземные толчки разрушили города и шахты. Спасатели просят '
        'военных и технику.',
    type: 'disaster',
    weight: 8,
    minDay: 20,
    countryIds: {'PER', 'CHL', 'BOL', 'COL', 'ECU', 'ARG', 'VEN'},
    choices: [
      EventChoice(
        label: 'Крупная спасательная операция',
        description: 'Спасённые жизни и восстановление ценой бюджета.',
        effects: EventEffects(
          treasuryShare: -0.014,
          stability: 3,
          infrastructure: -1,
        ),
      ),
      EventChoice(
        label: 'Локальные меры',
        description: 'Экономия, но пострадавшие регионы в горечи.',
        effects: EventEffects(stability: -3, gdpShare: -0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'siberian_wildfire',
    title: 'Лесные пожары в Сибири',
    body:
        'Тайга горит на огромной площади. Дым доходит до городов, '
        'а экологи требуют решительных мер.',
    type: 'disaster',
    weight: 8,
    minDay: 25,
    countryIds: {'RUS'},
    choices: [
      EventChoice(
        label: 'Бросить армию и авиацию на тушение',
        description: 'Дорого, но остановит огонь.',
        effects: EventEffects(
          treasuryShare: -0.012,
          stability: 2,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Позволить гореть естественно',
        description: 'Экономия, но удар по здоровью и репутации.',
        effects: EventEffects(stability: -3, relationDelta: -3),
      ),
    ],
  ),
  GameEvent(
    id: 'gulf_investment',
    title: 'Инвестиционный фонд Залива',
    body:
        'Фонды региона ищут проекты. Их деньги помогут бюджету, но '
        'придут с условиями и влиянием.',
    type: 'economy',
    weight: 7,
    minDay: 30,
    continent: 'Asia',
    choices: [
      EventChoice(
        label: 'Принять инвестиции',
        description: 'Деньги в казну и экономику, но меньше свободы.',
        effects: EventEffects(
          treasuryShare: 0.012,
          gdpShare: 0.004,
          influence: -1,
        ),
      ),
      EventChoice(
        label: 'Отказаться от условий',
        description: 'Суверенитет важнее быстрых денег.',
        effects: EventEffects(stability: 1, legitimacy: 1),
      ),
    ],
  ),
  // Страновые события: узнаваемые развилки конкретных государств.
  GameEvent(
    id: 'japan_aging',
    title: 'Старение населения Японии',
    body:
        'Рабочая сила сокращается, а пенсионная нагрузка растёт. '
        'Правительство выбирает между роботами и миграцией.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'JPN'},
    choices: [
      EventChoice(
        label: 'Роботизация и технологии',
        description: 'Долгая ставка на науку и автоматизацию.',
        effects: EventEffects(
          treasuryShare: -0.008,
          gdpShare: 0.004,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Открыть рынок труда',
        description: 'Мигранты поддержат экономику, но общество спорит.',
        effects: EventEffects(gdpShare: 0.006, stability: -3),
      ),
    ],
  ),
  GameEvent(
    id: 'german_industry',
    title: 'Энергоёмкость немецкой промышленности',
    body:
        'Заводы жалуются на дорогую энергию. Профсоюзы требуют '
        'поддержки, экологи — ускоренного перехода.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'DEU'},
    choices: [
      EventChoice(
        label: 'Субсидии заводам',
        description: 'Сохранить рабочие места ценой бюджета.',
        effects: EventEffects(
          treasuryShare: -0.01,
          stability: 3,
          gdpShare: 0.002,
        ),
      ),
      EventChoice(
        label: 'Ускорить зелёный переход',
        description: 'Болезненно сейчас, выгодно потом.',
        effects: EventEffects(stability: -2, infrastructure: 2),
      ),
    ],
  ),
  GameEvent(
    id: 'us_infrastructure',
    title: 'Инфраструктурный пакет США',
    body:
        'Конгресс спорит о масштабной программе мостов, дорог и сетей. '
        'Цена вопроса — триллионы и репутация власти.',
    type: 'economy',
    weight: 10,
    minDay: 25,
    countryIds: {'USA'},
    choices: [
      EventChoice(
        label: 'Принять пакет',
        description: 'Рост и рабочие места, но глубже долг.',
        effects: EventEffects(
          gdpShare: 0.006,
          infrastructure: 3,
          debtShare: 0.02,
        ),
      ),
      EventChoice(
        label: 'Сократить программу',
        description: 'Меньше долга, но старые мосты и пробки.',
        effects: EventEffects(stability: -2, infrastructure: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'india_reform',
    title: 'Реформа рынка труда Индии',
    body:
        'Молодая рабочая сила ищет формальные рабочие места. '
        'Бизнес и профсоюзы спорят о новом законе.',
    type: 'politics',
    weight: 10,
    minDay: 20,
    countryIds: {'IND'},
    choices: [
      EventChoice(
        label: 'Гибкий рынок труда',
        description: 'Инвестиции и рост, но недовольство работников.',
        effects: EventEffects(
          gdpShare: 0.005,
          stability: -2,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Защитить работников',
        description: 'Стабильность сейчас, меньше инвестиций.',
        effects: EventEffects(stability: 3, gdpShare: -0.002),
      ),
    ],
  ),
  GameEvent(
    id: 'brazil_agriculture',
    title: 'Урожай Бразилии',
    body:
        'Мировые цены на продовольствие высоки. Экспортёры хотят '
        'расширять поля, но леса и климат против.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'BRA'},
    choices: [
      EventChoice(
        label: 'Расширить экспорт',
        description: 'Деньги в казну ценой экологии.',
        effects: EventEffects(
          treasuryShare: 0.01,
          relationDelta: -3,
          gdpShare: 0.003,
        ),
      ),
      EventChoice(
        label: 'Устойчивое земледелие',
        description: 'Дороже, но надёжнее в долгую.',
        effects: EventEffects(
          treasuryShare: -0.004,
          legitimacy: 2,
          relationDelta: 3,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'south_africa_power',
    title: 'Энергосети ЮАР',
    body:
        'Отключения света бьют по заводам и шахтам. Компании требуют '
        'разрешить частную генерацию.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'ZAF'},
    choices: [
      EventChoice(
        label: 'Разрешить частных производителей',
        description: 'Свет и инвестиции, но государственная монополия слабеет.',
        effects: EventEffects(
          gdpShare: 0.005,
          infrastructure: 2,
          eliteSupport: -3,
        ),
      ),
      EventChoice(
        label: 'Ремонтировать госкомпанию',
        description: 'Дорого и медленно, зато без потери контроля.',
        effects: EventEffects(
          treasuryShare: -0.012,
          infrastructure: 1,
          stability: 1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'turkey_straits',
    title: 'Проливы Турции',
    body:
        'Торговые суда стоят у Босфора из-за споров о проходе. '
        'Анкара взвешивает доходы от транзита и безопасность.',
    type: 'diplomacy',
    weight: 10,
    minDay: 20,
    countryIds: {'TUR'},
    choices: [
      EventChoice(
        label: 'Открыть проливы для торговли',
        description: 'Доходы и партнёры, но меньше контроля.',
        effects: EventEffects(
          treasuryShare: 0.008,
          relationDelta: 4,
          influence: 1,
        ),
      ),
      EventChoice(
        label: 'Усилить контроль',
        description: 'Безопасность важнее транзитных сборов.',
        effects: EventEffects(stability: 2, relationDelta: -4),
      ),
    ],
  ),
  GameEvent(
    id: 'saudi_oil_supply',
    title: 'Политика добычи Саудовской Аравии',
    body:
        'Эр-Рияд выбирает: удерживать цены сокращением добычи или '
        'занять долю рынка объёмами.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'SAU'},
    choices: [
      EventChoice(
        label: 'Сократить добычу',
        description: 'Выше цены и доходы, но меньше объёма.',
        effects: EventEffects(treasuryShare: 0.01, gdpShare: 0.002),
      ),
      EventChoice(
        label: 'Увеличить добычу',
        description: 'Больше продаж, ниже цены и влияние на рынок.',
        effects: EventEffects(treasuryShare: 0.006, influence: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'ukraine_grain',
    title: 'Зерновой коридор Украины',
    body:
        'Урожай собран, но вывоз зависит от безопасности портов и '
        'договорённостей с партнёрами.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'UKR'},
    choices: [
      EventChoice(
        label: 'Гарантировать морской коридор',
        description: 'Экспорт и деньги, но нужна внешняя поддержка.',
        effects: EventEffects(
          treasuryShare: 0.01,
          relationDelta: 5,
          influence: -1,
        ),
      ),
      EventChoice(
        label: 'Вывозить по суше',
        description: 'Дороже и медленнее, зато надёжнее под огнём.',
        effects: EventEffects(
          treasuryShare: 0.004,
          infrastructure: 1,
          stability: 1,
        ),
      ),
    ],
  ),
  GameEvent(
    id: 'nigeria_oil',
    title: 'Нефть и регионы Нигерии',
    body:
        'Доходы от нефти делятся неравномерно. Южные штаты требуют '
        'больше, а повстанцы угрожают терминалам.',
    type: 'politics',
    weight: 10,
    minDay: 20,
    countryIds: {'NGA'},
    choices: [
      EventChoice(
        label: 'Увеличить долю регионов',
        description: 'Мир на юге ценой меньшего федерального бюджета.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 4,
          legitimacy: 2,
        ),
      ),
      EventChoice(
        label: 'Сохранить централизацию',
        description: 'Деньги в центре, напряжение на местах.',
        effects: EventEffects(stability: -3, treasuryShare: 0.004),
      ),
    ],
  ),
  GameEvent(
    id: 'australia_mining',
    title: 'Горнодобывающий бум Австралии',
    body:
        'Спрос на металлы высок. Шахты расширяются, но регионы '
        'жалуются на воду и инфраструктуру.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'AUS'},
    choices: [
      EventChoice(
        label: 'Ускорить разработку',
        description: 'Экспорт и доходы ценой экологии.',
        effects: EventEffects(
          treasuryShare: 0.01,
          gdpShare: 0.004,
          relationDelta: -2,
        ),
      ),
      EventChoice(
        label: 'Обязательные экологические стандарты',
        description: 'Дороже для компаний, но спокойнее для регионов.',
        effects: EventEffects(stability: 2, treasuryShare: -0.003),
      ),
    ],
  ),
  GameEvent(
    id: 'korea_semiconductors',
    title: 'Полупроводники Кореи',
    body:
        'Мировой спрос на чипы растёт. Крупнейшие концерны просят '
        'льготы и защиту от конкуренции.',
    type: 'economy',
    weight: 10,
    minDay: 20,
    countryIds: {'KOR'},
    choices: [
      EventChoice(
        label: 'Поддержать экспорт чипов',
        description: 'Новые заводы и рост, но расходы бюджета.',
        effects: EventEffects(
          treasuryShare: -0.006,
          gdpShare: 0.005,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Сосредоточиться на фундаментальной науке',
        description: 'Долгосрочно сильнее, быстрой прибыли нет.',
        effects: EventEffects(gdpShare: 0.002, infrastructure: 1),
      ),
    ],
  ),
  GameEvent(
    id: 'indonesia_capital',
    title: 'Перенос столицы Индонезии',
    body:
        'Джакарта уходит под воду. Проект новой столицы требует '
        'огромных денег и переселения чиновников.',
    type: 'politics',
    weight: 10,
    minDay: 25,
    countryIds: {'IDN'},
    choices: [
      EventChoice(
        label: 'Продолжить строительство',
        description: 'Долгий проект, но шанс разгрузить Джакарту.',
        effects: EventEffects(
          treasuryShare: -0.01,
          infrastructure: 3,
          debtShare: 0.01,
        ),
      ),
      EventChoice(
        label: 'Заморозить проект',
        description: 'Деньги остаются в бюджете, проблема — нет.',
        effects: EventEffects(stability: -2, gdpShare: 0.002),
      ),
    ],
  ),
  GameEvent(
    id: 'canada_housing',
    title: 'Жилищный кризис Канады',
    body:
        'Цены на жильё растут быстрее доходов. Молодёжь требует '
        'строить больше, а муниципалитеты — денег.',
    type: 'politics',
    weight: 10,
    minDay: 20,
    countryIds: {'CAN'},
    choices: [
      EventChoice(
        label: 'Массовое строительство',
        description: 'Дорого, но решает жилищный кризис.',
        effects: EventEffects(
          treasuryShare: -0.008,
          stability: 3,
          infrastructure: 1,
        ),
      ),
      EventChoice(
        label: 'Ограничить спекуляции',
        description: 'Рынок охладеет, но инвесторы недовольны.',
        effects: EventEffects(stability: 1, gdpShare: -0.003),
      ),
    ],
  ),
];

class ChainStage {
  const ChainStage({
    required this.event,
    required this.nextByChoice,
    this.delayDays = 0,
    this.importance = NewsImportance.normal,
  });

  final GameEvent event;

  /// Индекс следующего этапа для каждого выбора; null — завершить цепочку.
  final List<int?> nextByChoice;
  final int delayDays;
  final NewsImportance importance;
}

class EventChain {
  const EventChain({
    required this.id,
    required this.title,
    required this.description,
    required this.stages,
    this.weight = 10,
    this.minDay = 0,
    this.minCorruption,
    this.maxStability,
    this.requiresPeace = false,
    this.requiresWar = false,
    this.targetNeighbor = false,
    this.requiresEnergyImport = false,
  });

  final String id;
  final String title;
  final String description;
  final List<ChainStage> stages;
  final int weight;
  final int minDay;
  final double? minCorruption;
  final double? maxStability;
  final bool requiresPeace;
  final bool requiresWar;
  final bool targetNeighbor;
  final bool requiresEnergyImport;
}

const List<EventChain> eventChains = [
  EventChain(
    id: 'energy_crisis',
    title: 'Энергетический кризис',
    description:
        'Цены на энергоносители растут, и стране предстоит выбрать, '
        'кто заплатит за этот кризис.',
    weight: 10,
    minDay: 25,
    requiresPeace: true,
    requiresEnergyImport: true,
    stages: [
      ChainStage(
        event: GameEvent(
          id: 'chain_energy_1',
          title: 'Цены на энергоносители растут',
          body:
              'Мировой рынок энергии лихорадит. Домохозяйства и заводы '
              'требуют от власти немедленных решений.',
          type: 'economy',
          choices: [
            EventChoice(
              label: 'Субсидировать тарифы',
              description: 'Казна заплатит за спокойствие в обществе.',
              effects: EventEffects(
                treasuryShare: -0.012,
                stability: 3,
                socialShare: 0.005,
              ),
              flag: 'subsidies',
            ),
            EventChoice(
              label: 'Отпустить цены',
              description: 'Рынок сам найдёт равновесие, но люди будут злы.',
              effects: EventEffects(
                gdpShare: 0.004,
                stability: -4,
                socialShare: -0.005,
              ),
              flag: 'market_prices',
            ),
          ],
        ),
        nextByChoice: [1, 1],
        delayDays: 10,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_energy_2',
          title: 'Энергетический дефицит',
          body:
              'Кризис перешёл в дефицит. Запасы топлива тают, а соседи '
              'уже предлагают помощь на своих условиях.',
          type: 'economy',
          choices: [
            EventChoice(
              label: 'Закупить энергию за границей',
              description: 'Дорого, зато без веерных отключений.',
              effects: EventEffects(
                treasuryShare: -0.015,
                stability: 2,
                relationDelta: 4,
              ),
              flag: 'energy_import',
            ),
            EventChoice(
              label: 'Ввести ограничения потребления',
              description: 'Экономия ударит по производству и настроениям.',
              effects: EventEffects(gdpShare: -0.005, stability: -3),
              flag: 'energy_rationing',
            ),
          ],
        ),
        nextByChoice: [2, 2],
        delayDays: 12,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_energy_3',
          title: 'Развязка энергокризиса',
          body:
              'Кризис подходит к концу. Общество ждёт, кто будет назначен '
              'виновным и что изменится в энергетике.',
          type: 'economy',
          choices: [
            EventChoice(
              label: 'Инвестировать в инфраструктуру',
              description: 'Дорогая, но долгая ставка на независимость.',
              effects: EventEffects(
                treasuryShare: -0.02,
                infrastructure: 3,
                stability: 2,
              ),
              flag: 'energy_investment',
            ),
            EventChoice(
              label: 'Назначить внешнего виновника',
              description: 'Общество сплотится, но отношения испортятся.',
              effects: EventEffects(
                stability: 2,
                influence: 1,
                relationDelta: -8,
              ),
              flag: 'energy_blame',
            ),
          ],
        ),
        nextByChoice: [null, null],
      ),
    ],
  ),
  EventChain(
    id: 'border_incident',
    title: 'Пограничный инцидент',
    description:
        'На границе произошла перестрелка. Сосед требует объяснений, '
        'а армия ждёт приказа.',
    weight: 9,
    minDay: 20,
    requiresPeace: true,
    targetNeighbor: true,
    stages: [
      ChainStage(
        event: GameEvent(
          id: 'chain_border_1',
          title: 'Пограничный инцидент',
          body:
              'Патрули двух стран открыли огонь у спорного участка границы. '
              'Есть раненые, и обе стороны заявляют о провокации.',
          type: 'war',
          choices: [
            EventChoice(
              label: 'Потребовать официальных извинений',
              description:
                  'Жёсткая позиция укрепит власть, но испортит отношения.',
              effects: EventEffects(stability: 1, relationDelta: -8),
              flag: 'demand_apology',
            ),
            EventChoice(
              label: 'Скрыть инцидент от общества',
              description: 'Тишина сохранит лица, но подорвёт доверие.',
              effects: EventEffects(stability: -2, influence: -1),
              flag: 'cover_incident',
            ),
          ],
        ),
        nextByChoice: [1, 1],
        delayDays: 10,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_border_2',
          title: 'Военная тревога',
          body:
              'Сосед перебрасывает войска к границе. В столице спорят: '
              'мобилизация или переговоры?',
          type: 'war',
          choices: [
            EventChoice(
              label: 'Мобилизовать армию',
              description: 'Сила должна говорить первой.',
              effects: EventEffects(
                treasuryShare: -0.01,
                armyShare: 0.01,
                stability: -2,
              ),
              flag: 'mobilized',
            ),
            EventChoice(
              label: 'Начать переговоры',
              description: 'Уступки сейчас дешевле войны потом.',
              effects: EventEffects(
                relationDelta: 10,
                stability: 2,
                influence: 1,
              ),
              flag: 'negotiated',
            ),
          ],
        ),
        nextByChoice: [2, 2],
        delayDays: 14,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_border_3',
          title: 'Итог пограничного кризиса',
          body:
              'Кризис подошёл к финалу. Пора закрепить результат — '
              'соглашением или войсками на границе.',
          type: 'diplomacy',
          choices: [
            EventChoice(
              label: 'Подписать соглашение',
              description: 'Граница станет спокойнее, элиты будут недовольны.',
              effects: EventEffects(
                relationDelta: 15,
                stability: 3,
                influence: 1,
              ),
              flag: 'border_deal',
            ),
            EventChoice(
              label: 'Оставить войска на границе',
              description: 'Демонстрация силы, которая дорого обходится.',
              effects: EventEffects(
                armyShare: 0.005,
                stability: -3,
                relationDelta: -10,
              ),
              flag: 'border_standoff',
            ),
          ],
        ),
        nextByChoice: [null, null],
      ),
    ],
  ),
  EventChain(
    id: 'corruption_scandal',
    title: 'Коррупционный скандал',
    description:
        'В прессу попали документы о коррупции в окружении власти. '
        'Общество требует ответа.',
    weight: 9,
    minDay: 15,
    minCorruption: 35,
    stages: [
      ChainStage(
        event: GameEvent(
          id: 'chain_corruption_1',
          title: 'Коррупционный скандал',
          body:
              'Журналисты опубликовали документы о закупках по завышенным '
              'ценам. Фигуранты близки к руководству страны.',
          type: 'politics',
          choices: [
            EventChoice(
              label: 'Начать расследование',
              description: 'Прозрачность ударит по элитам, но укрепит доверие.',
              effects: EventEffects(
                corruption: -5,
                eliteSupport: -3,
                legitimacy: 2,
              ),
              flag: 'investigation',
            ),
            EventChoice(
              label: 'Замять дело',
              description: 'Элиты будут благодарны, общество — нет.',
              effects: EventEffects(
                corruption: 4,
                legitimacy: -3,
                eliteSupport: 3,
              ),
              flag: 'cover_up',
            ),
          ],
        ),
        nextByChoice: [1, 1],
        delayDays: 9,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_corruption_2',
          title: 'Давление элит',
          body:
              'Скандал не утихает. Элиты требуют остановить расследование, '
              'а улица — довести дело до конца.',
          type: 'politics',
          choices: [
            EventChoice(
              label: 'Уволить министров',
              description: 'Показательная чистка успокоит общество.',
              effects: EventEffects(
                eliteSupport: -4,
                legitimacy: 4,
                corruption: -3,
              ),
              flag: 'ministerial_purge',
            ),
            EventChoice(
              label: 'Оставить всё как есть',
              description: 'Стабильность элит важнее уличного шума.',
              effects: EventEffects(
                eliteSupport: 4,
                legitimacy: -4,
                corruption: 3,
              ),
              flag: 'status_quo',
            ),
          ],
        ),
        nextByChoice: [2, 2],
        delayDays: 12,
      ),
      ChainStage(
        event: GameEvent(
          id: 'chain_corruption_3',
          title: 'Суд над системой',
          body:
              'Дело дошло до финала. Общество ждёт реформы или показательного '
              'процесса, элиты — гарантий неприкосновенности.',
          type: 'politics',
          choices: [
            EventChoice(
              label: 'Провести реформу',
              description:
                  'Долгая работа над институтами вместо быстрой расправы.',
              effects: EventEffects(
                corruption: -8,
                legitimacy: 5,
                eliteSupport: -3,
              ),
              flag: 'institutional_reform',
            ),
            EventChoice(
              label: 'Устроить показательный процесс',
              description: 'Быстрый эффект, но элиты запомнят.',
              effects: EventEffects(
                stability: -3,
                legitimacy: 2,
                eliteSupport: -5,
                corruption: -4,
              ),
              flag: 'show_trial',
            ),
          ],
        ),
        nextByChoice: [null, null],
      ),
    ],
  ),
];

EventChain? chainById(String id) {
  for (final chain in eventChains) {
    if (chain.id == id) return chain;
  }
  return null;
}

EventChainState? activeChainFor(WorldState state, String countryId) {
  for (final chain in state.eventChains) {
    if (chain.countryId == countryId) return chain;
  }
  return null;
}

GameEvent? eventById(String id) {
  for (final event in gameEvents) {
    if (event.id == id) return event;
  }
  for (final chain in eventChains) {
    for (final stage in chain.stages) {
      if (stage.event.id == id) return stage.event;
    }
  }
  return null;
}

bool _atWar(WorldState state, String countryId) {
  return state.wars.any((war) => war.involves(countryId));
}

List<GameEvent> eligibleEvents(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return const [];
  final atWar = _atWar(state, countryId);
  return gameEvents
      .where((event) {
        if (state.day < event.minDay) return false;
        if (event.countryIds.isNotEmpty &&
            !event.countryIds.contains(countryId)) {
          return false;
        }
        if (event.requiresWar && !atWar) return false;
        if (event.requiresPeace && atWar) return false;
        // Событие про соседа не должно выпадать стране без соседей:
        // иначе эффект уходит в пустоту.
        if (event.targetNeighbor &&
            _randomNeighbor(state, countryId).isEmpty) {
          return false;
        }
        if (event.continent.isNotEmpty &&
            country.continent != event.continent) {
          return false;
        }
        if (event.resource != null &&
            !resourceExports(
              countryId,
              state: state,
            ).contains(event.resource)) {
          return false;
        }
        if (event.minTech != null && country.tech < event.minTech!) {
          return false;
        }
        if (event.minStability != null &&
            country.stability < event.minStability!) {
          return false;
        }
        if (event.maxStability != null &&
            country.stability > event.maxStability!) {
          return false;
        }
        if (event.minDebtRatio != null &&
            country.debtRatio < event.minDebtRatio!) {
          return false;
        }
        if (event.requiresEnergyImport &&
            !resourceImports(
              countryId,
              state: state,
            ).contains(ResourceKind.energy)) {
          return false;
        }
        if (event.requiresAlliance &&
            !state.alliances.any(
              (alliance) =>
                  alliance.type == AllianceType.military &&
                  alliance.involves(countryId),
            )) {
          return false;
        }
        if (event.ambition != null && state.ambition != event.ambition) {
          return false;
        }
        if (event.government != null &&
            country.government != event.government) {
          return false;
        }
        if (event.minCorruption != null &&
            country.corruption < event.minCorruption!) {
          return false;
        }
        if (event.minInflation != null &&
            country.inflation < event.minInflation!) {
          return false;
        }
        if (event.maxInflation != null &&
            country.inflation > event.maxInflation!) {
          return false;
        }
        return true;
      })
      .toList(growable: false);
}

bool _chainEligible(WorldState state, EventChain chain, String countryId) {
  final country = state.countries[countryId];
  if (country == null ||
      country.collapsed ||
      !country.sovereign ||
      !isCountryActive(state, countryId)) {
    return false;
  }
  if (state.day < chain.minDay) return false;
  if (activeChainFor(state, countryId) != null) return false;
  final atWar = _atWar(state, countryId);
  if (chain.requiresWar && !atWar) return false;
  if (chain.requiresPeace && atWar) return false;
  if (chain.minCorruption != null &&
      country.corruption < chain.minCorruption!) {
    return false;
  }
  if (chain.maxStability != null && country.stability > chain.maxStability!) {
    return false;
  }
  if (chain.requiresEnergyImport &&
      !resourceImports(countryId, state: state).contains(ResourceKind.energy)) {
    return false;
  }
  if (chain.targetNeighbor && _randomNeighbor(state, countryId).isEmpty) {
    return false;
  }
  return true;
}

List<EventChain> eligibleChains(WorldState state, String countryId) {
  return eventChains
      .where((chain) => _chainEligible(state, chain, countryId))
      .toList(growable: false);
}

EventChain? pickChainFor(WorldState state, String countryId) {
  final pool = eligibleChains(state, countryId);
  if (pool.isEmpty) return null;
  final totalWeight = pool.fold<int>(0, (sum, chain) => sum + chain.weight);
  if (totalWeight <= 0) return pool.first;
  var roll = randomInt(
    state.seed,
    state.day,
    'chain-pick|$countryId',
    1,
    totalWeight,
  );
  for (final chain in pool) {
    roll -= chain.weight;
    if (roll <= 0) return chain;
  }
  return pool.last;
}

WorldState _replaceChain(WorldState state, EventChainState chain) {
  return state.copyWith(
    eventChains: [
      for (final existing in state.eventChains)
        if (existing.chainId == chain.chainId &&
            existing.countryId == chain.countryId)
          chain
        else
          existing,
    ],
  );
}

WorldState _removeChain(WorldState state, EventChainState chain) {
  return state.copyWith(
    eventChains: state.eventChains
        .where(
          (existing) =>
              !(existing.chainId == chain.chainId &&
                  existing.countryId == chain.countryId),
        )
        .toList(growable: false),
  );
}

WorldState startEventChain(
  WorldState state,
  EventChain chain,
  String countryId, {
  String targetCountryId = '',
}) {
  final first = chain.stages.first;
  final chainState = EventChainState(
    chainId: chain.id,
    countryId: countryId,
    stageIndex: 0,
    startedDay: state.day,
    nextDay: state.day,
    targetCountryId: targetCountryId,
  );
  var next = state.copyWith(eventChains: [...state.eventChains, chainState]);
  if (countryId == state.playerCountryId) {
    next = next.copyWith(
      pendingEvent: PendingEvent(
        eventId: first.event.id,
        day: state.day,
        targetCountryId: targetCountryId,
        chainId: chain.id,
        stageIndex: 0,
      ),
    );
  }
  return _withNews(
    next,
    title: 'Цепочка: ${chain.title}',
    body: chain.description,
    type: 'event',
    importance: NewsImportance.major,
  );
}

WorldState maybeStartEventChain(WorldState state) {
  if (state.gameEnd != null ||
      state.pendingEvent != null ||
      state.eventChains.length >= 8) {
    return state;
  }

  final playerId = state.playerCountryId;
  if (activeChainFor(state, playerId) == null &&
      random01(state.seed, state.day, 'chain-player-start') < 0.02) {
    final chain = pickChainFor(state, playerId);
    if (chain != null) {
      final target = chain.targetNeighbor
          ? _randomNeighbor(state, playerId)
          : '';
      return startEventChain(state, chain, playerId, targetCountryId: target);
    }
  }

  if (random01(state.seed, state.day, 'chain-ai-start') >= 0.03) {
    return state;
  }
  final candidates = state.countries.values
      .where(
        (country) =>
            country.id != playerId &&
            country.sovereign &&
            !country.collapsed &&
            isCountryActive(state, country.id) &&
            activeChainFor(state, country.id) == null,
      )
      .toList(growable: false);
  if (candidates.isEmpty) return state;
  final country =
      candidates[randomInt(
        state.seed,
        state.day,
        'chain-ai-country',
        0,
        candidates.length - 1,
      )];
  final chain = pickChainFor(state, country.id);
  if (chain == null) return state;
  final target = chain.targetNeighbor ? _randomNeighbor(state, country.id) : '';
  return startEventChain(state, chain, country.id, targetCountryId: target);
}

WorldState advanceEventChains(WorldState state) {
  var next = state;
  final snapshot = [...state.eventChains];
  for (final chainState in snapshot) {
    if (chainState.nextDay > state.day) continue;
    final chain = chainById(chainState.chainId);
    if (chain == null || chainState.stageIndex >= chain.stages.length) {
      next = _removeChain(next, chainState);
      continue;
    }
    final stage = chain.stages[chainState.stageIndex];

    if (chainState.countryId == state.playerCountryId) {
      if (next.pendingEvent != null) continue;
      next = next.copyWith(
        pendingEvent: PendingEvent(
          eventId: stage.event.id,
          day: state.day,
          targetCountryId: chainState.targetCountryId,
          chainId: chain.id,
          stageIndex: chainState.stageIndex,
        ),
      );
      next = _replaceChain(next, chainState.copyWith(nextDay: state.day + 1));
      continue;
    }

    final country = next.countries[chainState.countryId];
    if (country == null || country.collapsed) {
      next = _removeChain(next, chainState);
      continue;
    }
    final choiceIndex = _chooseAiChainChoice(stage, country);
    final choice = stage.event.choices[choiceIndex];
    next = applyEventChoice(
      next,
      chainState.countryId,
      choice,
      chainState.targetCountryId,
    );
    final flags = [...chainState.flags, if (choice.flag != null) choice.flag!];
    final nextStage = stage.nextByChoice[choiceIndex];
    if (nextStage == null || nextStage >= chain.stages.length) {
      next = _removeChain(next, chainState);
    } else {
      next = _replaceChain(
        next,
        chainState.copyWith(
          stageIndex: nextStage,
          nextDay: state.day + chain.stages[nextStage].delayDays,
          flags: flags,
        ),
      );
    }
    next = _withNews(
      next,
      title: 'Цепочка: ${chain.title}',
      body: '${country.name}: ${stage.event.title}. ${choice.label}.',
      type: 'event',
      importance: stage.importance,
    );
  }
  return next;
}

int _chooseAiChainChoice(ChainStage stage, CountryState country) {
  var bestIndex = 0;
  var bestScore = -1e9;
  for (var index = 0; index < stage.event.choices.length; index += 1) {
    final effects = stage.event.choices[index].effects;
    var score =
        effects.stability * 2 +
        effects.gdpShare * 100 +
        effects.treasuryShare * 80 +
        effects.socialShare * 60 +
        effects.armyShare * 40 +
        effects.influence * 3 +
        effects.relationDelta;
    switch (country.aiProfile) {
      case AiProfile.aggressor:
        score += effects.armyShare * 300 - effects.relationDelta * 2;
      case AiProfile.defender:
        score += effects.stability * 3 + effects.socialShare * 80;
      case AiProfile.trader:
        score += effects.gdpShare * 250 + effects.treasuryShare * 120;
      case AiProfile.isolationist:
        score -= effects.influence * 5;
      case AiProfile.opportunist:
        break;
    }
    if (score > bestScore) {
      bestScore = score;
      bestIndex = index;
    }
  }
  return bestIndex;
}

WorldState _advanceChainAfterPlayerChoice(
  WorldState state,
  String chainId,
  int stageIndex,
  int choiceIndex,
) {
  final chain = chainById(chainId);
  EventChainState? chainState;
  for (final item in state.eventChains) {
    if (item.chainId == chainId && item.countryId == state.playerCountryId) {
      chainState = item;
      break;
    }
  }
  if (chain == null ||
      chainState == null ||
      stageIndex >= chain.stages.length) {
    return state;
  }
  final stage = chain.stages[stageIndex];
  final index = choiceIndex.clamp(0, stage.event.choices.length - 1);
  final choice = stage.event.choices[index];
  final flags = [...chainState.flags, if (choice.flag != null) choice.flag!];
  final nextStage = stage.nextByChoice[index];
  if (nextStage == null || nextStage >= chain.stages.length) {
    return _removeChain(state, chainState);
  }
  return _replaceChain(
    state,
    chainState.copyWith(
      stageIndex: nextStage,
      nextDay: state.day + chain.stages[nextStage].delayDays,
      flags: flags,
    ),
  );
}

String _randomNeighbor(WorldState state, String countryId) {
  final neighbors = state.countries.keys
      .where(
        (other) => other != countryId && sharesBorder(state, countryId, other),
      )
      .toList(growable: false);
  if (neighbors.isEmpty) return '';
  return neighbors[randomInt(
    state.seed,
    state.day,
    'event-neighbor|$countryId',
    0,
    neighbors.length - 1,
  )];
}

EventTrigger? pickEventFor(WorldState state, String countryId) {
  final eligible = eligibleEvents(state, countryId);
  if (eligible.isEmpty) return null;
  final recent = state.recentEvents.toSet();
  // Память о событиях постраничная: ключ «страна|событие», поэтому событие
  // у другой страны больше не блокирует его же у игрока. Старые ключи
  // без страны тоже учитываются для совместимости.
  final fresh = eligible
      .where(
        (event) =>
            !recent.contains('$countryId|${event.id}') &&
            !recent.contains(event.id),
      )
      .toList(growable: false);
  final pool = fresh.isEmpty ? eligible : fresh;
  final totalWeight = pool.fold<int>(0, (sum, event) => sum + event.weight);
  if (totalWeight <= 0) return null;

  var roll = randomInt(
    state.seed,
    state.day,
    'event-pick|$countryId',
    1,
    totalWeight,
  );
  GameEvent? selected;
  for (final event in pool) {
    roll -= event.weight;
    if (roll <= 0) {
      selected = event;
      break;
    }
  }
  selected ??= pool.last;
  final target = selected.targetNeighbor
      ? _randomNeighbor(state, countryId)
      : '';
  return EventTrigger(selected, target);
}

WorldState maybeTriggerEvent(WorldState state) {
  if (state.gameEnd != null) return state;
  if (state.pendingEvent != null || state.day < 2) return state;
  if (random01(state.seed, state.day, 'event-trigger') >= 0.025) {
    return state;
  }
  final trigger = pickEventFor(state, state.playerCountryId);
  if (trigger == null) return state;

  final event = trigger.event;
  var next = state.copyWith(
    pendingEvent: PendingEvent(
      eventId: event.id,
      day: state.day,
      targetCountryId: trigger.targetCountryId,
    ),
  );
  next = _withNews(
    next,
    title: 'Событие: ${event.title}',
    body: event.body,
    type: 'event',
  );
  return next;
}

WorldState autoResolvePendingEvent(WorldState state) {
  if (state.pendingEvent == null) return state;
  final pending = state.pendingEvent!;
  final event = eventById(pending.eventId);
  if (event == null) return resolveEvent(state, 0);
  return resolveEvent(state, _neutralChoiceIndex(event));
}

/// Вариант для авторазрешения события.
///
/// Раньше брался первый вариант, который часто был самым выгодным. Теперь
/// выбирается «ответственный» вариант: он сохраняет стабильность и
/// легитимность, но не получает бесплатный рост ВВП.
int _neutralChoiceIndex(GameEvent event) {
  var best = 0;
  var bestScore = -double.infinity;
  for (var index = 0; index < event.choices.length; index += 1) {
    final effects = event.choices[index].effects;
    final score =
        effects.stability * 3 +
        effects.legitimacy * 3 +
        effects.eliteSupport * 0.5 +
        effects.socialShare * 50 +
        effects.infrastructure * 0.5 +
        effects.gdpShare.clamp(0.0, 0.02) * 20 -
        (-effects.gdpShare).clamp(0.0, 0.02) * 100 -
        effects.debtShare * 100 -
        effects.treasuryShare.abs() * 20;
    if (score > bestScore) {
      bestScore = score;
      best = index;
    }
  }
  return best;
}

WorldState resolveEvent(WorldState state, int choiceIndex) {
  final pending = state.pendingEvent;
  if (pending == null) return state;
  final event = eventById(pending.eventId);
  if (event == null) {
    return state.copyWith(clearPendingEvent: true);
  }
  final index = choiceIndex.clamp(0, event.choices.length - 1);
  final choice = event.choices[index];
  var next = applyEventChoice(
    state,
    state.playerCountryId,
    choice,
    pending.targetCountryId,
  );
  if (pending.chainId != null && pending.stageIndex != null) {
    next = _advanceChainAfterPlayerChoice(
      next,
      pending.chainId!,
      pending.stageIndex!,
      index,
    );
  }
  final key = '${state.playerCountryId}|${event.id}';
  final recent = [
    key,
    ...state.recentEvents.where((id) => id != key && id != event.id),
  ].take(80).toList(growable: false);
  next = next.copyWith(clearPendingEvent: true, recentEvents: recent);
  return _withNews(
    next,
    title: event.title,
    body: '${choice.label}. ${choice.description}',
    type: event.type,
  );
}

/// Доля исходного эффекта события, которая реально доходит до казны.
///
/// Полные 1–2% ВВП за одно событие были слишком большими: казна обнулялась
/// за несколько случайных происшествий. Уменьшаем эффект, но сохраняем
/// разницу между вариантами выбора.
const double _eventTreasuryScale = 0.18;

/// Доля изменения ВВП от события, которая реально применяется.
const double _eventGdpScale = 0.35;

/// Фактическое изменение ВВП от события (доля), уже с учётом масштаба.
///
/// Используется и симуляцией, и интерфейсом, чтобы игрок видел реальные
/// цифры, а не исходные коэффициенты контента.
double eventGdpDeltaShare(EventEffects effects) =>
    effects.gdpShare * _eventGdpScale;

/// Фактическое изменение казны от события.
///
/// Значение масштабируется, а жёсткий предел в пять дней доходов остаётся
/// только страховкой от особенно крупных эффектов.
double eventTreasuryDelta(CountryState country, EventEffects effects) {
  if (effects.treasuryShare == 0) return 0;
  final raw = country.gdp * effects.treasuryShare * _eventTreasuryScale;
  if (raw == 0) return 0;
  final dailyRevenue =
      country.gdp *
      country.taxRate /
      365 *
      (0.7 + 0.3 * country.stability / 100);
  final cap = math.max(dailyRevenue * 5, country.gdp * 0.0025);
  return raw.clamp(-cap, cap);
}

/// Детерминированная цель для события без явного соседа.
///
/// Раньше `relationDelta` у таких событий молча терялся. Теперь выбирается
/// сосед (если он есть), иначе одна из крупнейших стран мира.
String _eventRelationTarget(WorldState state, String countryId, int delta) {
  final neighbors = <String>{};
  for (final region in state.regions.values) {
    if (region.ownerId != countryId && region.controllerId != countryId) {
      continue;
    }
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor == null) continue;
      final other = neighbor.controllerId;
      if (other == countryId) continue;
      final country = state.countries[other];
      if (country == null || country.collapsed || !country.sovereign) continue;
      neighbors.add(other);
    }
  }
  final List<String> candidates;
  if (neighbors.isNotEmpty) {
    candidates = neighbors.toList()..sort();
  } else {
    final ranked = state.countries.values
        .where(
          (item) =>
              item.id != countryId && item.sovereign && !item.collapsed,
        )
        .toList()
      ..sort((a, b) {
        final byGdp = b.gdp.compareTo(a.gdp);
        return byGdp != 0 ? byGdp : a.id.compareTo(b.id);
      });
    candidates = ranked.take(10).map((item) => item.id).toList();
  }
  if (candidates.isEmpty) return '';
  final index = randomInt(
    state.seed,
    state.day,
    'event-relation-target|$countryId|$delta',
    0,
    candidates.length - 1,
  );
  return candidates[index];
}

WorldState applyEventChoice(
  WorldState state,
  String countryId,
  EventChoice choice,
  String targetCountryId,
) {
  final country = state.countries[countryId];
  if (country == null) return state;

  final effects = choice.effects;
  var treasury = country.treasury + eventTreasuryDelta(country, effects);
  var debt = country.debt + country.gdp * effects.debtShare;
  if (treasury < 0) {
    debt += -treasury;
    treasury = 0;
  }

  final updated = country.copyWith(
    treasury: treasury,
    debt: math.max(0.0, debt),
    gdp: math.max(0.1, country.gdp * (1 + eventGdpDeltaShare(effects))),
    stability: (country.stability + effects.stability).clamp(0.0, 100.0),
    legitimacy: (country.legitimacy + effects.legitimacy).clamp(0.0, 100.0),
    corruption: (country.corruption + effects.corruption).clamp(0.0, 100.0),
    eliteSupport: (country.eliteSupport + effects.eliteSupport).clamp(
      0.0,
      100.0,
    ),
    taxRate: (country.taxRate + effects.taxRate).clamp(0.15, 0.45),
    militaryShare: (country.militaryShare + effects.militaryShare).clamp(
      0.01,
      0.10,
    ),
    socialShare: (country.socialShare + effects.socialShare).clamp(0.05, 0.25),
    intelShare: (country.intelShare + effects.intelShare).clamp(0.002, 0.02),
    infraShare: (country.infraShare + effects.infraShare).clamp(0.01, 0.08),
    infrastructure: (country.infrastructure + effects.infrastructure).clamp(
      0.0,
      100.0,
    ),
    army: math.max(0.0, country.army * (1 + effects.armyShare)),
  );

  final regions = <String, RegionState>{...state.regions};
  if (effects.gdpShare != 0) {
    final factor = 1 + eventGdpDeltaShare(effects);
    for (final entry in state.regions.entries) {
      if (entry.value.ownerId != countryId) continue;
      regions[entry.key] = entry.value.copyWith(
        gdp: math.max(0.0, entry.value.gdp * factor),
      );
    }
  }

  var next = state.copyWith(
    countries: {...state.countries, countryId: updated},
    regions: regions,
  );
  if (effects.armyShare < 0) {
    next = normalizeArmyDeployment(next, countryId);
  }

  if (effects.relationDelta != 0) {
    var target = targetCountryId;
    if (target.isEmpty || target == countryId) {
      target = _eventRelationTarget(
        next,
        countryId,
        effects.relationDelta,
      );
    }
    if (target.isNotEmpty &&
        target != countryId &&
        next.countries.containsKey(target)) {
      final key = relationKey(countryId, target);
      final value =
          (relationBetween(next, countryId, target) + effects.relationDelta)
              .clamp(-100, 100)
              .toInt();
      next = next.copyWith(relations: {...next.relations, key: value});
    }
  }

  if (countryId == state.playerCountryId && effects.influence != 0) {
    next = next.copyWith(
      influence: (next.influence + effects.influence)
          .clamp(0, WorldState.maxInfluence)
          .toInt(),
    );
  }
  return next;
}

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  required String type,
  NewsImportance importance = NewsImportance.normal,
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: type,
    importance: importance,
  );
  return state.copyWith(
    news: [item, ...state.news].take(80).toList(growable: false),
  );
}
