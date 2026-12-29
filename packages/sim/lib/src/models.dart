import 'dart:math' as math;

import 'initial_relations.dart';

const int currentSaveSchemaVersion = 33;

/// Значение по умолчанию для дня мобилизации: мобилизации ещё не было.
const int neverMobilizedDay = -1000;

/// Значение по умолчанию для дня последней угрозы у границы.
const int neverThreatenedDay = -1000;

/// Степень мобилизации страны.
enum MobilizationLevel {
  none('none', 'Мобилизация не объявлена', 0, 0, 0),
  partial('partial', 'Частичная мобилизация', 0.25, 0.01, 0.004),
  full('full', 'Всеобщая мобилизация', 0.5, 0.02, 0.008);

  const MobilizationLevel(
    this.code,
    this.label,
    this.manpowerShare,
    this.growthPenalty,
    this.spendingShare,
  );

  final String code;
  final String label;

  /// Доля людских ресурсов, которая призывается при этом уровне.
  /// Для перехода partial → full считается как дополнительная доля.
  final double manpowerShare;

  /// Ежегодная потеря роста ВВП, доля.
  final double growthPenalty;

  /// Дополнительные расходы, доля ВВП в год.
  final double spendingShare;

  bool get isActive => this != MobilizationLevel.none;

  static MobilizationLevel? fromCode(String? code) {
    for (final level in values) {
      if (level.code == code) return level;
    }
    return null;
  }
}

enum NationalAmbition {
  survival(
    'survival',
    'Выживание',
    'Сохранить государство и суверенитет до конца пятилетки.',
  ),
  regionalLeader(
    'regional',
    'Региональный лидер',
    'Войти в топ-3 по влиянию на своём континенте.',
  ),
  greatPower(
    'great',
    'Великая держава',
    'Войти в топ-10 стран мира по индексу влияния.',
  ),
  tradePower(
    'trade',
    'Торговая держава',
    'Войти в топ-20% по ВВП на душу и заключить торговые соглашения.',
  );

  const NationalAmbition(this.code, this.label, this.description);

  final String code;
  final String label;
  final String description;

  static NationalAmbition? fromCode(String? code) {
    for (final ambition in values) {
      if (ambition.code == code) return ambition;
    }
    return null;
  }
}

/// Испытание партии: правила поверх сценария мира.
enum GameChallenge {
  none('none', 'Без испытания', 'Стандартные правила партии.'),
  smallPower(
    'smallPower',
    'Малая держава',
    'Доступны только страны с ВВП меньше 100 млрд.',
  ),
  debtLoop(
    'debtLoop',
    'Долговая петля',
    'Старт с долгом 120% ВВП: придётся выбираться из ямы.',
  ),
  isolation(
    'isolation',
    'Изоляция',
    'Крупные державы относятся к тебе хуже, союзов на старте нет.',
  ),
  pacifist(
    'pacifist',
    'Пацифист',
    'Нельзя объявлять войны: только защита и дипломатия.',
  ),
  armsRace(
    'armsRace',
    'Гонка вооружений',
    'Армии и военные расходы выше, напряжение в мире растёт.',
  ),
  underSanctions(
    'sanctions',
    'Под санкциями',
    'Старт под санкциями крупных экономик.',
  ),
  shortShift(
    'shortShift',
    'Короткая смена',
    'Партия длится один год: 365 дней.',
  ),
  marathon('marathon', 'Марафон', 'Партия длится десять лет: 3650 дней.');

  const GameChallenge(this.code, this.label, this.description);

  final String code;
  final String label;
  final String description;

  /// Длина партии по умолчанию для испытания.
  int get horizonDays => switch (this) {
    GameChallenge.shortShift => 365,
    GameChallenge.marathon => 3650,
    _ => 1825,
  };

  static GameChallenge? fromCode(String? code) {
    for (final challenge in values) {
      if (challenge.code == code) return challenge;
    }
    return null;
  }
}

enum GameEndReason {
  timeLimit('time', 'Пятилетка завершена'),
  collapsed('collapsed', 'Государство потеряно'),
  coup('coup', 'Переворот'),
  playerEnded('player', 'Итоги подведены досрочно');

  const GameEndReason(this.code, this.label);

  final String code;
  final String label;

  static GameEndReason? fromCode(String? code) {
    for (final reason in values) {
      if (reason.code == code) return reason;
    }
    return null;
  }
}

class GameEnd {
  const GameEnd({
    required this.reason,
    required this.day,
    required this.score,
    required this.rank,
    required this.totalCountries,
    this.economyScore = 0,
    this.militaryScore = 0,
    this.techScore = 0,
    this.allianceScore = 0,
    this.stabilityScore = 0,
    this.penalty = 0,
    this.title = '',
  });

  final GameEndReason reason;
  final int day;
  final double score;
  final int rank;
  final int totalCountries;
  final double economyScore;
  final double militaryScore;
  final double techScore;
  final double allianceScore;
  final double stabilityScore;
  final double penalty;
  final String title;

  Map<String, dynamic> toJson() => {
    'reason': reason.code,
    'day': day,
    'score': score,
    'rank': rank,
    'totalCountries': totalCountries,
    'economyScore': economyScore,
    'militaryScore': militaryScore,
    'techScore': techScore,
    'allianceScore': allianceScore,
    'stabilityScore': stabilityScore,
    'penalty': penalty,
    'title': title,
  };

  factory GameEnd.fromJson(Map<String, dynamic> json) {
    final reason = GameEndReason.fromCode(json['reason']?.toString());
    if (reason == null) {
      throw const FormatException('Неизвестная причина завершения партии');
    }
    return GameEnd(
      reason: reason,
      day: _asInt(json['day']),
      score: _asDouble(json['score']),
      rank: _asInt(json['rank'], 1),
      totalCountries: _asInt(json['totalCountries'], 1),
      economyScore: _asDouble(json['economyScore']),
      militaryScore: _asDouble(json['militaryScore']),
      techScore: _asDouble(json['techScore']),
      allianceScore: _asDouble(json['allianceScore']),
      stabilityScore: _asDouble(json['stabilityScore']),
      penalty: _asDouble(json['penalty']),
      title: json['title']?.toString() ?? '',
    );
  }
}

enum GovernmentType {
  democracy('democracy', 'Демократия'),
  authoritarian('authoritarian', 'Авторитарный режим'),
  hybrid('hybrid', 'Гибридный режим');

  const GovernmentType(this.code, this.label);

  final String code;
  final String label;

  static GovernmentType? fromCode(String? code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

/// Стадия политического кризиса страны.
enum PoliticalCrisisStage {
  protests('protests', 'Протесты'),
  crisis('crisis', 'Политический кризис');

  const PoliticalCrisisStage(this.code, this.label);

  final String code;
  final String label;

  static PoliticalCrisisStage? fromCode(String? code) {
    for (final stage in values) {
      if (stage.code == code) return stage;
    }
    return null;
  }
}

/// Причина, с которой начался политический кризис.
enum PoliticalCrisisCause {
  corruption('corruption', 'Коррупция'),
  war('war', 'Война'),
  inequality('inequality', 'Неравенство'),
  repression('repression', 'Репрессии'),
  legitimacy('legitimacy', 'Потеря доверия'),
  separatism('separatism', 'Сепаратизм');

  const PoliticalCrisisCause(this.code, this.label);

  final String code;
  final String label;

  static PoliticalCrisisCause? fromCode(String? code) {
    for (final cause in values) {
      if (cause.code == code) return cause;
    }
    return null;
  }
}

/// Активный политический кризис страны ИИ.
///
/// Кризис проходит две стадии: протесты, затем политический кризис.
/// Через несколько недель он разрешается выборами, реформами или
/// силовым разгоном — в зависимости от типа власти и тяжести.
class PoliticalCrisis {
  const PoliticalCrisis({
    required this.countryId,
    required this.startDay,
    required this.stage,
    required this.severity,
    required this.cause,
  });

  final String countryId;
  final int startDay;
  final PoliticalCrisisStage stage;

  /// Тяжесть кризиса: 0–100.
  final double severity;
  final PoliticalCrisisCause cause;

  PoliticalCrisis copyWith({PoliticalCrisisStage? stage, double? severity}) {
    return PoliticalCrisis(
      countryId: countryId,
      startDay: startDay,
      stage: stage ?? this.stage,
      severity: severity ?? this.severity,
      cause: cause,
    );
  }

  Map<String, dynamic> toJson() => {
    'countryId': countryId,
    'startDay': startDay,
    'stage': stage.code,
    'severity': severity,
    'cause': cause.code,
  };

  factory PoliticalCrisis.fromJson(Map<String, dynamic> json) {
    final countryId = json['countryId']?.toString() ?? '';
    if (countryId.isEmpty) {
      throw const FormatException('Политический кризис без страны');
    }
    return PoliticalCrisis(
      countryId: countryId,
      startDay: _asInt(json['startDay']),
      stage:
          PoliticalCrisisStage.fromCode(json['stage']?.toString()) ??
          PoliticalCrisisStage.protests,
      severity: _asDouble(json['severity'], 30).clamp(0.0, 100.0),
      cause:
          PoliticalCrisisCause.fromCode(json['cause']?.toString()) ??
          PoliticalCrisisCause.legitimacy,
    );
  }
}

enum AiProfile {
  aggressor('aggressor', 'Агрессор'),
  defender('defender', 'Защитник'),
  trader('trader', 'Торговец'),
  opportunist('opportunist', 'Оппортунист'),
  isolationist('isolationist', 'Изоляционист');

  const AiProfile(this.code, this.label);

  final String code;
  final String label;

  static AiProfile? fromCode(String? code) {
    for (final profile in values) {
      if (profile.code == code) return profile;
    }
    return null;
  }
}

enum AiDifficulty {
  easy('easy', 'Лёгкая', 0.45),
  normal('normal', 'Обычная', 1.0),
  hard('hard', 'Сложная', 1.6);

  const AiDifficulty(this.code, this.label, this.aggression);

  final String code;
  final String label;
  final double aggression;

  /// Множитель срока подготовки к войне: лёгкому ИИ нужно больше времени.
  double get preparationScale => switch (this) {
    AiDifficulty.easy => 1.5,
    AiDifficulty.normal => 1.0,
    AiDifficulty.hard => 0.75,
  };

  /// Насколько легко ИИ соглашается на мир с игроком.
  double get peaceFlexibility => switch (this) {
    AiDifficulty.easy => 1.15,
    AiDifficulty.normal => 1.0,
    AiDifficulty.hard => 0.85,
  };

  static AiDifficulty? fromCode(String? code) {
    for (final level in values) {
      if (level.code == code) return level;
    }
    return null;
  }
}

/// Долгосрочная цель страны. План хранится в состоянии, а не пересчитывается
/// каждый день: так действия ИИ остаются связными, а игрок видит курс страны.
enum AiGoal {
  survive('survive', 'Выживание'),
  secureBorder('secureBorder', 'Защита границы'),
  secureResources('secureResources', 'Ресурсная безопасность'),
  recoverTerritory('recoverTerritory', 'Возврат территорий'),
  developEconomy('developEconomy', 'Развитие экономики'),
  expandInfluence('expandInfluence', 'Расширение влияния'),
  containRival('containRival', 'Сдерживание соперника');

  const AiGoal(this.code, this.label);

  final String code;
  final String label;

  static AiGoal? fromCode(String? code) {
    for (final goal in values) {
      if (goal.code == code) return goal;
    }
    return null;
  }
}

/// Национальный план ИИ на несколько месяцев.
///
/// Это не приказ на каждый день, а рамка: цель, цель-страна, приоритеты,
/// горизонт и шаг. Действия ИИ должны ссылаться на план, иначе мир снова
/// превращается в набор случайных реакций.
class AiPlan {
  const AiPlan({
    required this.goal,
    this.targetId = '',
    this.aggression = 0.3,
    this.diplomacy = 0.5,
    this.military = 0.5,
    required this.reason,
    this.createdDay = 0,
    this.reviewDay = 0,
    this.step = '',
    this.progress = 0,
  });

  final AiGoal goal;
  final String targetId;
  final double aggression;
  final double diplomacy;
  final double military;
  final String reason;
  final int createdDay;
  final int reviewDay;

  /// Текущий шаг плана: buildup, diplomacy, sanctions, war, recovery.
  final String step;

  /// Прогресс плана 0–100.
  final int progress;

  AiPlan copyWith({
    AiGoal? goal,
    String? targetId,
    double? aggression,
    double? diplomacy,
    double? military,
    String? reason,
    int? createdDay,
    int? reviewDay,
    String? step,
    int? progress,
  }) {
    return AiPlan(
      goal: goal ?? this.goal,
      targetId: targetId ?? this.targetId,
      aggression: aggression ?? this.aggression,
      diplomacy: diplomacy ?? this.diplomacy,
      military: military ?? this.military,
      reason: reason ?? this.reason,
      createdDay: createdDay ?? this.createdDay,
      reviewDay: reviewDay ?? this.reviewDay,
      step: step ?? this.step,
      progress: progress ?? this.progress,
    );
  }

  Map<String, dynamic> toJson() => {
    'goal': goal.code,
    'targetId': targetId,
    'aggression': aggression,
    'diplomacy': diplomacy,
    'military': military,
    'reason': reason,
    'createdDay': createdDay,
    'reviewDay': reviewDay,
    'step': step,
    'progress': progress,
  };

  factory AiPlan.fromJson(Map<String, dynamic> json) {
    return AiPlan(
      goal: AiGoal.fromCode(json['goal']?.toString()) ?? AiGoal.survive,
      targetId: json['targetId']?.toString() ?? '',
      aggression: _asDouble(json['aggression'], 0.3).clamp(0.0, 1.0),
      diplomacy: _asDouble(json['diplomacy'], 0.5).clamp(0.0, 1.0),
      military: _asDouble(json['military'], 0.5).clamp(0.0, 1.0),
      reason: json['reason']?.toString() ?? '',
      createdDay: _asInt(json['createdDay']),
      reviewDay: _asInt(json['reviewDay']),
      step: json['step']?.toString() ?? '',
      progress: _asInt(json['progress']).clamp(0, 100),
    );
  }
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return fallback;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return fallback;
}

Map<String, double> _readFactions(dynamic value) {
  if (value is! Map) return const {};
  final result = <String, double>{};
  for (final entry in value.entries) {
    final item = entry.value;
    if (item is num) {
      result[entry.key.toString()] = item.toDouble().clamp(0.0, 100.0);
    }
  }
  return result;
}

List<AiDecisionRecord> _readDecisions(dynamic value) {
  if (value is! List) return const [];
  final result = <AiDecisionRecord>[];
  for (final item in value) {
    if (item is Map<String, dynamic>) {
      result.add(AiDecisionRecord.fromJson(item));
    }
  }
  return result;
}

class EconomyConfig {
  const EconomyConfig({
    this.interestRate = 0.04,
    this.baseGrowth = 0.012,
    this.infraGrowthFactor = 0.5,
    this.maxGrowth = 0.07,
    this.minGrowth = -0.10,
    this.maxDebtRatioForPenalty = 1.0,
  });

  final double interestRate;
  final double baseGrowth;
  final double infraGrowthFactor;
  final double maxGrowth;
  final double minGrowth;
  final double maxDebtRatioForPenalty;

  static const EconomyConfig defaults = EconomyConfig();

  Map<String, dynamic> toJson() => {
    'interestRate': interestRate,
    'baseGrowth': baseGrowth,
    'infraGrowthFactor': infraGrowthFactor,
    'maxGrowth': maxGrowth,
    'minGrowth': minGrowth,
    'maxDebtRatioForPenalty': maxDebtRatioForPenalty,
  };

  factory EconomyConfig.fromJson(Map<String, dynamic> json) {
    return EconomyConfig(
      interestRate: _asDouble(json['interestRate'], 0.04),
      baseGrowth: _asDouble(json['baseGrowth'], 0.015),
      infraGrowthFactor: _asDouble(json['infraGrowthFactor'], 0.5),
      maxGrowth: _asDouble(json['maxGrowth'], 0.08),
      minGrowth: _asDouble(json['minGrowth'], -0.10),
      maxDebtRatioForPenalty: _asDouble(json['maxDebtRatioForPenalty'], 1.0),
    );
  }
}

/// Черты лидера влияют на приоритеты страны и решения ИИ.
enum LeaderTrait {
  reformer('reformer', 'Реформатор'),
  hardliner('hardliner', 'Жёсткий курс'),
  technocrat('technocrat', 'Технократ'),
  populist('populist', 'Популист'),
  general('general', 'Силовик');

  const LeaderTrait(this.code, this.label);

  final String code;
  final String label;

  static LeaderTrait fromCode(String? code) {
    for (final trait in values) {
      if (trait.code == code) return trait;
    }
    return LeaderTrait.technocrat;
  }
}

/// Лидер страны. Меняется на выборах и после переворотов.
class Leader {
  const Leader({
    this.name = '',
    this.title = '',
    this.party = '',
    this.trait = LeaderTrait.technocrat,
    this.sinceDay = 0,
  });

  final String name;
  final String title;
  final String party;
  final LeaderTrait trait;
  final int sinceDay;

  bool get isEmpty => name.isEmpty;

  String get displayName => isEmpty ? 'Нет данных' : name;

  Leader copyWith({
    String? name,
    String? title,
    String? party,
    LeaderTrait? trait,
    int? sinceDay,
  }) {
    return Leader(
      name: name ?? this.name,
      title: title ?? this.title,
      party: party ?? this.party,
      trait: trait ?? this.trait,
      sinceDay: sinceDay ?? this.sinceDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'title': title,
    'party': party,
    'trait': trait.code,
    'sinceDay': sinceDay,
  };

  factory Leader.fromJson(Map<String, dynamic> json) {
    return Leader(
      name: json['name']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      party: json['party']?.toString() ?? '',
      trait: LeaderTrait.fromCode(json['trait']?.toString()),
      sinceDay: _asInt(json['sinceDay']),
    );
  }
}

/// Память страны о других государствах.
///
/// Хранится разреженно: только те страны, с которыми были значимые события.
/// Доверие и обиды меняют дипломатию и решения ИИ.
class CountryMemory {
  const CountryMemory({
    this.trust = const {},
    this.grudges = const {},
    this.warWins = 0,
    this.warLosses = 0,
    this.brokenTreaties = 0,
    this.lastWarDay = -1,
  });

  final Map<String, int> trust;
  final Map<String, int> grudges;
  final int warWins;
  final int warLosses;
  final int brokenTreaties;
  final int lastWarDay;

  int trustOf(String countryId) => trust[countryId] ?? 0;
  int grudgeOf(String countryId) => grudges[countryId] ?? 0;

  CountryMemory copyWith({
    Map<String, int>? trust,
    Map<String, int>? grudges,
    int? warWins,
    int? warLosses,
    int? brokenTreaties,
    int? lastWarDay,
  }) {
    return CountryMemory(
      trust: trust ?? this.trust,
      grudges: grudges ?? this.grudges,
      warWins: warWins ?? this.warWins,
      warLosses: warLosses ?? this.warLosses,
      brokenTreaties: brokenTreaties ?? this.brokenTreaties,
      lastWarDay: lastWarDay ?? this.lastWarDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'trust': trust,
    'grudges': grudges,
    'warWins': warWins,
    'warLosses': warLosses,
    'brokenTreaties': brokenTreaties,
    'lastWarDay': lastWarDay,
  };

  factory CountryMemory.fromJson(Map<String, dynamic> json) {
    Map<String, int> readMap(dynamic value) {
      final result = <String, int>{};
      if (value is Map) {
        for (final entry in value.entries) {
          final item = entry.value;
          if (item is num) result[entry.key.toString()] = item.toInt();
        }
      }
      return result;
    }

    return CountryMemory(
      trust: readMap(json['trust']),
      grudges: readMap(json['grudges']),
      warWins: _asInt(json['warWins']),
      warLosses: _asInt(json['warLosses']),
      brokenTreaties: _asInt(json['brokenTreaties']),
      lastWarDay: _asInt(json['lastWarDay'], -1),
    );
  }
}

/// Направление научно-технической политики.
enum ResearchFocus {
  balanced('balanced', 'Сбалансированно'),
  military('military', 'Оборона'),
  economy('economy', 'Экономика'),
  infrastructure('infrastructure', 'Инфраструктура'),
  intelligence('intelligence', 'Разведка'),
  technology('technology', 'Технологии');

  const ResearchFocus(this.code, this.label);

  final String code;
  final String label;

  static ResearchFocus fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return ResearchFocus.balanced;
  }
}

/// Политические партии, влияющие на выборы и коалиции.
enum PoliticalParty {
  order('order', 'Порядок', 'Безопасность и стабильность'),
  business('business', 'Бизнес', 'Рынок и инвестиции'),
  social('social', 'Социал-демократы', 'Социальные расходы и равенство'),
  regional('regional', 'Регионы', 'Децентрализация и местная власть'),
  green('green', 'Зелёные', 'Экология и технологии');

  const PoliticalParty(this.code, this.label, this.description);

  final String code;
  final String label;
  final String description;

  static PoliticalParty fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return PoliticalParty.order;
  }
}

class CountryState {
  const CountryState({
    required this.id,
    required this.name,
    this.continent = '',
    required this.population,
    required this.gdp,
    required this.taxRate,
    required this.militaryShare,
    required this.socialShare,
    required this.intelShare,
    required this.infraShare,
    this.researchShare = 0.01,
    required this.debt,
    required this.treasury,
    required this.stability,
    this.legitimacy = 60,
    this.corruption = 25,
    this.government = GovernmentType.hybrid,
    this.eliteSupport = 50,
    this.leader = const Leader(),
    this.memory = const CountryMemory(),
    this.factions = const {},
    this.lastElectionDay = 0,
    this.lastCrisisDay = -1,
    this.revanchism = 0,
    required this.infrastructure,
    required this.tech,
    required this.manpower,
    this.army = 0,
    this.sovereign = true,
    this.parentId = '',
    this.capitalRegionId = '',
    this.collapsed = false,
    this.aiProfile = AiProfile.opportunist,
    this.armyMovementUsed = 0,
    this.mobilizedDay = neverMobilizedDay,
    this.mobilization = MobilizationLevel.none,
    this.mobilizationRaised = 0,
    this.lastThreatDay = neverThreatenedDay,
    this.sectorShares = const {},
    this.inflation = 2.5,
    this.unemployment = 8,
    this.inequality = 0.35,
    this.researchFocus = ResearchFocus.balanced,
    this.researchPoints = 0,
    this.reputation = 50,
    this.powPressure = 0,
    this.partySupport = const {},
    this.coalition = const [],
    this.civilWar = false,
    this.civilWarDay = -1,
    this.armyComposition = const {},
    this.aiPlan,
    this.lastInvestmentDay = -1,
    this.warPreparationDay = -1,
    this.recentDecisions = const [],
    this.frontRegionIds = const [],
    this.lastFrontDay = -1,
  });

  final String id;
  final String name;

  /// Континент/регион мира для региональных целей.
  final String continent;

  /// Население в миллионах.
  final double population;

  /// ВВП в млрд USD.
  final double gdp;

  final double taxRate;
  final double militaryShare;
  final double socialShare;
  final double intelShare;
  final double infraShare;

  /// Доля ВВП на науку и разработки.
  final double researchShare;

  final double debt;
  final double treasury;
  final double stability;

  /// Политическая легитимность власти: 0–100.
  final double legitimacy;

  /// Коррупция: 0–100. Снижает доходы и подрывает доверие.
  final double corruption;

  /// Тип политической системы.
  final GovernmentType government;

  /// Поддержка элит: 0–100. Низкая поддержка ведёт к переворотам.
  final double eliteSupport;

  /// Действующий лидер страны.
  final Leader leader;

  /// Память о доверии, обидах и войнах.
  final CountryMemory memory;

  /// Поддержка фракций: армия, бизнес, общество, регионы.
  final Map<String, double> factions;

  /// День последних выборов. Для демократий выборы раз в 365 дней.
  final int lastElectionDay;

  /// День последнего политического кризиса; −1 — кризиса ещё не было.
  final int lastCrisisDay;

  /// Желание вернуть утраченные территории: 0–100.
  final double revanchism;

  final double infrastructure;
  final double tech;

  /// Доступные людские ресурсы в миллионах.
  final double manpower;

  /// Вся армия страны в тысячах солдат: резерв + гарнизоны регионов.
  final double army;

  /// Суверенное государство. Несуверенные территории (зависимости, базы,
  /// заморские владения) не должны вести самостоятельную внешнюю политику.
  final bool sovereign;

  /// Суверенная страна-опекун для зависимой территории; пусто — нет.
  final String parentId;

  /// Устарело: столицы убраны из игры. Поле остаётся для совместимости сейвов.
  final String capitalRegionId;

  /// Страна потеряла все регионы и больше не участвует в мировой политике.
  final bool collapsed;

  /// Профиль стратегического ИИ; для страны игрока не используется.
  final AiProfile aiProfile;

  /// Сколько войск уже перемещено за текущий день, тыс.
  final double armyMovementUsed;

  /// День последней мобилизации; neverMobilizedDay — мобилизации не было.
  final int mobilizedDay;

  /// Текущая степень мобилизации.
  final MobilizationLevel mobilization;

  /// Сколько солдат призвано мобилизацией всего, тыс. Нужно для демобилизации.
  final double mobilizationRaised;

  /// День последнего обнаружения чужого сосредоточения у границы.
  final int lastThreatDay;

  /// Доли отраслей в экономике: agriculture, energy, industry, services, technology.
  final Map<String, double> sectorShares;

  /// Инфляция, % в год.
  final double inflation;

  /// Безработица, %.
  final double unemployment;

  /// Неравенство, 0–1.
  final double inequality;

  /// Направление научно-технической политики.
  final ResearchFocus researchFocus;

  /// Накопленные очки исследований до следующего повышения технологий.
  final double researchPoints;

  /// Международная репутация: 0–100.
  final double reputation;

  /// Поддержка партий: код партии -> 0–100.
  final Map<String, double> partySupport;

  /// Правящая коалиция: коды партий.
  final List<String> coalition;

  /// Идёт гражданская война.
  final bool civilWar;

  /// День начала гражданской войны; −1 — войны нет.
  final int civilWarDay;

  /// Состав армии: infantry, armor, artillery, air, navy (доли).
  final Map<String, double> armyComposition;

  /// Национальный план ИИ; у страны игрока обычно null.
  final AiPlan? aiPlan;

  /// День последней инвестиции ИИ в регион; −1 — инвестиций не было.
  final int lastInvestmentDay;

  /// День начала подготовки к войне; −1 — подготовки нет.
  final int warPreparationDay;

  /// Последние решения ИИ по этой стране (для карточки и таймлайна).
  final List<AiDecisionRecord> recentDecisions;

  /// Объявленный фронт: регионы, куда страна стягивает армию.
  final List<String> frontRegionIds;

  /// Давление от своих солдат в плену: 0–100.
  final double powPressure;

  /// День последнего формирования фронта; −1 — фронт ещё не формировался.
  ///
  /// Нужен ИИ, чтобы не переставлять фронт каждый день: один приказ
  /// в [frontFormationCooldownDays] дней.
  final int lastFrontDay;

  /// Дневной лимит перемещения войск, тыс.
  double get armyMovementCapacity {
    final value = army * 0.15;
    return value < 1 ? 1 : value;
  }

  double get armyMovementRemaining {
    final value = armyMovementCapacity - armyMovementUsed;
    return value < 0 ? 0 : value;
  }

  double get gdpPerCapita {
    if (population <= 0) return 0;
    return gdp * 1000 / population;
  }

  double get totalSpendingShare =>
      militaryShare + socialShare + intelShare + infraShare + researchShare;

  double get debtRatio => gdp > 0 ? debt / gdp : 0;

  CountryState copyWith({
    String? name,
    String? continent,
    double? population,
    double? gdp,
    double? taxRate,
    double? militaryShare,
    double? socialShare,
    double? intelShare,
    double? infraShare,
    double? researchShare,
    double? debt,
    double? treasury,
    double? stability,
    double? legitimacy,
    double? corruption,
    GovernmentType? government,
    double? eliteSupport,
    Leader? leader,
    CountryMemory? memory,
    Map<String, double>? factions,
    int? lastElectionDay,
    int? lastCrisisDay,
    double? revanchism,
    double? infrastructure,
    double? tech,
    double? manpower,
    double? army,
    bool? sovereign,
    String? parentId,
    String? capitalRegionId,
    bool? collapsed,
    AiProfile? aiProfile,
    double? armyMovementUsed,
    int? mobilizedDay,
    MobilizationLevel? mobilization,
    double? mobilizationRaised,
    int? lastThreatDay,
    Map<String, double>? sectorShares,
    double? inflation,
    double? unemployment,
    double? inequality,
    ResearchFocus? researchFocus,
    double? researchPoints,
    double? reputation,
    double? powPressure,
    Map<String, double>? partySupport,
    List<String>? coalition,
    bool? civilWar,
    int? civilWarDay,
    Map<String, double>? armyComposition,
    AiPlan? aiPlan,
    int? lastInvestmentDay,
    int? warPreparationDay,
    List<AiDecisionRecord>? recentDecisions,
    List<String>? frontRegionIds,
    int? lastFrontDay,
  }) {
    return CountryState(
      id: id,
      name: name ?? this.name,
      continent: continent ?? this.continent,
      population: population ?? this.population,
      gdp: gdp ?? this.gdp,
      taxRate: taxRate ?? this.taxRate,
      militaryShare: militaryShare ?? this.militaryShare,
      socialShare: socialShare ?? this.socialShare,
      intelShare: intelShare ?? this.intelShare,
      infraShare: infraShare ?? this.infraShare,
      researchShare: researchShare ?? this.researchShare,
      debt: debt ?? this.debt,
      treasury: treasury ?? this.treasury,
      stability: stability ?? this.stability,
      legitimacy: legitimacy ?? this.legitimacy,
      corruption: corruption ?? this.corruption,
      government: government ?? this.government,
      eliteSupport: eliteSupport ?? this.eliteSupport,
      leader: leader ?? this.leader,
      memory: memory ?? this.memory,
      factions: factions ?? this.factions,
      lastElectionDay: lastElectionDay ?? this.lastElectionDay,
      lastCrisisDay: lastCrisisDay ?? this.lastCrisisDay,
      revanchism: revanchism ?? this.revanchism,
      infrastructure: infrastructure ?? this.infrastructure,
      tech: tech ?? this.tech,
      manpower: manpower ?? this.manpower,
      army: army ?? this.army,
      sovereign: sovereign ?? this.sovereign,
      parentId: parentId ?? this.parentId,
      capitalRegionId: capitalRegionId ?? this.capitalRegionId,
      collapsed: collapsed ?? this.collapsed,
      aiProfile: aiProfile ?? this.aiProfile,
      armyMovementUsed: armyMovementUsed ?? this.armyMovementUsed,
      mobilizedDay: mobilizedDay ?? this.mobilizedDay,
      mobilization: mobilization ?? this.mobilization,
      mobilizationRaised: mobilizationRaised ?? this.mobilizationRaised,
      lastThreatDay: lastThreatDay ?? this.lastThreatDay,
      sectorShares: sectorShares ?? this.sectorShares,
      inflation: inflation ?? this.inflation,
      unemployment: unemployment ?? this.unemployment,
      inequality: inequality ?? this.inequality,
      researchFocus: researchFocus ?? this.researchFocus,
      researchPoints: researchPoints ?? this.researchPoints,
      reputation: reputation ?? this.reputation,
      powPressure: powPressure ?? this.powPressure,
      partySupport: partySupport ?? this.partySupport,
      coalition: coalition ?? this.coalition,
      civilWar: civilWar ?? this.civilWar,
      civilWarDay: civilWarDay ?? this.civilWarDay,
      armyComposition: armyComposition ?? this.armyComposition,
      aiPlan: aiPlan ?? this.aiPlan,
      lastInvestmentDay: lastInvestmentDay ?? this.lastInvestmentDay,
      warPreparationDay: warPreparationDay ?? this.warPreparationDay,
      recentDecisions: recentDecisions ?? this.recentDecisions,
      frontRegionIds: frontRegionIds ?? this.frontRegionIds,
      lastFrontDay: lastFrontDay ?? this.lastFrontDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'continent': continent,
    'population': population,
    'gdp': gdp,
    'taxRate': taxRate,
    'militaryShare': militaryShare,
    'socialShare': socialShare,
    'intelShare': intelShare,
    'infraShare': infraShare,
    'researchShare': researchShare,
    'debt': debt,
    'treasury': treasury,
    'stability': stability,
    'legitimacy': legitimacy,
    'corruption': corruption,
    'government': government.code,
    'eliteSupport': eliteSupport,
    'leader': leader.toJson(),
    'memory': memory.toJson(),
    'factions': factions,
    'lastElectionDay': lastElectionDay,
    'lastCrisisDay': lastCrisisDay,
    'revanchism': revanchism,
    'infrastructure': infrastructure,
    'tech': tech,
    'manpower': manpower,
    'army': army,
    'sovereign': sovereign,
    'parentId': parentId,
    'capitalRegionId': capitalRegionId,
    'collapsed': collapsed,
    'aiProfile': aiProfile.code,
    'armyMovementUsed': armyMovementUsed,
    'mobilizedDay': mobilizedDay,
    'mobilization': mobilization.code,
    'mobilizationRaised': mobilizationRaised,
    'lastThreatDay': lastThreatDay,
    'sectorShares': sectorShares,
    'inflation': inflation,
    'unemployment': unemployment,
    'inequality': inequality,
    'researchFocus': researchFocus.code,
    'researchPoints': researchPoints,
    'reputation': reputation,
    'powPressure': powPressure,
    'partySupport': partySupport,
    'coalition': coalition,
    'civilWar': civilWar,
    'civilWarDay': civilWarDay,
    'armyComposition': armyComposition,
    'aiPlan': aiPlan?.toJson(),
    'lastInvestmentDay': lastInvestmentDay,
    'warPreparationDay': warPreparationDay,
    'recentDecisions': [
      for (final decision in recentDecisions) decision.toJson(),
    ],
    'frontRegionIds': frontRegionIds,
    'lastFrontDay': lastFrontDay,
  };

  factory CountryState.fromJson(Map<String, dynamic> json) {
    final population = _asDouble(json['population']);
    return CountryState(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      continent: json['continent']?.toString() ?? '',
      population: population,
      gdp: _asDouble(json['gdp']),
      taxRate: _asDouble(json['taxRate'], 0.28),
      militaryShare: _asDouble(json['militaryShare'], 0.02),
      socialShare: _asDouble(json['socialShare'], 0.12),
      intelShare: _asDouble(json['intelShare'], 0.005),
      infraShare: _asDouble(json['infraShare'], 0.03),
      researchShare: _asDouble(json['researchShare'], 0.01),
      debt: _asDouble(json['debt']),
      treasury: _asDouble(json['treasury']),
      stability: _asDouble(json['stability'], 60),
      legitimacy: _asDouble(json['legitimacy'], 60).clamp(0.0, 100.0),
      corruption: _asDouble(json['corruption'], 25).clamp(0.0, 100.0),
      government:
          GovernmentType.fromCode(json['government']?.toString()) ??
          GovernmentType.hybrid,
      eliteSupport: _asDouble(json['eliteSupport'], 50).clamp(0.0, 100.0),
      leader: json['leader'] is Map<String, dynamic>
          ? Leader.fromJson(json['leader'] as Map<String, dynamic>)
          : const Leader(),
      memory: json['memory'] is Map<String, dynamic>
          ? CountryMemory.fromJson(json['memory'] as Map<String, dynamic>)
          : const CountryMemory(),
      factions: _readFactions(json['factions']),
      lastElectionDay: _asInt(json['lastElectionDay']),
      lastCrisisDay: _asInt(json['lastCrisisDay'], -1),
      revanchism: _asDouble(json['revanchism']).clamp(0.0, 100.0),
      infrastructure: _asDouble(json['infrastructure'], 50),
      tech: _asDouble(json['tech'], 5),
      manpower: _asDouble(json['manpower']),
      army: json['army'] is num ? _asDouble(json['army']) : population * 2,
      sovereign: json['sovereign'] != false,
      parentId: json['parentId']?.toString() ?? '',
      capitalRegionId: json['capitalRegionId']?.toString() ?? '',
      collapsed: json['collapsed'] == true,
      aiProfile:
          AiProfile.fromCode(json['aiProfile']?.toString()) ??
          AiProfile.opportunist,
      armyMovementUsed: _asDouble(json['armyMovementUsed']),
      mobilizedDay: _asInt(json['mobilizedDay'], neverMobilizedDay),
      mobilization:
          MobilizationLevel.fromCode(json['mobilization']?.toString()) ??
          MobilizationLevel.none,
      mobilizationRaised: _asDouble(json['mobilizationRaised']),
      lastThreatDay: _asInt(json['lastThreatDay'], neverThreatenedDay),
      sectorShares: _readFactions(json['sectorShares']),
      inflation: _asDouble(json['inflation'], 2.5).clamp(-5.0, 100.0),
      unemployment: _asDouble(json['unemployment'], 8).clamp(0.0, 100.0),
      inequality: _asDouble(json['inequality'], 0.35).clamp(0.0, 1.0),
      researchFocus: ResearchFocus.fromCode(json['researchFocus']?.toString()),
      researchPoints: _asDouble(json['researchPoints']).clamp(0.0, 1000.0),
      reputation: _asDouble(json['reputation'], 50).clamp(0.0, 100.0),
      powPressure: _asDouble(json['powPressure']).clamp(0.0, 100.0),
      partySupport: _readFactions(json['partySupport']),
      coalition: json['coalition'] is List
          ? (json['coalition'] as List)
                .map((value) => value.toString())
                .toList(growable: false)
          : const [],
      civilWar: json['civilWar'] == true,
      civilWarDay: _asInt(json['civilWarDay'], -1),
      armyComposition: _readFactions(json['armyComposition']),
      aiPlan: json['aiPlan'] is Map<String, dynamic>
          ? AiPlan.fromJson(json['aiPlan'] as Map<String, dynamic>)
          : null,
      lastInvestmentDay: _asInt(json['lastInvestmentDay'], -1),
      warPreparationDay: _asInt(json['warPreparationDay'], -1),
      recentDecisions: _readDecisions(json['recentDecisions']),
      frontRegionIds: json['frontRegionIds'] is List
          ? (json['frontRegionIds'] as List)
                .map((value) => value.toString())
                .toList(growable: false)
          : const [],
      lastFrontDay: _asInt(json['lastFrontDay'], -1),
    );
  }
}

enum TerrainType {
  plains('plains', 'Равнина', 0),
  hills('hills', 'Холмы', 0.10),
  mountains('mountains', 'Горы', 0.25),
  desert('desert', 'Пустыня', 0.08),
  jungle('jungle', 'Джунгли', 0.15),
  forest('forest', 'Леса', 0.12),
  tundra('tundra', 'Тундра', 0.05),
  urban('urban', 'Город', 0.12);

  const TerrainType(this.code, this.label, this.defenseBonus);

  final String code;
  final String label;

  /// Бонус к обороне региона.
  final double defenseBonus;

  static TerrainType fromCode(String? code) {
    for (final terrain in values) {
      if (terrain.code == code) return terrain;
    }
    return TerrainType.plains;
  }
}

class RegionState {
  const RegionState({
    required this.id,
    required this.name,
    required this.countryId,
    required this.ownerId,
    required this.population,
    required this.gdp,
    required this.unrest,
    required this.fortification,
    this.development = 50,
    this.occupierId = '',
    this.neighbors = const [],
    this.troops = 0,
    this.resource,
    this.isCapital = false,
    this.isPort = false,
    this.isCoastal = false,
    this.terrain = TerrainType.plains,
    this.cityName = '',
    this.cityPopulation = 0,
    this.mapX = 0.5,
    this.mapY = 0.5,
    this.destruction = 0,
    this.refugees = 0,
    this.separatism = 0,
    this.rebelControl = false,
    this.rebelStrength = 0,
    this.control = 100,
  });

  final String id;
  final String name;
  final String countryId;
  final String ownerId;

  /// Страна, которая контролирует регион. Пусто — регион у владельца.
  final String occupierId;

  /// Соседние регионы по карте; нужны для войны и фронта.
  final List<String> neighbors;

  /// Гарнизон контролирующей страны в тысячах солдат.
  final double troops;

  /// Население в миллионах.
  final double population;

  /// ВВП в млрд USD.
  final double gdp;

  final double unrest;
  final double fortification;

  /// Местное развитие: инфраструктура, промышленность и качество жизни.
  /// Влияет на распределение ВВП, оборону и недовольство.
  final double development;

  /// Ресурсная специализация региона. При захвате переходит вместе с землёй.
  final ResourceKind? resource;

  /// Регион является столицей владельца.
  final bool isCapital;

  /// В регионе есть крупный морской порт.
  final bool isPort;

  /// Регион имеет выход к морю.
  final bool isCoastal;

  final TerrainType terrain;

  /// Крупнейший город региона (реальные данные Natural Earth).
  final String cityName;

  /// Население крупнейшего города региона, человек.
  final int cityPopulation;

  /// Нормализованные координаты центра региона (Web Mercator, 0..1).
  /// Нужны для морской дистанции, снабжения и карты.
  final double mapX;
  final double mapY;

  /// Разрушения от войны: 0–100.
  final double destruction;

  /// Беженцы, млн человек.
  final double refugees;

  /// Поддержка отделения: 0–100.
  final double separatism;

  /// Регион контролируется повстанцами в гражданской войне.
  final bool rebelControl;

  /// Сила повстанцев в регионе: 0–100.
  final double rebelStrength;

  /// Насколько прочно контролирующая сторона удерживает регион: 0–100.
  ///
  /// Свежезахваченный регион начинается с низкого контроля. Пока контроль
  /// ниже 60, регион не считается закреплённым: он хуже снабжается, даёт
  /// меньше военного счёта и не может служить надёжной базой для наступления.
  final double control;

  /// Порог контроля, после которого регион считается закреплённым.
  static const double consolidationThreshold = 60;

  /// Регион закреплён за контролирующей стороной.
  bool get isConsolidated => control >= consolidationThreshold;

  /// Лояльность региону власти: обратная величина сепаратизма.
  double get loyalty => (100 - separatism).clamp(0.0, 100.0);

  bool get isOccupied => occupierId.isNotEmpty && occupierId != ownerId;

  String get controllerId => occupierId.isEmpty ? ownerId : occupierId;

  RegionState copyWith({
    String? ownerId,
    String? occupierId,
    List<String>? neighbors,
    double? troops,
    double? population,
    double? gdp,
    double? unrest,
    double? fortification,
    double? development,
    ResourceKind? resource,
    bool clearResource = false,
    bool? isCapital,
    bool? isPort,
    bool? isCoastal,
    TerrainType? terrain,
    String? cityName,
    int? cityPopulation,
    double? mapX,
    double? mapY,
    double? destruction,
    double? refugees,
    double? separatism,
    bool? rebelControl,
    double? rebelStrength,
    double? control,
  }) {
    return RegionState(
      id: id,
      name: name,
      countryId: countryId,
      ownerId: ownerId ?? this.ownerId,
      occupierId: occupierId ?? this.occupierId,
      neighbors: neighbors ?? this.neighbors,
      troops: troops ?? this.troops,
      population: population ?? this.population,
      gdp: gdp ?? this.gdp,
      unrest: unrest ?? this.unrest,
      fortification: fortification ?? this.fortification,
      development: development ?? this.development,
      resource: clearResource ? null : resource ?? this.resource,
      isCapital: isCapital ?? this.isCapital,
      isPort: isPort ?? this.isPort,
      isCoastal: isCoastal ?? this.isCoastal,
      terrain: terrain ?? this.terrain,
      cityName: cityName ?? this.cityName,
      cityPopulation: cityPopulation ?? this.cityPopulation,
      mapX: mapX ?? this.mapX,
      mapY: mapY ?? this.mapY,
      destruction: destruction ?? this.destruction,
      refugees: refugees ?? this.refugees,
      separatism: separatism ?? this.separatism,
      rebelControl: rebelControl ?? this.rebelControl,
      rebelStrength: rebelStrength ?? this.rebelStrength,
      control: control ?? this.control,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'countryId': countryId,
    'ownerId': ownerId,
    'occupierId': occupierId,
    'neighbors': neighbors,
    'troops': troops,
    'population': population,
    'gdp': gdp,
    'unrest': unrest,
    'fortification': fortification,
    'development': development,
    'resource': resource?.code,
    'isCapital': isCapital,
    'isPort': isPort,
    'isCoastal': isCoastal,
    'terrain': terrain.code,
    'cityName': cityName,
    'cityPopulation': cityPopulation,
    'mapX': mapX,
    'mapY': mapY,
    'destruction': destruction,
    'refugees': refugees,
    'separatism': separatism,
    'rebelControl': rebelControl,
    'rebelStrength': rebelStrength,
    'control': control,
  };

  factory RegionState.fromJson(Map<String, dynamic> json) {
    final rawNeighbors = json['neighbors'];
    return RegionState(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      countryId: json['countryId']?.toString() ?? '',
      ownerId: json['ownerId']?.toString() ?? '',
      occupierId: json['occupierId']?.toString() ?? '',
      neighbors: rawNeighbors is List
          ? rawNeighbors
                .map((value) => value.toString())
                .toList(growable: false)
          : const [],
      troops: _asDouble(json['troops']),
      population: _asDouble(json['population']),
      gdp: _asDouble(json['gdp']),
      unrest: _asDouble(json['unrest']),
      fortification: _asDouble(json['fortification']),
      development: _asDouble(json['development'], 50).clamp(0.0, 100.0),
      resource: ResourceKind.fromCode(json['resource']?.toString()),
      isCapital: json['isCapital'] == true,
      isPort: json['isPort'] == true,
      isCoastal: json['isCoastal'] == true,
      terrain: TerrainType.fromCode(json['terrain']?.toString()),
      cityName: json['cityName']?.toString() ?? '',
      cityPopulation: _asInt(json['cityPopulation']),
      mapX: _asDouble(json['mapX'], 0.5),
      mapY: _asDouble(json['mapY'], 0.5),
      destruction: _asDouble(json['destruction']).clamp(0.0, 100.0),
      refugees: _asDouble(json['refugees']).clamp(0.0, 10000.0),
      separatism: _asDouble(json['separatism']).clamp(0.0, 100.0),
      rebelControl: json['rebelControl'] == true,
      rebelStrength: _asDouble(json['rebelStrength']).clamp(0.0, 100.0),
      control: json['control'] is num
          ? _asDouble(json['control']).clamp(0.0, 100.0)
          : 100,
    );
  }
}

enum NewsImportance {
  minor('minor', 0),
  normal('normal', 1),
  major('major', 2),
  breaking('breaking', 3);

  const NewsImportance(this.code, this.weight);

  final String code;
  final int weight;

  static NewsImportance fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return NewsImportance.normal;
  }
}

/// Точка истории страны игрока для графиков.
class HistoryPoint {
  const HistoryPoint({
    required this.day,
    required this.gdp,
    required this.treasury,
    required this.debt,
    required this.stability,
    required this.army,
    required this.influence,
  });

  final int day;
  final double gdp;
  final double treasury;
  final double debt;
  final double stability;
  final double army;
  final int influence;

  Map<String, dynamic> toJson() => {
    'day': day,
    'gdp': gdp,
    'treasury': treasury,
    'debt': debt,
    'stability': stability,
    'army': army,
    'influence': influence,
  };

  factory HistoryPoint.fromJson(Map<String, dynamic> json) {
    return HistoryPoint(
      day: _asInt(json['day']),
      gdp: _asDouble(json['gdp']),
      treasury: _asDouble(json['treasury']),
      debt: _asDouble(json['debt']),
      stability: _asDouble(json['stability']),
      army: _asDouble(json['army']),
      influence: _asInt(json['influence']),
    );
  }
}

/// Точка истории мира для длинных графиков дашборда.
class WorldHistoryPoint {
  const WorldHistoryPoint({
    required this.day,
    required this.worldGdp,
    required this.averageStability,
    required this.wars,
    required this.alliances,
    required this.sanctions,
    required this.crises,
    required this.embargoes,
    required this.playerGdp,
    required this.playerShare,
  });

  final int day;
  final double worldGdp;
  final double averageStability;
  final int wars;
  final int alliances;
  final int sanctions;
  final int crises;
  final int embargoes;
  final double playerGdp;

  /// Доля страны игрока в мировом ВВП: 0…1.
  final double playerShare;

  Map<String, dynamic> toJson() => {
    'day': day,
    'worldGdp': worldGdp,
    'averageStability': averageStability,
    'wars': wars,
    'alliances': alliances,
    'sanctions': sanctions,
    'crises': crises,
    'embargoes': embargoes,
    'playerGdp': playerGdp,
    'playerShare': playerShare,
  };

  factory WorldHistoryPoint.fromJson(Map<String, dynamic> json) {
    return WorldHistoryPoint(
      day: _asInt(json['day']),
      worldGdp: _asDouble(json['worldGdp']),
      averageStability: _asDouble(
        json['averageStability'],
        50,
      ).clamp(0.0, 100.0),
      wars: _asInt(json['wars']),
      alliances: _asInt(json['alliances']),
      sanctions: _asInt(json['sanctions']),
      crises: _asInt(json['crises']),
      embargoes: _asInt(json['embargoes']),
      playerGdp: _asDouble(json['playerGdp']),
      playerShare: _asDouble(json['playerShare']).clamp(0.0, 1.0),
    );
  }
}

class NewsItem {
  const NewsItem({
    required this.day,
    required this.title,
    required this.body,
    required this.type,
    this.importance = NewsImportance.normal,
    this.cause = '',
  });

  final int day;
  final String title;
  final String body;
  final String type;
  final NewsImportance importance;

  /// Причина события: ссылка на решение, войну, договор или кризис.
  final String cause;

  Map<String, dynamic> toJson() => {
    'day': day,
    'title': title,
    'body': body,
    'type': type,
    'importance': importance.code,
    'cause': cause,
  };

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    return NewsItem(
      day: _asInt(json['day']),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'news',
      importance: NewsImportance.fromCode(json['importance']?.toString()),
      cause: json['cause']?.toString() ?? '',
    );
  }
}

enum TreatyType {
  tradeAgreement('trade', 'Торговое соглашение', 1, 10, 180),
  nonAggressionPact('nap', 'Пакт о ненападении', 1, 20, 365),
  economicUnion('economic', 'Экономический союз', 2, 25, null),
  militaryAlliance('military', 'Военный союз', 2, 40, null);

  const TreatyType(
    this.code,
    this.label,
    this.influenceCost,
    this.relationThreshold,
    this.durationDays,
  );

  final String code;
  final String label;
  final int influenceCost;
  final int relationThreshold;
  final int? durationDays;

  static TreatyType? fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class Treaty {
  const Treaty({
    required this.type,
    required this.a,
    required this.b,
    required this.startDay,
    this.expiresDay,
  });

  factory Treaty.between(
    TreatyType type,
    String x,
    String y, {
    required int startDay,
  }) {
    final a = x.compareTo(y) <= 0 ? x : y;
    final b = a == x ? y : x;
    final duration = type.durationDays;
    return Treaty(
      type: type,
      a: a,
      b: b,
      startDay: startDay,
      expiresDay: duration == null ? null : startDay + duration,
    );
  }

  final TreatyType type;
  final String a;
  final String b;
  final int startDay;
  final int? expiresDay;

  String get id => '${type.code}|$a|$b';

  bool involves(String countryId) => a == countryId || b == countryId;

  String other(String countryId) => a == countryId ? b : a;

  bool isActiveOn(int day) => expiresDay == null || day < expiresDay!;

  Map<String, dynamic> toJson() => {
    'type': type.code,
    'a': a,
    'b': b,
    'startDay': startDay,
    'expiresDay': expiresDay,
  };

  factory Treaty.fromJson(Map<String, dynamic> json) {
    final type = TreatyType.fromCode(json['type']?.toString() ?? '');
    if (type == null) {
      throw const FormatException('Неизвестный тип договора');
    }
    final first = json['a']?.toString() ?? '';
    final second = json['b']?.toString() ?? '';
    if (first.isEmpty || second.isEmpty) {
      throw const FormatException('Договор без участников');
    }
    final a = first.compareTo(second) <= 0 ? first : second;
    final b = a == first ? second : first;
    final expires = json['expiresDay'];
    return Treaty(
      type: type,
      a: a,
      b: b,
      startDay: _asInt(json['startDay']),
      expiresDay: expires is num ? expires.toInt() : null,
    );
  }
}

enum AllianceType {
  trade('trade', 'Торговый союз'),
  military('military', 'Военный союз');

  const AllianceType(this.code, this.label);

  final String code;
  final String label;

  static AllianceType? fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

enum WarSide {
  attacker('attacker', 'Нападавшие'),
  defender('defender', 'Оборона');

  const WarSide(this.code, this.label);

  final String code;
  final String label;

  static WarSide? fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

enum AllianceRequestKind {
  invite('invite'),
  application('application'),
  warJoin('war_join');

  const AllianceRequestKind(this.code);

  final String code;

  static AllianceRequestKind? fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

class AllianceRequest {
  const AllianceRequest({
    required this.id,
    required this.countryId,
    required this.initiatorId,
    required this.kind,
    required this.createdDay,
    required this.expiresDay,
    this.votes = const {},
    this.warId = '',
    this.warSide,
  });

  final String id;
  final String countryId;
  final String initiatorId;
  final AllianceRequestKind kind;
  final int createdDay;
  final int expiresDay;

  /// Голоса участников союза. Отсутствие ключа — голос ещё не отдан.
  final Map<String, bool> votes;

  /// Для заявки на вступление в войну.
  final String warId;
  final WarSide? warSide;

  bool hasVote(String countryId) => votes.containsKey(countryId);

  AllianceRequest copyWith({Map<String, bool>? votes, int? expiresDay}) {
    return AllianceRequest(
      id: id,
      countryId: countryId,
      initiatorId: initiatorId,
      kind: kind,
      createdDay: createdDay,
      expiresDay: expiresDay ?? this.expiresDay,
      votes: votes ?? this.votes,
      warId: warId,
      warSide: warSide,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'countryId': countryId,
    'initiatorId': initiatorId,
    'kind': kind.code,
    'createdDay': createdDay,
    'expiresDay': expiresDay,
    'votes': votes,
    'warId': warId,
    'warSide': warSide?.code,
  };

  factory AllianceRequest.fromJson(Map<String, dynamic> json) {
    final kind = AllianceRequestKind.fromCode(json['kind']?.toString());
    final countryId = json['countryId']?.toString() ?? '';
    if (kind == null || countryId.isEmpty) {
      throw const FormatException('Некорректная заявка в союз');
    }
    final votes = <String, bool>{};
    final rawVotes = json['votes'];
    if (rawVotes is Map) {
      for (final entry in rawVotes.entries) {
        if (entry.value is bool) {
          votes[entry.key.toString()] = entry.value as bool;
        }
      }
    }
    return AllianceRequest(
      id: json['id']?.toString() ?? countryId,
      countryId: countryId,
      initiatorId: json['initiatorId']?.toString() ?? countryId,
      kind: kind,
      createdDay: _asInt(json['createdDay']),
      expiresDay: _asInt(json['expiresDay'], _asInt(json['createdDay']) + 14),
      votes: votes,
      warId: json['warId']?.toString() ?? '',
      warSide: WarSide.fromCode(json['warSide']?.toString()),
    );
  }
}

class Alliance {
  const Alliance({
    required this.id,
    required this.name,
    required this.type,
    required this.members,
    required this.founderId,
    required this.createdDay,
    this.colorSeed = 0,
    this.requests = const [],
    this.institution = '',
  });

  final String id;
  final String name;
  final AllianceType type;
  final List<String> members;
  final String founderId;
  final int createdDay;
  final int colorSeed;
  final List<AllianceRequest> requests;

  /// Код института/блока: NATO, EU, CSTO, GCC, ASEAN, MERCOSUR, AU.
  final String institution;

  bool involves(String countryId) => members.contains(countryId);

  AllianceRequest? requestFor(String countryId) {
    for (final request in requests) {
      if (request.countryId == countryId) return request;
    }
    return null;
  }

  Alliance copyWith({
    String? name,
    List<String>? members,
    String? founderId,
    List<AllianceRequest>? requests,
    String? institution,
  }) {
    return Alliance(
      id: id,
      name: name ?? this.name,
      type: type,
      members: members ?? this.members,
      founderId: founderId ?? this.founderId,
      createdDay: createdDay,
      colorSeed: colorSeed,
      requests: requests ?? this.requests,
      institution: institution ?? this.institution,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.code,
    'members': members,
    'founderId': founderId,
    'createdDay': createdDay,
    'colorSeed': colorSeed,
    'requests': [for (final request in requests) request.toJson()],
    'institution': institution,
  };

  factory Alliance.fromJson(Map<String, dynamic> json) {
    final type = AllianceType.fromCode(json['type']?.toString());
    final id = json['id']?.toString() ?? '';
    if (type == null || id.isEmpty) {
      throw const FormatException('Некорректный союз');
    }
    final members = <String>[];
    final rawMembers = json['members'];
    if (rawMembers is List) {
      for (final item in rawMembers) {
        final member = item.toString();
        if (member.isNotEmpty && !members.contains(member)) {
          members.add(member);
        }
      }
    }
    if (members.isEmpty) {
      throw const FormatException('Союз без участников');
    }
    final requests = <AllianceRequest>[];
    final rawRequests = json['requests'];
    if (rawRequests is List) {
      for (final item in rawRequests) {
        if (item is Map<String, dynamic>) {
          try {
            requests.add(AllianceRequest.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую заявку.
          }
        }
      }
    }
    return Alliance(
      id: id,
      name: json['name']?.toString() ?? id,
      type: type,
      members: members,
      founderId: json['founderId']?.toString() ?? members.first,
      createdDay: _asInt(json['createdDay']),
      colorSeed: _asInt(json['colorSeed']),
      requests: requests,
      institution: json['institution']?.toString() ?? '',
    );
  }
}

class Sanction {
  const Sanction({
    required this.senderId,
    required this.targetId,
    required this.startDay,
    required this.expiresDay,
    required this.severity,
  });

  final String senderId;
  final String targetId;
  final int startDay;
  final int expiresDay;

  /// 1–3: насколько сильно санкции бьют по экономике цели.
  final int severity;

  bool involves(String countryId) =>
      senderId == countryId || targetId == countryId;

  bool isActiveOn(int day) => day < expiresDay;

  Map<String, dynamic> toJson() => {
    'senderId': senderId,
    'targetId': targetId,
    'startDay': startDay,
    'expiresDay': expiresDay,
    'severity': severity,
  };

  factory Sanction.fromJson(Map<String, dynamic> json) {
    final senderId = json['senderId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (senderId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Санкции без участников');
    }
    return Sanction(
      senderId: senderId,
      targetId: targetId,
      startDay: _asInt(json['startDay']),
      expiresDay: _asInt(json['expiresDay']),
      severity: _asInt(json['severity'], 1).clamp(1, 3).toInt(),
    );
  }
}

/// Ресурсные сектора, по которым считается внешняя торговля и зависимость.
enum ResourceKind {
  energy('energy', 'Энергия'),
  food('food', 'Продовольствие'),
  metals('metals', 'Металлы'),
  technology('technology', 'Технологии');

  const ResourceKind(this.code, this.label);

  final String code;
  final String label;

  static ResourceKind? fromCode(String? code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}

/// Запрет на экспорт ресурсов из страны [senderId] в страну [targetId].
class Embargo {
  const Embargo({
    required this.senderId,
    required this.targetId,
    required this.startDay,
    required this.expiresDay,
    required this.resourceCodes,
  });

  final String senderId;
  final String targetId;
  final int startDay;
  final int expiresDay;

  /// Коды ресурсов. Пустой список означает все экспортируемые ресурсы.
  final List<String> resourceCodes;

  bool involves(String countryId) =>
      senderId == countryId || targetId == countryId;

  bool isActiveOn(int day) => day < expiresDay;

  bool covers(ResourceKind kind) =>
      resourceCodes.isEmpty || resourceCodes.contains(kind.code);

  List<ResourceKind> get resources {
    final result = <ResourceKind>[];
    for (final code in resourceCodes) {
      final kind = ResourceKind.fromCode(code);
      if (kind != null) result.add(kind);
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
    'senderId': senderId,
    'targetId': targetId,
    'startDay': startDay,
    'expiresDay': expiresDay,
    'resources': resourceCodes,
  };

  factory Embargo.fromJson(Map<String, dynamic> json) {
    final senderId = json['senderId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (senderId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Эмбарго без отправителя или цели');
    }
    final codes = <String>[];
    final rawResources = json['resources'];
    if (rawResources is List) {
      for (final item in rawResources) {
        final code = item?.toString() ?? '';
        if (ResourceKind.fromCode(code) != null) codes.add(code);
      }
    }
    return Embargo(
      senderId: senderId,
      targetId: targetId,
      startDay: _asInt(json['startDay']),
      expiresDay: _asInt(json['expiresDay']),
      resourceCodes: codes,
    );
  }
}

enum IntelOperationType {
  reconnaissance(
    'recon',
    'Разведка',
    'Раскрывает экономику и армию цели на 30 дней',
    0.75,
    0.0001,
    30,
    30,
  ),
  techTheft(
    'tech',
    'Кража технологий',
    'Повышает ваш технологический уровень',
    0.55,
    0.0005,
    90,
    0,
  ),
  sabotage(
    'sabotage',
    'Экономический саботаж',
    'Бьёт по казне и росту ВВП цели',
    0.45,
    0.001,
    60,
    90,
  ),
  destabilization(
    'destabilize',
    'Дестабилизация',
    'Снижает стабильность и повышает недовольство',
    0.40,
    0.001,
    60,
    30,
  );

  const IntelOperationType(
    this.code,
    this.label,
    this.description,
    this.baseChance,
    this.moneyShare,
    this.cooldownDays,
    this.effectDays,
  );

  final String code;
  final String label;
  final String description;

  /// Базовый шанс успеха до поправок на бюджет, технологии и контрразведку.
  final double baseChance;

  /// Доля ВВП, которую стоит операция.
  final double moneyShare;

  final int cooldownDays;
  final int effectDays;

  static IntelOperationType? fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class IntelMission {
  const IntelMission({
    required this.actorId,
    required this.targetId,
    required this.type,
    required this.day,
    required this.success,
    required this.exposed,
  });

  final String actorId;
  final String targetId;
  final IntelOperationType type;
  final int day;
  final bool success;

  /// Провал операции означает утечку: цель узнала об исполнителе.
  final bool exposed;

  bool involves(String countryId) =>
      actorId == countryId || targetId == countryId;

  Map<String, dynamic> toJson() => {
    'actorId': actorId,
    'targetId': targetId,
    'type': type.code,
    'day': day,
    'success': success,
    'exposed': exposed,
  };

  factory IntelMission.fromJson(Map<String, dynamic> json) {
    final type = IntelOperationType.fromCode(json['type']?.toString() ?? '');
    final actorId = json['actorId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (type == null || actorId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Некорректная запись разведки');
    }
    return IntelMission(
      actorId: actorId,
      targetId: targetId,
      type: type,
      day: _asInt(json['day']),
      success: json['success'] == true,
      exposed: json['exposed'] == true,
    );
  }
}

class IntelReveal {
  const IntelReveal({
    required this.actorId,
    required this.targetId,
    required this.startDay,
    required this.expiresDay,
  });

  final String actorId;
  final String targetId;
  final int startDay;
  final int expiresDay;

  bool isActiveOn(int day) => day < expiresDay;

  Map<String, dynamic> toJson() => {
    'actorId': actorId,
    'targetId': targetId,
    'startDay': startDay,
    'expiresDay': expiresDay,
  };

  factory IntelReveal.fromJson(Map<String, dynamic> json) {
    final actorId = json['actorId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (actorId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Разведданные без участников');
    }
    return IntelReveal(
      actorId: actorId,
      targetId: targetId,
      startDay: _asInt(json['startDay']),
      expiresDay: _asInt(json['expiresDay']),
    );
  }
}

enum IntelEffectType {
  sabotage('sabotage', 'Экономический саботаж'),
  destabilization('destabilize', 'Дестабилизация'),
  counterintelligence('counterintel', 'Контрразведка');

  const IntelEffectType(this.code, this.label);

  final String code;
  final String label;

  static IntelEffectType? fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class IntelEffect {
  const IntelEffect({
    required this.type,
    required this.actorId,
    required this.targetId,
    required this.startDay,
    required this.expiresDay,
    required this.magnitude,
  });

  final IntelEffectType type;
  final String actorId;
  final String targetId;
  final int startDay;
  final int expiresDay;

  /// Для саботажа — годовой штраф к росту ВВП,
  /// для дестабилизации — дневной штраф к стабильности.
  final double magnitude;

  bool isActiveOn(int day) => day < expiresDay;

  bool involves(String countryId) =>
      actorId == countryId || targetId == countryId;

  Map<String, dynamic> toJson() => {
    'type': type.code,
    'actorId': actorId,
    'targetId': targetId,
    'startDay': startDay,
    'expiresDay': expiresDay,
    'magnitude': magnitude,
  };

  factory IntelEffect.fromJson(Map<String, dynamic> json) {
    final type = IntelEffectType.fromCode(json['type']?.toString() ?? '');
    final actorId = json['actorId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (type == null || actorId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Некорректный эффект разведки');
    }
    return IntelEffect(
      type: type,
      actorId: actorId,
      targetId: targetId,
      startDay: _asInt(json['startDay']),
      expiresDay: _asInt(json['expiresDay']),
      magnitude: _asDouble(json['magnitude']),
    );
  }
}

enum PeaceOffer {
  whitePeace('white', 'Белый мир'),
  reparations('reparations', 'Репарации'),
  annexOccupied('annex', 'Аннексия оккупированного'),
  regionExchange('region_exchange', 'Обмен регионами'),
  prisonerExchange('prisoner_exchange', 'Обмен пленными'),
  demilitarization('demilitarization', 'Демилитаризация'),
  regimeChange('regime_change', 'Смена режима'),
  capitulate('capitulate', 'Капитуляция');

  const PeaceOffer(this.code, this.label);

  final String code;
  final String label;

  static PeaceOffer? fromCode(String code) {
    for (final offer in values) {
      if (offer.code == code) return offer;
    }
    return null;
  }
}

enum CasusBelliType {
  territorial('territorial', 'Территориальный спор'),
  historical('historical', 'Историческая претензия'),
  compatriots('compatriots', 'Защита соотечественников'),
  sanctions('sanctions', 'Ответ на санкции'),
  resources('resources', 'Спор за ресурсы'),
  security('security', 'Угроза безопасности'),
  border('border', 'Пограничный инцидент'),
  influence('influence', 'Борьба за влияние');

  const CasusBelliType(this.code, this.label);

  final String code;
  final String label;

  static CasusBelliType? fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

class CasusBelli {
  const CasusBelli(this.type, this.text);

  final CasusBelliType type;
  final String text;
}

/// Группа военнопленных, которую удерживает одна страна.
///
/// Пленные появляются из потерь проигравшей стороны и хранятся отдельно
/// от армии: они не участвуют в боях, но влияют на политику и обмен.
class PowCohort {
  const PowCohort({
    required this.id,
    required this.holderId,
    required this.originId,
    required this.count,
    this.officers = 0,
    this.condition = 70,
    required this.sinceDay,
  });

  final String id;

  /// Страна, которая держит пленных.
  final String holderId;

  /// Страна, из которой взяты пленные.
  final String originId;

  /// Численность в тысячах человек.
  final double count;

  /// Число офицеров среди пленных.
  final int officers;

  /// Условия содержания: 0–100.
  final double condition;

  /// День первого захвата этой группы.
  final int sinceDay;

  PowCohort copyWith({
    double? count,
    int? officers,
    double? condition,
    int? sinceDay,
  }) {
    return PowCohort(
      id: id,
      holderId: holderId,
      originId: originId,
      count: count ?? this.count,
      officers: officers ?? this.officers,
      condition: condition ?? this.condition,
      sinceDay: sinceDay ?? this.sinceDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'holderId': holderId,
    'originId': originId,
    'count': count,
    'officers': officers,
    'condition': condition,
    'sinceDay': sinceDay,
  };

  factory PowCohort.fromJson(Map<String, dynamic> json) {
    final holderId = json['holderId']?.toString() ?? '';
    final originId = json['originId']?.toString() ?? '';
    final count = math.max(0.0, _asDouble(json['count']));
    if (holderId.isEmpty || originId.isEmpty || count <= 0) {
      throw const FormatException('Некорректная группа пленных');
    }
    return PowCohort(
      id:
          json['id']?.toString() ??
          'pow|$holderId|$originId|${_asInt(json['sinceDay'])}',
      holderId: holderId,
      originId: originId,
      count: count,
      officers: math.max(0, _asInt(json['officers'])),
      condition: _asDouble(json['condition'], 70).clamp(0.0, 100.0),
      sinceDay: _asInt(json['sinceDay']),
    );
  }
}

/// Возврат бывших пленных в армию и людские ресурсы частями за 30 дней.
class PowReturn {
  const PowReturn({
    required this.id,
    required this.countryId,
    required this.armyPerDay,
    required this.manpowerPerDay,
    required this.daysLeft,
  });

  final String id;
  final String countryId;

  /// Тысяч солдат в день.
  final double armyPerDay;

  /// Миллионов людей в день.
  final double manpowerPerDay;
  final int daysLeft;

  PowReturn copyWith({int? daysLeft}) {
    return PowReturn(
      id: id,
      countryId: countryId,
      armyPerDay: armyPerDay,
      manpowerPerDay: manpowerPerDay,
      daysLeft: daysLeft ?? this.daysLeft,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'countryId': countryId,
    'armyPerDay': armyPerDay,
    'manpowerPerDay': manpowerPerDay,
    'daysLeft': daysLeft,
  };

  factory PowReturn.fromJson(Map<String, dynamic> json) {
    final countryId = json['countryId']?.toString() ?? '';
    if (countryId.isEmpty) {
      throw const FormatException('Некорректный возврат пленных');
    }
    return PowReturn(
      id: json['id']?.toString() ?? 'pow-return|$countryId',
      countryId: countryId,
      armyPerDay: math.max(0.0, _asDouble(json['armyPerDay'])),
      manpowerPerDay: math.max(0.0, _asDouble(json['manpowerPerDay'])),
      daysLeft: math.max(1, _asInt(json['daysLeft'], 1)),
    );
  }
}

/// Один бой в рамках войны: кто атаковал, чем закончилось и потери.
class WarBattle {
  const WarBattle({
    required this.day,
    required this.regionId,
    required this.regionName,
    required this.attackerId,
    required this.defenderId,
    required this.success,
    required this.attackerLoss,
    required this.defenderLoss,
    required this.attackerWasWarAttacker,
    this.attackerPrisonersTaken = 0,
    this.defenderPrisonersTaken = 0,
  });

  final int day;
  final String regionId;
  final String regionName;

  /// Страна, чьи войска шли в атаку.
  final String attackerId;

  /// Страна, контролировавшая регион до боя.
  final String defenderId;
  final bool success;

  /// Потери атакующей страны в тысячах солдат.
  final double attackerLoss;

  /// Потери обороняющейся страны в тысячах солдат.
  final double defenderLoss;

  /// Атаковала ли страна на стороне изначального нападавшего.
  final bool attackerWasWarAttacker;

  /// Сколько пленных взял атакующий, тыс. человек.
  final double attackerPrisonersTaken;

  /// Сколько пленных взял обороняющийся, тыс. человек.
  final double defenderPrisonersTaken;

  Map<String, dynamic> toJson() => {
    'day': day,
    'regionId': regionId,
    'regionName': regionName,
    'attackerId': attackerId,
    'defenderId': defenderId,
    'success': success,
    'attackerLoss': attackerLoss,
    'defenderLoss': defenderLoss,
    'attackerWasWarAttacker': attackerWasWarAttacker,
    'attackerPrisonersTaken': attackerPrisonersTaken,
    'defenderPrisonersTaken': defenderPrisonersTaken,
  };

  factory WarBattle.fromJson(Map<String, dynamic> json) {
    return WarBattle(
      day: _asInt(json['day']),
      regionId: json['regionId']?.toString() ?? '',
      regionName: json['regionName']?.toString() ?? '',
      attackerId: json['attackerId']?.toString() ?? '',
      defenderId: json['defenderId']?.toString() ?? '',
      success: json['success'] == true,
      attackerLoss: _asDouble(json['attackerLoss']),
      defenderLoss: _asDouble(json['defenderLoss']),
      attackerWasWarAttacker: json['attackerWasWarAttacker'] != false,
      attackerPrisonersTaken: math.max(
        0.0,
        _asDouble(json['attackerPrisonersTaken']),
      ),
      defenderPrisonersTaken: math.max(
        0.0,
        _asDouble(json['defenderPrisonersTaken']),
      ),
    );
  }
}

enum WarGoalType {
  territory('territory', 'Территориальные требования'),
  reparations('reparations', 'Репарации'),
  demilitarization('demilitarization', 'Демилитаризация'),
  regimeChange('regime_change', 'Смена режима');

  const WarGoalType(this.code, this.label);

  final String code;
  final String label;

  static WarGoalType? fromCode(String? code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class WarGoal {
  const WarGoal({
    required this.type,
    this.regionId = '',
    this.regionName = '',
    required this.text,
  });

  final WarGoalType type;
  final String regionId;
  final String regionName;
  final String text;

  Map<String, dynamic> toJson() => {
    'type': type.code,
    'regionId': regionId,
    'regionName': regionName,
    'text': text,
  };

  factory WarGoal.fromJson(Map<String, dynamic> json) {
    final type = WarGoalType.fromCode(json['type']?.toString());
    if (type == null) {
      throw const FormatException('Неизвестная цель войны');
    }
    return WarGoal(
      type: type,
      regionId: json['regionId']?.toString() ?? '',
      regionName: json['regionName']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
    );
  }
}

/// Приказ фронта. Игрок и ИИ используют одни и те же приказы.
enum FrontStance {
  attack('attack', 'Наступать'),
  defend('defend', 'Обороняться'),
  hold('hold', 'Держать'),
  withdraw('withdraw', 'Отойти');

  const FrontStance(this.code, this.label);

  final String code;
  final String label;

  static FrontStance fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return FrontStance.attack;
  }
}

/// Постоянный фронт: группа регионов с приказом и целью.
class Front {
  const Front({
    required this.id,
    required this.countryId,
    required this.name,
    required this.regionIds,
    this.warId = '',
    this.objectiveRegionId = '',
    this.stance = FrontStance.attack,
    this.share = 1.0,
    required this.createdDay,
    this.lastOperationDay = -1,
  });

  final String id;
  final String countryId;

  /// Война, к которой относится фронт; пусто — фронт на случай угрозы.
  final String warId;
  final String name;
  final List<String> regionIds;
  final String objectiveRegionId;
  final FrontStance stance;

  /// Доля армии страны, которую фронт должен держать в своих регионах.
  final double share;
  final int createdDay;
  final int lastOperationDay;

  bool get isActive => regionIds.isNotEmpty;

  Front copyWith({
    String? name,
    List<String>? regionIds,
    String? warId,
    String? objectiveRegionId,
    FrontStance? stance,
    double? share,
    int? lastOperationDay,
  }) {
    return Front(
      id: id,
      countryId: countryId,
      name: name ?? this.name,
      regionIds: regionIds ?? this.regionIds,
      warId: warId ?? this.warId,
      objectiveRegionId: objectiveRegionId ?? this.objectiveRegionId,
      stance: stance ?? this.stance,
      share: share ?? this.share,
      createdDay: createdDay,
      lastOperationDay: lastOperationDay ?? this.lastOperationDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'countryId': countryId,
    'warId': warId,
    'name': name,
    'regionIds': regionIds,
    'objectiveRegionId': objectiveRegionId,
    'stance': stance.code,
    'share': share,
    'createdDay': createdDay,
    'lastOperationDay': lastOperationDay,
  };

  factory Front.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final countryId = json['countryId']?.toString() ?? '';
    if (id.isEmpty || countryId.isEmpty) {
      throw const FormatException('Фронт без идентификатора или страны');
    }
    final rawRegions = json['regionIds'];
    return Front(
      id: id,
      countryId: countryId,
      warId: json['warId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Фронт',
      regionIds: rawRegions is List
          ? rawRegions.map((value) => value.toString()).toList(growable: false)
          : const [],
      objectiveRegionId: json['objectiveRegionId']?.toString() ?? '',
      stance: FrontStance.fromCode(json['stance']?.toString()),
      share: ((json['share'] as num?)?.toDouble() ?? 1.0)
          .clamp(0.05, 1.0)
          .toDouble(),
      createdDay: _asInt(json['createdDay']),
      lastOperationDay: _asInt(json['lastOperationDay'], -1),
    );
  }
}

/// Что можно обменять в сделке.
enum DealItemType {
  regionTransfer('region', 'Передача региона'),
  cash('cash', 'Деньги'),
  reparations('reparations', 'Репарации'),
  demilitarization('demilitarization', 'Демилитаризация'),
  regimeChange('regime', 'Смена режима'),
  prisonerExchange('pow_exchange', 'Обмен пленными'),
  prisonerRelease('pow_release', 'Освобождение пленных'),
  sanctionLift('sanction_lift', 'Снятие санкций'),
  sanctionImpose('sanction_impose', 'Введение санкций'),
  thirdSanctionImpose('third_sanction', 'Санкции против третьей страны'),
  thirdEmbargoImpose('third_embargo', 'Эмбарго против третьей страны'),
  thirdTreatyBreak('third_treaty_break', 'Разрыв договора с третьей страной'),
  thirdWarEnd('third_war_end', 'Завершение войны с третьей страной'),
  treaty('treaty', 'Договор'),
  ceasefire('ceasefire', 'Прекращение огня'),
  whitePeace('white_peace', 'Белый мир'),
  recognition('recognition', 'Признание');

  const DealItemType(this.code, this.label);

  final String code;
  final String label;

  static DealItemType fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return DealItemType.cash;
  }
}

class DealItem {
  const DealItem({
    required this.type,
    required this.fromId,
    required this.toId,
    this.regionId = '',
    this.amount = 0,
    this.treatyCode = '',
    this.thirdCountryId = '',
    this.count = 0,
    this.durationDays = 0,
  });

  final DealItemType type;
  final String fromId;
  final String toId;
  final String regionId;
  final double amount;
  final String treatyCode;

  /// Третья страна, против которой действует пункт сделки.
  final String thirdCountryId;

  /// Пленные, войска при демилитаризации или иной счётный ресурс, тыс.
  final double count;
  final int durationDays;

  Map<String, dynamic> toJson() => {
    'type': type.code,
    'fromId': fromId,
    'toId': toId,
    'regionId': regionId,
    'amount': amount,
    'treatyCode': treatyCode,
    'thirdCountryId': thirdCountryId,
    'count': count,
    'durationDays': durationDays,
  };

  factory DealItem.fromJson(Map<String, dynamic> json) => DealItem(
    type: DealItemType.fromCode(json['type']?.toString()),
    fromId: json['fromId']?.toString() ?? '',
    toId: json['toId']?.toString() ?? '',
    regionId: json['regionId']?.toString() ?? '',
    amount: _asDouble(json['amount']),
    treatyCode: json['treatyCode']?.toString() ?? '',
    thirdCountryId: json['thirdCountryId']?.toString() ?? '',
    count: _asDouble(json['count']),
    durationDays: _asInt(json['durationDays']),
  );
}

class Deal {
  const Deal({
    required this.id,
    required this.context,
    required this.items,
    required this.createdDay,
    this.warId = '',
  });

  final String id;
  final NegotiationContext context;
  final List<DealItem> items;
  final int createdDay;
  final String warId;

  Deal copyWith({List<DealItem>? items, int? createdDay}) => Deal(
    id: id,
    context: context,
    items: items ?? this.items,
    createdDay: createdDay ?? this.createdDay,
    warId: warId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'context': context.code,
    'items': [for (final item in items) item.toJson()],
    'createdDay': createdDay,
    'warId': warId,
  };

  factory Deal.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return Deal(
      id: json['id']?.toString() ?? 'deal',
      context: NegotiationContext.fromCode(json['context']?.toString()),
      items: raw is List
          ? [
              for (final item in raw)
                if (item is Map<String, dynamic>) DealItem.fromJson(item),
            ]
          : const [],
      createdDay: _asInt(json['createdDay']),
      warId: json['warId']?.toString() ?? '',
    );
  }
}

enum NegotiationContext {
  peace('peace', 'Мир'),
  treaty('treaty', 'Договор'),
  alliance('alliance', 'Союз'),
  ultimatum('ultimatum', 'Ультиматум'),
  pow('pow', 'Пленные'),
  sanctions('sanctions', 'Санкции');

  const NegotiationContext(this.code, this.label);

  final String code;
  final String label;

  static NegotiationContext fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return NegotiationContext.peace;
  }
}

enum NegotiationStatus {
  open('open'),
  accepted('accepted'),
  rejected('rejected'),
  expired('expired'),
  withdrawn('withdrawn');

  const NegotiationStatus(this.code);

  final String code;

  static NegotiationStatus fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return NegotiationStatus.open;
  }
}

class NegotiationSession {
  const NegotiationSession({
    required this.id,
    required this.context,
    required this.initiatorId,
    required this.responderId,
    required this.deal,
    required this.createdDay,
    required this.deadlineDay,
    this.warId = '',
    this.round = 1,
    this.maxRounds = 4,
    this.leverage = 1,
    this.style = 'balanced',
    this.redLines = const [],
    this.history = const [],
    this.status = NegotiationStatus.open,
    this.seed = 0,
    this.aiInitiated = false,
  });

  final String id;
  final NegotiationContext context;
  final String initiatorId;
  final String responderId;
  final Deal deal;
  final int createdDay;
  final int deadlineDay;
  final String warId;
  final int round;
  final int maxRounds;
  final double leverage;
  final String style;
  final List<String> redLines;
  final List<Deal> history;
  final NegotiationStatus status;
  final int seed;

  /// Переговоры начал ИИ: текущая сделка — его предложение, а не ход игрока.
  final bool aiInitiated;

  bool get isOpen => status == NegotiationStatus.open;

  NegotiationSession copyWith({
    Deal? deal,
    int? round,
    int? deadlineDay,
    double? leverage,
    String? style,
    List<String>? redLines,
    List<Deal>? history,
    NegotiationStatus? status,
  }) {
    return NegotiationSession(
      id: id,
      context: context,
      initiatorId: initiatorId,
      responderId: responderId,
      deal: deal ?? this.deal,
      createdDay: createdDay,
      deadlineDay: deadlineDay ?? this.deadlineDay,
      warId: warId,
      round: round ?? this.round,
      maxRounds: maxRounds,
      leverage: leverage ?? this.leverage,
      style: style ?? this.style,
      redLines: redLines ?? this.redLines,
      history: history ?? this.history,
      status: status ?? this.status,
      seed: seed,
      aiInitiated: aiInitiated,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'context': context.code,
    'initiatorId': initiatorId,
    'responderId': responderId,
    'deal': deal.toJson(),
    'createdDay': createdDay,
    'deadlineDay': deadlineDay,
    'warId': warId,
    'round': round,
    'maxRounds': maxRounds,
    'leverage': leverage,
    'style': style,
    'redLines': redLines,
    'history': [for (final item in history) item.toJson()],
    'status': status.code,
    'seed': seed,
    'aiInitiated': aiInitiated,
  };

  factory NegotiationSession.fromJson(Map<String, dynamic> json) {
    final rawDeal = json['deal'];
    final rawHistory = json['history'];
    return NegotiationSession(
      id: json['id']?.toString() ?? 'session',
      context: NegotiationContext.fromCode(json['context']?.toString()),
      initiatorId: json['initiatorId']?.toString() ?? '',
      responderId: json['responderId']?.toString() ?? '',
      deal: rawDeal is Map<String, dynamic>
          ? Deal.fromJson(rawDeal)
          : Deal(
              id: 'empty',
              context: NegotiationContext.peace,
              items: const [],
              createdDay: _asInt(json['createdDay']),
            ),
      createdDay: _asInt(json['createdDay']),
      deadlineDay: _asInt(json['deadlineDay']),
      warId: json['warId']?.toString() ?? '',
      round: _asInt(json['round'], 1).clamp(1, 20),
      maxRounds: _asInt(json['maxRounds'], 4).clamp(1, 20),
      leverage: _asDouble(json['leverage']).clamp(0.2, 3.0),
      style: json['style']?.toString() ?? 'balanced',
      redLines: (json['redLines'] is List)
          ? (json['redLines'] as List)
                .map((item) => item.toString())
                .toList(growable: false)
          : const [],
      history: rawHistory is List
          ? [
              for (final item in rawHistory)
                if (item is Map<String, dynamic>) Deal.fromJson(item),
            ]
          : const [],
      status: NegotiationStatus.fromCode(json['status']?.toString()),
      seed: _asInt(json['seed']),
      aiInitiated: json['aiInitiated'] == true,
    );
  }
}

/// Стадия внешнеполитического давления.
enum ForeignPostureStage {
  watch('watch', 'Наблюдение'),
  demand('demand', 'Требование'),
  ultimatum('ultimatum', 'Ультиматум'),
  sanctions('sanctions', 'Санкции'),
  pressure('pressure', 'Военное давление'),
  war('war', 'Война');

  const ForeignPostureStage(this.code, this.label);

  final String code;
  final String label;

  static ForeignPostureStage fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return ForeignPostureStage.watch;
  }
}

/// Публичный курс страны по отношению к другой стране.
class ForeignPolicyPosture {
  const ForeignPolicyPosture({
    required this.id,
    required this.countryId,
    required this.targetId,
    required this.stage,
    required this.goal,
    required this.createdDay,
    this.evidence = const [],
    this.confidence = 50,
    this.nextReviewDay = 0,
    this.lastActionDay = -1,
  });

  final String id;
  final String countryId;
  final String targetId;
  final ForeignPostureStage stage;
  final String goal;
  final List<String> evidence;
  final int confidence;
  final int createdDay;
  final int nextReviewDay;
  final int lastActionDay;

  ForeignPolicyPosture copyWith({
    ForeignPostureStage? stage,
    String? goal,
    List<String>? evidence,
    int? confidence,
    int? nextReviewDay,
    int? lastActionDay,
  }) {
    return ForeignPolicyPosture(
      id: id,
      countryId: countryId,
      targetId: targetId,
      stage: stage ?? this.stage,
      goal: goal ?? this.goal,
      evidence: evidence ?? this.evidence,
      confidence: confidence ?? this.confidence,
      createdDay: createdDay,
      nextReviewDay: nextReviewDay ?? this.nextReviewDay,
      lastActionDay: lastActionDay ?? this.lastActionDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'countryId': countryId,
    'targetId': targetId,
    'stage': stage.code,
    'goal': goal,
    'evidence': evidence,
    'confidence': confidence,
    'createdDay': createdDay,
    'nextReviewDay': nextReviewDay,
    'lastActionDay': lastActionDay,
  };

  factory ForeignPolicyPosture.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final countryId = json['countryId']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (id.isEmpty || countryId.isEmpty || targetId.isEmpty) {
      throw const FormatException('Некорректный внешнеполитический курс');
    }
    return ForeignPolicyPosture(
      id: id,
      countryId: countryId,
      targetId: targetId,
      stage: ForeignPostureStage.fromCode(json['stage']?.toString()),
      goal: json['goal']?.toString() ?? '',
      evidence: (json['evidence'] is List)
          ? (json['evidence'] as List)
                .map((item) => item.toString())
                .toList(growable: false)
          : const [],
      confidence: _asInt(json['confidence']).clamp(0, 100),
      createdDay: _asInt(json['createdDay']),
      nextReviewDay: _asInt(json['nextReviewDay']),
      lastActionDay: _asInt(json['lastActionDay'], -1),
    );
  }
}

enum InitiativeKind {
  demand('demand', 'Требование'),
  offer('offer', 'Предложение'),
  warning('warning', 'Предупреждение'),
  request('request', 'Просьба');

  const InitiativeKind(this.code, this.label);

  final String code;
  final String label;

  static InitiativeKind fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return InitiativeKind.demand;
  }
}

enum InitiativeStatus {
  open('open'),
  accepted('accepted'),
  refused('refused'),
  expired('expired'),
  countered('countered');

  const InitiativeStatus(this.code);

  final String code;

  static InitiativeStatus fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return InitiativeStatus.open;
  }
}

/// Инициатива ИИ игроку: требование, предложение, предупреждение или просьба.
class AiInitiative {
  const AiInitiative({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdDay,
    required this.deadlineDay,
    this.deal,
    this.postureId = '',
    this.status = InitiativeStatus.open,
  });

  final String id;
  final String fromId;
  final String toId;
  final InitiativeKind kind;
  final String title;
  final String body;
  final int createdDay;
  final int deadlineDay;
  final Deal? deal;
  final String postureId;
  final InitiativeStatus status;

  bool get isOpen => status == InitiativeStatus.open;

  AiInitiative copyWith({InitiativeStatus? status}) => AiInitiative(
    id: id,
    fromId: fromId,
    toId: toId,
    kind: kind,
    title: title,
    body: body,
    createdDay: createdDay,
    deadlineDay: deadlineDay,
    deal: deal,
    postureId: postureId,
    status: status ?? this.status,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fromId': fromId,
    'toId': toId,
    'kind': kind.code,
    'title': title,
    'body': body,
    'createdDay': createdDay,
    'deadlineDay': deadlineDay,
    'deal': deal?.toJson(),
    'postureId': postureId,
    'status': status.code,
  };

  factory AiInitiative.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final fromId = json['fromId']?.toString() ?? '';
    final toId = json['toId']?.toString() ?? '';
    if (id.isEmpty || fromId.isEmpty || toId.isEmpty) {
      throw const FormatException('Некорректная инициатива ИИ');
    }
    final rawDeal = json['deal'];
    return AiInitiative(
      id: id,
      fromId: fromId,
      toId: toId,
      kind: InitiativeKind.fromCode(json['kind']?.toString()),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      createdDay: _asInt(json['createdDay']),
      deadlineDay: _asInt(json['deadlineDay']),
      deal: rawDeal is Map<String, dynamic> ? Deal.fromJson(rawDeal) : null,
      postureId: json['postureId']?.toString() ?? '',
      status: InitiativeStatus.fromCode(json['status']?.toString()),
    );
  }
}

/// Временная коалиция против слишком сильной страны.
class Coalition {
  const Coalition({
    required this.id,
    required this.name,
    required this.leaderId,
    required this.members,
    required this.targetId,
    required this.createdDay,
    this.goal = 'contain',
    this.active = true,
  });

  final String id;
  final String name;
  final String leaderId;
  final List<String> members;
  final String targetId;
  final int createdDay;
  final String goal;
  final bool active;

  Coalition copyWith({List<String>? members, bool? active}) => Coalition(
    id: id,
    name: name,
    leaderId: leaderId,
    members: members ?? this.members,
    targetId: targetId,
    createdDay: createdDay,
    goal: goal,
    active: active ?? this.active,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'leaderId': leaderId,
    'members': members,
    'targetId': targetId,
    'createdDay': createdDay,
    'goal': goal,
    'active': active,
  };

  factory Coalition.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final targetId = json['targetId']?.toString() ?? '';
    if (id.isEmpty || targetId.isEmpty) {
      throw const FormatException('Некорректная коалиция');
    }
    return Coalition(
      id: id,
      name: json['name']?.toString() ?? 'Коалиция',
      leaderId: json['leaderId']?.toString() ?? '',
      members: (json['members'] is List)
          ? (json['members'] as List)
                .map((item) => item.toString())
                .toList(growable: false)
          : const [],
      targetId: targetId,
      createdDay: _asInt(json['createdDay']),
      goal: json['goal']?.toString() ?? 'contain',
      active: json['active'] != false,
    );
  }
}

/// Военный совет союзников: совместная цель и согласование мира.
class WarCouncil {
  const WarCouncil({
    required this.id,
    required this.warId,
    required this.leaderId,
    required this.members,
    required this.createdDay,
    this.goalType = WarGoalType.territory,
    this.goalRegionId = '',
    this.goalText = '',
    this.goalVotes = const {},
    this.peaceVotes = const {},
    this.goalApproved = false,
    this.lastVoteDay = -1,
  });

  final String id;
  final String warId;
  final String leaderId;
  final List<String> members;
  final int createdDay;
  final WarGoalType goalType;
  final String goalRegionId;
  final String goalText;
  final Map<String, bool> goalVotes;
  final Map<String, bool> peaceVotes;
  final bool goalApproved;
  final int lastVoteDay;

  WarCouncil copyWith({
    WarGoalType? goalType,
    String? goalRegionId,
    String? goalText,
    Map<String, bool>? goalVotes,
    Map<String, bool>? peaceVotes,
    bool? goalApproved,
    int? lastVoteDay,
    List<String>? members,
  }) {
    return WarCouncil(
      id: id,
      warId: warId,
      leaderId: leaderId,
      members: members ?? this.members,
      createdDay: createdDay,
      goalType: goalType ?? this.goalType,
      goalRegionId: goalRegionId ?? this.goalRegionId,
      goalText: goalText ?? this.goalText,
      goalVotes: goalVotes ?? this.goalVotes,
      peaceVotes: peaceVotes ?? this.peaceVotes,
      goalApproved: goalApproved ?? this.goalApproved,
      lastVoteDay: lastVoteDay ?? this.lastVoteDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'warId': warId,
    'leaderId': leaderId,
    'members': members,
    'createdDay': createdDay,
    'goalType': goalType.name,
    'goalRegionId': goalRegionId,
    'goalText': goalText,
    'goalVotes': goalVotes,
    'peaceVotes': peaceVotes,
    'goalApproved': goalApproved,
    'lastVoteDay': lastVoteDay,
  };

  factory WarCouncil.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final warId = json['warId']?.toString() ?? '';
    if (id.isEmpty || warId.isEmpty) {
      throw const FormatException('Некорректный военный совет');
    }
    Map<String, bool> readVotes(dynamic value) {
      final result = <String, bool>{};
      if (value is Map) {
        for (final entry in value.entries) {
          if (entry.value is bool) {
            result[entry.key.toString()] = entry.value as bool;
          }
        }
      }
      return result;
    }

    return WarCouncil(
      id: id,
      warId: warId,
      leaderId: json['leaderId']?.toString() ?? '',
      members: (json['members'] is List)
          ? (json['members'] as List)
                .map((item) => item.toString())
                .toList(growable: false)
          : const [],
      createdDay: _asInt(json['createdDay']),
      goalType: WarGoalType.values.firstWhere(
        (value) => value.name == json['goalType']?.toString(),
        orElse: () => WarGoalType.territory,
      ),
      goalRegionId: json['goalRegionId']?.toString() ?? '',
      goalText: json['goalText']?.toString() ?? '',
      goalVotes: readVotes(json['goalVotes']),
      peaceVotes: readVotes(json['peaceVotes']),
      goalApproved: json['goalApproved'] == true,
      lastVoteDay: _asInt(json['lastVoteDay'], -1),
    );
  }
}

class War {
  const War({
    required this.id,
    required this.attackerId,
    required this.defenderId,
    required this.startDay,
    this.attackerAllies = const [],
    this.defenderAllies = const [],
    this.attackerVictories = 0,
    this.defenderVictories = 0,
    this.lastBattleDay = -1,
    this.lastPeaceOfferDay = -1,
    this.fullOccupationSince,
    this.attackerLosses = 0,
    this.defenderLosses = 0,
    this.attackerCaptures = 0,
    this.defenderCaptures = 0,
    this.attackerPrisonersTaken = 0,
    this.defenderPrisonersTaken = 0,
    this.battles = const [],
    this.defenderAllianceId = '',
    this.casusBelliCode = '',
    this.casusBelliText = '',
    this.goal,
    this.condemnedBy = const [],
    this.defenderCondemnedBy = const [],
    this.lastCeasefireDemandDay = -1,
    this.lastMediationDay = -1,
    this.lastPowExchangeDay = -1,
  });

  factory War.start({
    required String attackerId,
    required String defenderId,
    required int startDay,
    String defenderAllianceId = '',
    String casusBelliCode = '',
    String casusBelliText = '',
    WarGoal? goal,
  }) {
    return War(
      id: '$attackerId|$defenderId|$startDay',
      attackerId: attackerId,
      defenderId: defenderId,
      startDay: startDay,
      defenderAllianceId: defenderAllianceId,
      casusBelliCode: casusBelliCode,
      casusBelliText: casusBelliText,
      goal: goal,
    );
  }

  final String id;
  final String attackerId;
  final String defenderId;
  final int startDay;
  final List<String> attackerAllies;
  final List<String> defenderAllies;
  final int attackerVictories;
  final int defenderVictories;

  /// День последнего боя; не больше одного боя за день на войну.
  final int lastBattleDay;

  /// День последнего предложения мира от ИИ.
  final int lastPeaceOfferDay;

  /// День, с которого защитник полностью оккупирован; null — не оккупирован.
  final int? fullOccupationSince;

  /// Суммарные потери нападающей стороны в тысячах солдат.
  final double attackerLosses;

  /// Суммарные потери обороняющейся стороны в тысячах солдат.
  final double defenderLosses;

  /// Сколько регионов заняла нападающая сторона.
  final int attackerCaptures;

  /// Сколько регионов заняла обороняющаяся сторона.
  final int defenderCaptures;

  /// Сколько пленных взяла нападающая сторона, тыс. человек.
  final double attackerPrisonersTaken;

  /// Сколько пленных взяла обороняющаяся сторона, тыс. человек.
  final double defenderPrisonersTaken;

  /// Последние бои, новые сверху.
  final List<WarBattle> battles;

  /// Военный союз, который вступился за защитника; пусто — без союза.
  final String defenderAllianceId;

  /// Причина войны, сохранённая на момент объявления.
  final String casusBelliCode;
  final String casusBelliText;

  /// Цель войны, которую преследует нападавший.
  final WarGoal? goal;

  /// Страны, публично осудившие нападавшую сторону.
  final List<String> condemnedBy;

  /// Страны, публично осудившие обороняющуюся сторону.
  final List<String> defenderCondemnedBy;

  /// День последнего требования прекратить огонь; −1 — требований не было.
  final int lastCeasefireDemandDay;

  /// День последнего мирного плана от посредника; −1 — планов не было.
  final int lastMediationDay;

  /// День последнего предложения обмена пленными; −1 — не предлагали.
  final int lastPowExchangeDay;

  CasusBelliType? get casusBelliType => CasusBelliType.fromCode(casusBelliCode);

  int get totalBattles => attackerVictories + defenderVictories;

  int get totalCaptures => attackerCaptures + defenderCaptures;

  double get totalPrisonersTaken =>
      attackerPrisonersTaken + defenderPrisonersTaken;

  List<String> get attackerSide => [attackerId, ...attackerAllies];
  List<String> get defenderSide => [defenderId, ...defenderAllies];

  bool involves(String countryId) =>
      isAttackerSide(countryId) || isDefenderSide(countryId);

  bool isAttackerSide(String countryId) =>
      attackerId == countryId || attackerAllies.contains(countryId);

  bool isDefenderSide(String countryId) =>
      defenderId == countryId || defenderAllies.contains(countryId);

  String leaderOf(String countryId) {
    if (isAttackerSide(countryId)) return attackerId;
    if (isDefenderSide(countryId)) return defenderId;
    return '';
  }

  String opponentLeaderOf(String countryId) {
    if (isAttackerSide(countryId)) return defenderId;
    if (isDefenderSide(countryId)) return attackerId;
    return '';
  }

  List<String> sideOf(String countryId) {
    if (isAttackerSide(countryId)) return attackerSide;
    if (isDefenderSide(countryId)) return defenderSide;
    return const [];
  }

  List<String> alliesOf(String countryId) {
    if (isAttackerSide(countryId)) return attackerAllies;
    if (isDefenderSide(countryId)) return defenderAllies;
    return const [];
  }

  War copyWith({
    List<String>? attackerAllies,
    List<String>? defenderAllies,
    int? attackerVictories,
    int? defenderVictories,
    int? lastBattleDay,
    int? lastPeaceOfferDay,
    int? fullOccupationSince,
    bool clearFullOccupation = false,
    double? attackerLosses,
    double? defenderLosses,
    int? attackerCaptures,
    int? defenderCaptures,
    double? attackerPrisonersTaken,
    double? defenderPrisonersTaken,
    List<WarBattle>? battles,
    String? defenderAllianceId,
    String? casusBelliCode,
    String? casusBelliText,
    WarGoal? goal,
    List<String>? condemnedBy,
    List<String>? defenderCondemnedBy,
    int? lastCeasefireDemandDay,
    int? lastMediationDay,
    int? lastPowExchangeDay,
  }) {
    return War(
      id: id,
      attackerId: attackerId,
      defenderId: defenderId,
      startDay: startDay,
      attackerAllies: attackerAllies ?? this.attackerAllies,
      defenderAllies: defenderAllies ?? this.defenderAllies,
      attackerVictories: attackerVictories ?? this.attackerVictories,
      defenderVictories: defenderVictories ?? this.defenderVictories,
      lastBattleDay: lastBattleDay ?? this.lastBattleDay,
      lastPeaceOfferDay: lastPeaceOfferDay ?? this.lastPeaceOfferDay,
      fullOccupationSince: clearFullOccupation
          ? null
          : fullOccupationSince ?? this.fullOccupationSince,
      attackerLosses: attackerLosses ?? this.attackerLosses,
      defenderLosses: defenderLosses ?? this.defenderLosses,
      attackerCaptures: attackerCaptures ?? this.attackerCaptures,
      defenderCaptures: defenderCaptures ?? this.defenderCaptures,
      attackerPrisonersTaken:
          attackerPrisonersTaken ?? this.attackerPrisonersTaken,
      defenderPrisonersTaken:
          defenderPrisonersTaken ?? this.defenderPrisonersTaken,
      battles: battles ?? this.battles,
      defenderAllianceId: defenderAllianceId ?? this.defenderAllianceId,
      casusBelliCode: casusBelliCode ?? this.casusBelliCode,
      casusBelliText: casusBelliText ?? this.casusBelliText,
      goal: goal ?? this.goal,
      condemnedBy: condemnedBy ?? this.condemnedBy,
      defenderCondemnedBy: defenderCondemnedBy ?? this.defenderCondemnedBy,
      lastCeasefireDemandDay:
          lastCeasefireDemandDay ?? this.lastCeasefireDemandDay,
      lastMediationDay: lastMediationDay ?? this.lastMediationDay,
      lastPowExchangeDay: lastPowExchangeDay ?? this.lastPowExchangeDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'attackerId': attackerId,
    'defenderId': defenderId,
    'startDay': startDay,
    'attackerAllies': attackerAllies,
    'defenderAllies': defenderAllies,
    'attackerVictories': attackerVictories,
    'defenderVictories': defenderVictories,
    'lastBattleDay': lastBattleDay,
    'lastPeaceOfferDay': lastPeaceOfferDay,
    'fullOccupationSince': fullOccupationSince,
    'attackerLosses': attackerLosses,
    'defenderLosses': defenderLosses,
    'attackerCaptures': attackerCaptures,
    'defenderCaptures': defenderCaptures,
    'attackerPrisonersTaken': attackerPrisonersTaken,
    'defenderPrisonersTaken': defenderPrisonersTaken,
    'battles': [for (final battle in battles) battle.toJson()],
    'defenderAllianceId': defenderAllianceId,
    'casusBelliCode': casusBelliCode,
    'casusBelliText': casusBelliText,
    'goal': goal?.toJson(),
    'condemnedBy': condemnedBy,
    'defenderCondemnedBy': defenderCondemnedBy,
    'lastCeasefireDemandDay': lastCeasefireDemandDay,
    'lastMediationDay': lastMediationDay,
    'lastPowExchangeDay': lastPowExchangeDay,
  };

  factory War.fromJson(Map<String, dynamic> json) {
    final attackerId = json['attackerId']?.toString() ?? '';
    final defenderId = json['defenderId']?.toString() ?? '';
    if (attackerId.isEmpty || defenderId.isEmpty) {
      throw const FormatException('Война без участников');
    }
    List<String> allies(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.map((value) => value.toString()).toList(growable: false);
    }

    final battles = <WarBattle>[];
    final rawBattles = json['battles'];
    if (rawBattles is List) {
      for (final item in rawBattles) {
        if (item is Map<String, dynamic>) {
          battles.add(WarBattle.fromJson(item));
        }
      }
    }

    WarGoal? goal;
    final rawGoal = json['goal'];
    if (rawGoal is Map<String, dynamic>) {
      try {
        goal = WarGoal.fromJson(rawGoal);
      } on FormatException {
        // Пропускаем повреждённую цель войны.
      }
    }
    final startDay = _asInt(json['startDay']);
    return War(
      id: json['id']?.toString() ?? '$attackerId|$defenderId|$startDay',
      attackerId: attackerId,
      defenderId: defenderId,
      startDay: startDay,
      attackerAllies: allies('attackerAllies'),
      defenderAllies: allies('defenderAllies'),
      attackerVictories: _asInt(json['attackerVictories']),
      defenderVictories: _asInt(json['defenderVictories']),
      lastBattleDay: _asInt(json['lastBattleDay'], -1),
      lastPeaceOfferDay: _asInt(json['lastPeaceOfferDay'], -1),
      fullOccupationSince: json['fullOccupationSince'] is num
          ? (json['fullOccupationSince'] as num).toInt()
          : null,
      attackerLosses: _asDouble(json['attackerLosses']),
      defenderLosses: _asDouble(json['defenderLosses']),
      attackerCaptures: _asInt(json['attackerCaptures']),
      defenderCaptures: _asInt(json['defenderCaptures']),
      attackerPrisonersTaken: math.max(
        0.0,
        _asDouble(json['attackerPrisonersTaken']),
      ),
      defenderPrisonersTaken: math.max(
        0.0,
        _asDouble(json['defenderPrisonersTaken']),
      ),
      battles: battles,
      defenderAllianceId: json['defenderAllianceId']?.toString() ?? '',
      casusBelliCode: json['casusBelliCode']?.toString() ?? '',
      casusBelliText: json['casusBelliText']?.toString() ?? '',
      goal: goal,
      condemnedBy: allies('condemnedBy'),
      defenderCondemnedBy: allies('defenderCondemnedBy'),
      lastCeasefireDemandDay: _asInt(json['lastCeasefireDemandDay'], -1),
      lastMediationDay: _asInt(json['lastMediationDay'], -1),
      lastPowExchangeDay: _asInt(json['lastPowExchangeDay'], -1),
    );
  }
}

class PendingEvent {
  const PendingEvent({
    required this.eventId,
    required this.day,
    this.targetCountryId = '',
    this.chainId,
    this.stageIndex,
  });

  final String eventId;
  final int day;
  final String targetCountryId;

  /// Если событие является этапом цепочки.
  final String? chainId;
  final int? stageIndex;

  Map<String, dynamic> toJson() => {
    'eventId': eventId,
    'day': day,
    'targetCountryId': targetCountryId,
    'chainId': chainId,
    'stageIndex': stageIndex,
  };

  factory PendingEvent.fromJson(Map<String, dynamic> json) {
    final eventId = json['eventId']?.toString() ?? '';
    if (eventId.isEmpty) {
      throw const FormatException('Событие без идентификатора');
    }
    return PendingEvent(
      eventId: eventId,
      day: _asInt(json['day']),
      targetCountryId: json['targetCountryId']?.toString() ?? '',
      chainId: json['chainId']?.toString(),
      stageIndex: json['stageIndex'] is num
          ? (json['stageIndex'] as num).toInt()
          : null,
    );
  }
}

/// Активная цепочка событий страны.
class EventChainState {
  const EventChainState({
    required this.chainId,
    required this.countryId,
    required this.stageIndex,
    required this.startedDay,
    required this.nextDay,
    this.targetCountryId = '',
    this.flags = const [],
  });

  final String chainId;
  final String countryId;
  final int stageIndex;
  final int startedDay;
  final int nextDay;
  final String targetCountryId;
  final List<String> flags;

  EventChainState copyWith({
    int? stageIndex,
    int? nextDay,
    String? targetCountryId,
    List<String>? flags,
  }) {
    return EventChainState(
      chainId: chainId,
      countryId: countryId,
      stageIndex: stageIndex ?? this.stageIndex,
      startedDay: startedDay,
      nextDay: nextDay ?? this.nextDay,
      targetCountryId: targetCountryId ?? this.targetCountryId,
      flags: flags ?? this.flags,
    );
  }

  Map<String, dynamic> toJson() => {
    'chainId': chainId,
    'countryId': countryId,
    'stageIndex': stageIndex,
    'startedDay': startedDay,
    'nextDay': nextDay,
    'targetCountryId': targetCountryId,
    'flags': flags,
  };

  factory EventChainState.fromJson(Map<String, dynamic> json) {
    final chainId = json['chainId']?.toString() ?? '';
    final countryId = json['countryId']?.toString() ?? '';
    if (chainId.isEmpty || countryId.isEmpty) {
      throw const FormatException('Цепочка событий без страны или id');
    }
    final flags = <String>[];
    final rawFlags = json['flags'];
    if (rawFlags is List) {
      for (final item in rawFlags) {
        flags.add(item.toString());
      }
    }
    return EventChainState(
      chainId: chainId,
      countryId: countryId,
      stageIndex: _asInt(json['stageIndex']),
      startedDay: _asInt(json['startedDay']),
      nextDay: _asInt(json['nextDay']),
      targetCountryId: json['targetCountryId']?.toString() ?? '',
      flags: flags,
    );
  }
}

/// Кто предложил мир и на каких условиях.
enum PeaceProposalKind {
  aiOffer('ai_offer', 'Предложение противника'),
  ceasefireCounter('ceasefire_counter', 'Условие прекращения огня'),
  mediatorPlan('mediator_plan', 'Мирный план посредника');

  const PeaceProposalKind(this.code, this.label);

  final String code;
  final String label;

  static PeaceProposalKind fromCode(String? code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return PeaceProposalKind.aiOffer;
  }
}

class PendingPeace {
  const PendingPeace({
    required this.warId,
    required this.fromCountryId,
    required this.day,
    required this.offer,
    this.kind = PeaceProposalKind.aiOffer,
    this.cededRegionIds = const [],
    this.cededToId = '',
    this.mediatorId = '',
    this.sweetener = '',
    this.text = '',
    this.affectedCountryId = '',
    this.powFromEnemy = 0,
    this.powFromUs = 0,
    this.round = 1,
    this.maxRounds = 3,
  });

  final String warId;

  /// Страна, с которой заключается мир: лидер противоположной стороны.
  final String fromCountryId;
  final int day;
  final PeaceOffer offer;
  final PeaceProposalKind kind;

  /// Регионы, которые меняют владельца при принятии предложения.
  final List<String> cededRegionIds;

  /// Кому отходят указанные регионы; пусто — передачи нет.
  final String cededToId;

  /// Посредник, предложивший план; пусто — без посредника.
  final String mediatorId;

  /// Бонус от посредника: `trade`, `aid`, `sanctions` или пусто.
  final String sweetener;

  /// Текст условий для диалога.
  final String text;

  /// Кто исполняет условие: демилитаризация, режим или репарации.
  final String affectedCountryId;

  /// Сколько наших пленных противник возвращает при обмене.
  final double powFromEnemy;

  /// Сколько пленных противника мы возвращаем при обмене.
  final double powFromUs;

  /// Текущий раунд переговоров.
  final int round;
  final int maxRounds;

  bool get hasTerritories => cededRegionIds.isNotEmpty && cededToId.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'warId': warId,
    'fromCountryId': fromCountryId,
    'day': day,
    'offer': offer.code,
    'kind': kind.code,
    'cededRegionIds': cededRegionIds,
    'cededToId': cededToId,
    'mediatorId': mediatorId,
    'sweetener': sweetener,
    'text': text,
    'affectedCountryId': affectedCountryId,
    'powFromEnemy': powFromEnemy,
    'powFromUs': powFromUs,
    'round': round,
    'maxRounds': maxRounds,
  };

  factory PendingPeace.fromJson(Map<String, dynamic> json) {
    final warId = json['warId']?.toString() ?? '';
    final fromCountryId = json['fromCountryId']?.toString() ?? '';
    final offer = PeaceOffer.fromCode(json['offer']?.toString() ?? '');
    if (warId.isEmpty || fromCountryId.isEmpty || offer == null) {
      throw const FormatException('Некорректное предложение мира');
    }
    final rawRegions = json['cededRegionIds'];
    return PendingPeace(
      warId: warId,
      fromCountryId: fromCountryId,
      day: _asInt(json['day']),
      offer: offer,
      kind: PeaceProposalKind.fromCode(json['kind']?.toString()),
      cededRegionIds: rawRegions is List
          ? rawRegions.map((value) => value.toString()).toList(growable: false)
          : const [],
      cededToId: json['cededToId']?.toString() ?? '',
      mediatorId: json['mediatorId']?.toString() ?? '',
      sweetener: json['sweetener']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      affectedCountryId: json['affectedCountryId']?.toString() ?? '',
      powFromEnemy: _asDouble(json['powFromEnemy']),
      powFromUs: _asDouble(json['powFromUs']),
      round: _asInt(json['round'], 1).clamp(1, 10),
      maxRounds: _asInt(json['maxRounds'], 3).clamp(1, 10),
    );
  }
}

/// Вид входящего официального письма, требующего ответа игрока.
enum NoteKind {
  troopWarning('troop_warning', 'Предупреждение о войсках у границы'),
  treatyOffer('treaty_offer', 'Предложение договора'),
  allianceOffer('alliance_offer', 'Предложение союза');

  const NoteKind(this.code, this.label);

  final String code;
  final String label;

  static NoteKind? fromCode(String? code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}

/// Официальное письмо от ИИ, которое ждёт ответа игрока.
class PendingNote {
  const PendingNote({
    required this.id,
    required this.kind,
    required this.fromCountryId,
    required this.day,
    this.troopsAtBorder = 0,
    this.opposingTroops = 0,
    this.level = 0,
    this.warId = '',
    this.text = '',
    this.treatyCode = '',
    this.aidShare = 0,
    this.liftSanctions = false,
  });

  final String id;
  final NoteKind kind;
  final String fromCountryId;
  final int day;

  /// Войска игрока у границы отправителя, тыс.
  final double troopsAtBorder;

  /// Войска отправителя на том же участке, тыс.
  final double opposingTroops;

  /// Уровень напряжённости 0–100.
  final int level;

  /// Война, к которой относится письмо; пусто — письмо не о войне.
  final String warId;
  final String text;

  /// Тип договора для входящего предложения.
  final String treatyCode;

  /// Доля ВВП игрока, которую ИИ просит как условие сделки.
  final double aidShare;

  /// ИИ просит снять санкции как условие сделки.
  final bool liftSanctions;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.code,
    'fromCountryId': fromCountryId,
    'day': day,
    'troopsAtBorder': troopsAtBorder,
    'opposingTroops': opposingTroops,
    'level': level,
    'warId': warId,
    'text': text,
    'treatyCode': treatyCode,
    'aidShare': aidShare,
    'liftSanctions': liftSanctions,
  };

  factory PendingNote.fromJson(Map<String, dynamic> json) {
    final kind = NoteKind.fromCode(json['kind']?.toString());
    final fromCountryId = json['fromCountryId']?.toString() ?? '';
    if (kind == null || fromCountryId.isEmpty) {
      throw const FormatException('Некорректное письмо');
    }
    final day = _asInt(json['day']);
    return PendingNote(
      id: json['id']?.toString() ?? '$fromCountryId|$day',
      kind: kind,
      fromCountryId: fromCountryId,
      day: day,
      troopsAtBorder: _asDouble(json['troopsAtBorder']),
      opposingTroops: _asDouble(json['opposingTroops']),
      level: _asInt(json['level']),
      warId: json['warId']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      treatyCode: json['treatyCode']?.toString() ?? '',
      aidShare: _asDouble(json['aidShare']).clamp(0.0, 0.05),
      liftSanctions: json['liftSanctions'] == true,
    );
  }
}

/// Важность записи журнала решений.
///
/// Стратегические записи (война, мир, союз, санкции, ультиматум) не должны
/// вытесняться бытовыми — укреплениями, помощью и событиями. Именно по ним
/// игрок понимает курс страны.
enum DecisionImportance {
  routine('routine', 0),
  normal('normal', 1),
  strategic('strategic', 2);

  const DecisionImportance(this.code, this.weight);

  final String code;
  final int weight;

  static DecisionImportance fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return DecisionImportance.normal;
  }
}

/// Один фактор, которым ИИ объясняет своё решение.
class AiDecisionFactor {
  const AiDecisionFactor(this.label, this.weight);

  final String label;
  final int weight;

  Map<String, dynamic> toJson() => {'label': label, 'weight': weight};

  factory AiDecisionFactor.fromJson(Map<String, dynamic> json) {
    return AiDecisionFactor(
      json['label']?.toString() ?? '',
      _asInt(json['weight']),
    );
  }
}

/// Запись в журнале решений ИИ.
///
/// Журнал нужен не для отладки, а для игрока: он показывает, почему страна
/// поступила так, а не иначе. Записи ограничены по количеству и хранятся в
/// сейве, чтобы причина решения не исчезала на следующий день.
class AiDecisionRecord {
  const AiDecisionRecord({
    required this.day,
    required this.countryId,
    required this.action,
    required this.summary,
    this.targetId = '',
    this.factors = const [],
    this.importance = DecisionImportance.normal,
  });

  final int day;
  final String countryId;

  /// Короткий код действия: война, мир, договор, разведка, союз и т.п.
  final String action;
  final String targetId;
  final String summary;
  final List<AiDecisionFactor> factors;

  /// Насколько запись важна для понимания курса страны.
  final DecisionImportance importance;

  bool get isStrategic => importance == DecisionImportance.strategic;

  Map<String, dynamic> toJson() => {
    'day': day,
    'countryId': countryId,
    'action': action,
    'targetId': targetId,
    'summary': summary,
    'factors': [for (final factor in factors) factor.toJson()],
    'importance': importance.code,
  };

  factory AiDecisionRecord.fromJson(Map<String, dynamic> json) {
    final rawFactors = json['factors'];
    final factors = <AiDecisionFactor>[];
    if (rawFactors is List) {
      for (final item in rawFactors) {
        if (item is Map<String, dynamic>) {
          factors.add(AiDecisionFactor.fromJson(item));
        }
      }
    }
    return AiDecisionRecord(
      day: _asInt(json['day']),
      countryId: json['countryId']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      targetId: json['targetId']?.toString() ?? '',
      summary: json['summary']?.toString() ?? '',
      factors: factors,
      importance: DecisionImportance.fromCode(json['importance']?.toString()),
    );
  }
}

/// Как войска идут к цели: по суше, морем или через союзника.
enum ArmyMoveMode {
  land('land', 'Сухопутный марш'),
  naval('naval', 'Морская высадка'),
  expedition('expedition', 'Экспедиция');

  const ArmyMoveMode(this.code, this.label);

  final String code;
  final String label;

  static ArmyMoveMode fromCode(String? code) {
    for (final mode in values) {
      if (mode.code == code) return mode;
    }
    return ArmyMoveMode.land;
  }
}

/// Колонна войск, которая уже вышла из источника, но ещё не прибыла.
///
/// Это не «приказ» и не «гарнизон»: войска в пути уже списаны из источника,
/// не считаются резервом и не могут участвовать в бою до прибытия.
class ArmyMovement {
  const ArmyMovement({
    required this.id,
    required this.countryId,
    required this.troops,
    required this.originRegionId,
    required this.destinationRegionId,
    required this.path,
    this.pathIndex = 0,
    this.legProgress = 0,
    this.speed = 1,
    this.mode = ArmyMoveMode.land,
    required this.startDay,
    required this.arrivalDay,
    this.warId = '',
    this.attackOnArrival = false,
    this.fromReserve = false,
    this.toReserve = false,
    this.retreating = false,
  });

  final String id;
  final String countryId;

  /// Сколько тысяч солдат идёт в колонне.
  final double troops;

  final String originRegionId;
  final String destinationRegionId;

  /// Полный маршрут: [источник, ..., цель].
  final List<String> path;

  /// Индекс текущего отрезка маршрута.
  final int pathIndex;

  /// Прогресс внутри текущего отрезка: 0..1.
  final double legProgress;

  /// Скорость в регионах за день. Для суши обычно 1.
  final double speed;

  final ArmyMoveMode mode;
  final int startDay;

  /// Оценка дня прибытия на момент создания приказа.
  final int arrivalDay;

  /// Война, к которой относится высадка/атака; пусто для обычного марша.
  final String warId;

  /// По прибытии разрешить бой за целевой регион.
  final bool attackOnArrival;

  /// Колонна вышла из резерва, а не из гарнизона.
  final bool fromReserve;

  /// Колонна возвращается в резерв: по прибытии растворяется в нём,
  /// а не входит в гарнизон.
  final bool toReserve;

  /// Колонна отступает и может стартовать с чужой территории.
  ///
  /// Обычный марш обязан идти только по своим регионам. Отступающая
  /// колонна уже стоит на потерянной земле или на вражеском берегу,
  /// поэтому первый отрезок пути может начинаться вне контроля страны.
  final bool retreating;

  bool get isComplete => path.isEmpty || pathIndex >= path.length - 1;

  String get currentRegionId => path.isEmpty
      ? originRegionId
      : path[pathIndex.clamp(0, path.length - 1).toInt()];

  String? get nextRegionId {
    if (isComplete) return null;
    return path[pathIndex + 1];
  }

  /// Сколько ещё дней идти. Округляется вверх, минимум 1 для незавершённой.
  int get remainingDays {
    if (isComplete) return 0;
    final remainingLegs =
        (path.length - 1 - pathIndex).toDouble() - legProgress;
    if (remainingLegs <= 0) return 0;
    final remaining = remainingLegs / speed;
    return remaining.ceil();
  }

  /// Полная длительность марша в днях на момент создания.
  int get totalDays {
    if (path.length <= 1) return 0;
    return ((path.length - 1) / speed).ceil();
  }

  /// Прогресс маршрута: 0 — источник, 1 — цель.
  ///
  /// Нужен карте, чтобы шлем ехал по прямой пропорционально пути.
  double get progressFraction {
    final legs = path.length - 1;
    if (legs <= 0) return 1;
    final traveled = pathIndex + legProgress;
    return (traveled / legs).clamp(0.0, 1.0).toDouble();
  }

  ArmyMovement copyWith({
    double? troops,
    List<String>? path,
    int? pathIndex,
    double? legProgress,
    double? speed,
    int? arrivalDay,
    String? warId,
    bool? attackOnArrival,
    bool? toReserve,
    bool? retreating,
  }) {
    return ArmyMovement(
      id: id,
      countryId: countryId,
      troops: troops ?? this.troops,
      originRegionId: originRegionId,
      destinationRegionId: destinationRegionId,
      path: path ?? this.path,
      pathIndex: pathIndex ?? this.pathIndex,
      legProgress: legProgress ?? this.legProgress,
      speed: speed ?? this.speed,
      mode: mode,
      startDay: startDay,
      arrivalDay: arrivalDay ?? this.arrivalDay,
      warId: warId ?? this.warId,
      attackOnArrival: attackOnArrival ?? this.attackOnArrival,
      fromReserve: fromReserve,
      toReserve: toReserve ?? this.toReserve,
      retreating: retreating ?? this.retreating,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'countryId': countryId,
    'troops': troops,
    'originRegionId': originRegionId,
    'destinationRegionId': destinationRegionId,
    'path': path,
    'pathIndex': pathIndex,
    'legProgress': legProgress,
    'speed': speed,
    'mode': mode.code,
    'startDay': startDay,
    'arrivalDay': arrivalDay,
    'warId': warId,
    'attackOnArrival': attackOnArrival,
    'fromReserve': fromReserve,
    'toReserve': toReserve,
    'retreating': retreating,
  };

  factory ArmyMovement.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final countryId = json['countryId']?.toString() ?? '';
    final rawPath = json['path'];
    final path = rawPath is List
        ? rawPath.map((value) => value.toString()).toList(growable: false)
        : const <String>[];
    if (id.isEmpty || countryId.isEmpty || path.length < 2) {
      throw const FormatException('Некорректная колонна войск');
    }
    final pathIndex = _asInt(json['pathIndex'])
        .clamp(0, path.length - 1)
        .toInt();
    return ArmyMovement(
      id: id,
      countryId: countryId,
      troops: math.max(0.0, _asDouble(json['troops'])),
      originRegionId: json['originRegionId']?.toString() ?? path.first,
      destinationRegionId: json['destinationRegionId']?.toString() ?? path.last,
      path: path,
      pathIndex: pathIndex,
      legProgress: _asDouble(json['legProgress']).clamp(0.0, 0.999).toDouble(),
      speed: math.max(0.01, _asDouble(json['speed'], 1)),
      mode: ArmyMoveMode.fromCode(json['mode']?.toString()),
      startDay: _asInt(json['startDay']),
      arrivalDay: _asInt(json['arrivalDay']),
      warId: json['warId']?.toString() ?? '',
      attackOnArrival: json['attackOnArrival'] == true,
      fromReserve: json['fromReserve'] == true,
      toReserve: json['toReserve'] == true,
      retreating: json['retreating'] == true,
    );
  }
}

class WorldState {
  const WorldState({
    required this.seed,
    required this.day,
    required this.playerCountryId,
    required this.countries,
    required this.regions,
    required this.news,
    this.chronicle = const [],
    this.history = const [],
    this.worldHistory = const [],
    required this.config,
    this.relations = const {},
    this.influence = 5,
    this.treaties = const [],
    this.sanctions = const [],
    this.embargoes = const [],
    this.crises = const [],
    this.eventChains = const [],
    this.intelMissions = const [],
    this.intelReveals = const [],
    this.intelEffects = const [],
    this.wars = const [],
    this.alliances = const [],
    this.fronts = const [],
    this.negotiations = const [],
    this.postures = const [],
    this.initiatives = const [],
    this.coalitions = const [],
    this.warCouncils = const [],
    this.movements = const [],
    this.pows = const [],
    this.powReturns = const [],
    this.aiDecisions = const [],
    this.newspaperReadDay = -1,
    this.aiDifficulty = AiDifficulty.normal,
    this.pendingEvent,
    this.pendingPeace,
    this.pendingNote,
    this.noteQueue = const [],
    this.warningDays = const {},
    this.recentEvents = const [],
    this.tutorialDone = true,
    this.seenHints = const [],
    this.ambition = NationalAmbition.survival,
    this.challenge = GameChallenge.none,
    this.horizonDays = 1825,
    this.scenarioCode = 'standard',
    this.lowStabilityDays = 0,
    this.gameEnd,
    this.gameEndAcknowledged = false,
    this.schemaVersion = currentSaveSchemaVersion,
  });

  static const int maxInfluence = 12;
  static const int influencePerDay = 3;

  final int seed;
  final int day;
  final String playerCountryId;
  final Map<String, CountryState> countries;
  final Map<String, RegionState> regions;
  final List<NewsItem> news;

  /// Долгая хроника важных событий; в отличие от `news`, не обрезается
  /// каждым днём до 80 записей.
  final List<NewsItem> chronicle;

  /// История показателей страны игрока для графиков.
  final List<HistoryPoint> history;

  /// История мира: ВВП, стабильность, войны, союзы, санкции и кризисы.
  final List<WorldHistoryPoint> worldHistory;
  final EconomyConfig config;

  /// Разреженные отношения: ключ `AAA|BBB` -> значение −100…100.
  final Map<String, int> relations;

  /// Очки влияния: тратятся на дипломатические действия.
  final int influence;

  /// Действующие и истёкшие договоры. Истёкшие удаляются на тике.
  final List<Treaty> treaties;

  /// Санкции: односторонние, с ограниченным сроком.
  final List<Sanction> sanctions;

  /// Эмбарго: запреты на экспорт конкретных ресурсов.
  final List<Embargo> embargoes;

  /// Активные политические кризисы стран ИИ.
  final List<PoliticalCrisis> crises;

  /// Активные сюжетные цепочки событий.
  final List<EventChainState> eventChains;

  /// История разведывательных операций игрока и ИИ.
  final List<IntelMission> intelMissions;

  /// Успешные разведданные: какие страны раскрыты и до какого дня.
  final List<IntelReveal> intelReveals;

  /// Активные эффекты саботажа и дестабилизации.
  final List<IntelEffect> intelEffects;

  /// Активные войны.
  final List<War> wars;

  /// Торговые и военные союзы мира.
  final List<Alliance> alliances;

  /// Постоянные фронты игрока и стран ИИ.
  final List<Front> fronts;

  /// Активные и недавние переговорные сессии.
  final List<NegotiationSession> negotiations;

  /// Публичные курсы стран по отношению друг к другу.
  final List<ForeignPolicyPosture> postures;

  /// Инициативы ИИ игроку.
  final List<AiInitiative> initiatives;

  /// Временные коалиции против гегемона.
  final List<Coalition> coalitions;

  /// Военные советы союзников.
  final List<WarCouncil> warCouncils;

  /// Колонны войск в пути: игрока и всех стран ИИ.
  final List<ArmyMovement> movements;

  /// Военнопленные, удерживаемые странами мира.
  final List<PowCohort> pows;

  /// Бывшие пленные, которые возвращаются в строй частями.
  final List<PowReturn> powReturns;

  /// Журнал решений ИИ: причины войн, мира, договоров и разведки.
  final List<AiDecisionRecord> aiDecisions;

  /// Последний день, за который игрок прочитал газету.
  final int newspaperReadDay;

  /// Сложность стратегического ИИ.
  final AiDifficulty aiDifficulty;

  /// Событие, ожидающее решения игрока.
  final PendingEvent? pendingEvent;

  /// Предложение мира от ИИ, ожидающее ответа игрока.
  final PendingPeace? pendingPeace;

  /// Официальное письмо от ИИ, ожидающее ответа игрока.
  final PendingNote? pendingNote;

  /// Письма, которые ждут своей очереди. Одно активное письмо больше не
  /// блокирует остальные: следующее поднимается после ответа на текущее.
  final List<PendingNote> noteQueue;

  /// Дни последних предупреждений о войсках: ключ `AAA|BBB` → день.
  final Map<String, int> warningDays;

  /// Последние идентификаторы событий, чтобы не повторяться.
  final List<String> recentEvents;

  /// Пройден ли туториал.
  final bool tutorialDone;

  /// Одноразовые контекстные подсказки, которые уже видел игрок.
  final List<String> seenHints;

  /// Национальная цель партии.
  final NationalAmbition ambition;

  /// Испытание партии.
  final GameChallenge challenge;

  /// Сколько дней длится партия.
  final int horizonDays;

  /// Код сценария мира для истории и повтора.
  final String scenarioCode;

  /// Сколько дней подряд стабильность на нуле.
  final int lowStabilityDays;

  /// Итог партии; null — партия продолжается.
  final GameEnd? gameEnd;

  /// Показан ли игроку итоговый экран.
  final bool gameEndAcknowledged;
  final int schemaVersion;

  static final DateTime startDate = DateTime.utc(2027, 1, 1);

  DateTime get date => startDate.add(Duration(days: day));

  CountryState get player {
    final country = countries[playerCountryId];
    if (country == null) {
      throw StateError('Страна игрока $playerCountryId не найдена');
    }
    return country;
  }

  WorldState copyWith({
    int? seed,
    int? day,
    String? playerCountryId,
    Map<String, CountryState>? countries,
    Map<String, RegionState>? regions,
    List<NewsItem>? news,
    List<NewsItem>? chronicle,
    List<HistoryPoint>? history,
    List<WorldHistoryPoint>? worldHistory,
    EconomyConfig? config,
    Map<String, int>? relations,
    int? influence,
    List<Treaty>? treaties,
    List<Sanction>? sanctions,
    List<Embargo>? embargoes,
    List<PoliticalCrisis>? crises,
    List<EventChainState>? eventChains,
    List<IntelMission>? intelMissions,
    List<IntelReveal>? intelReveals,
    List<IntelEffect>? intelEffects,
    List<War>? wars,
    List<Alliance>? alliances,
    List<Front>? fronts,
    List<NegotiationSession>? negotiations,
    List<ForeignPolicyPosture>? postures,
    List<AiInitiative>? initiatives,
    List<Coalition>? coalitions,
    List<WarCouncil>? warCouncils,
    List<ArmyMovement>? movements,
    List<PowCohort>? pows,
    List<PowReturn>? powReturns,
    List<AiDecisionRecord>? aiDecisions,
    int? newspaperReadDay,
    AiDifficulty? aiDifficulty,
    PendingEvent? pendingEvent,
    bool clearPendingEvent = false,
    PendingPeace? pendingPeace,
    bool clearPendingPeace = false,
    PendingNote? pendingNote,
    bool clearPendingNote = false,
    List<PendingNote>? noteQueue,
    Map<String, int>? warningDays,
    List<String>? recentEvents,
    bool? tutorialDone,
    List<String>? seenHints,
    NationalAmbition? ambition,
    GameChallenge? challenge,
    int? horizonDays,
    String? scenarioCode,
    int? lowStabilityDays,
    GameEnd? gameEnd,
    bool clearGameEnd = false,
    bool? gameEndAcknowledged,
    int? schemaVersion,
  }) {
    final queue = noteQueue ?? this.noteQueue;
    final promoted = clearPendingNote && queue.isNotEmpty;
    final currentNote = clearPendingNote
        ? (promoted ? queue.first : null)
        : (pendingNote ?? this.pendingNote);
    final nextQueue = clearPendingNote
        ? (promoted ? queue.sublist(1) : const <PendingNote>[])
        : queue;
    return WorldState(
      seed: seed ?? this.seed,
      day: day ?? this.day,
      playerCountryId: playerCountryId ?? this.playerCountryId,
      countries: countries ?? this.countries,
      regions: regions ?? this.regions,
      news: news ?? this.news,
      chronicle: chronicle ?? this.chronicle,
      history: history ?? this.history,
      worldHistory: worldHistory ?? this.worldHistory,
      config: config ?? this.config,
      relations: relations ?? this.relations,
      influence: influence ?? this.influence,
      treaties: treaties ?? this.treaties,
      sanctions: sanctions ?? this.sanctions,
      embargoes: embargoes ?? this.embargoes,
      crises: crises ?? this.crises,
      eventChains: eventChains ?? this.eventChains,
      intelMissions: intelMissions ?? this.intelMissions,
      intelReveals: intelReveals ?? this.intelReveals,
      intelEffects: intelEffects ?? this.intelEffects,
      wars: wars ?? this.wars,
      alliances: alliances ?? this.alliances,
      fronts: fronts ?? this.fronts,
      negotiations: negotiations ?? this.negotiations,
      postures: postures ?? this.postures,
      initiatives: initiatives ?? this.initiatives,
      coalitions: coalitions ?? this.coalitions,
      warCouncils: warCouncils ?? this.warCouncils,
      movements: movements ?? this.movements,
      pows: pows ?? this.pows,
      powReturns: powReturns ?? this.powReturns,
      aiDecisions: aiDecisions ?? this.aiDecisions,
      newspaperReadDay: newspaperReadDay ?? this.newspaperReadDay,
      aiDifficulty: aiDifficulty ?? this.aiDifficulty,
      pendingEvent: clearPendingEvent
          ? null
          : pendingEvent ?? this.pendingEvent,
      pendingPeace: clearPendingPeace
          ? null
          : pendingPeace ?? this.pendingPeace,
      pendingNote: currentNote,
      noteQueue: nextQueue,
      warningDays: warningDays ?? this.warningDays,
      recentEvents: recentEvents ?? this.recentEvents,
      tutorialDone: tutorialDone ?? this.tutorialDone,
      seenHints: seenHints ?? this.seenHints,
      ambition: ambition ?? this.ambition,
      challenge: challenge ?? this.challenge,
      horizonDays: horizonDays ?? this.horizonDays,
      scenarioCode: scenarioCode ?? this.scenarioCode,
      lowStabilityDays: lowStabilityDays ?? this.lowStabilityDays,
      gameEnd: clearGameEnd ? null : gameEnd ?? this.gameEnd,
      gameEndAcknowledged: gameEndAcknowledged ?? this.gameEndAcknowledged,
      schemaVersion: schemaVersion ?? this.schemaVersion,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'seed': seed,
    'day': day,
    'playerCountryId': playerCountryId,
    'config': config.toJson(),
    'countries': {
      for (final entry in countries.entries) entry.key: entry.value.toJson(),
    },
    'regions': {
      for (final entry in regions.entries) entry.key: entry.value.toJson(),
    },
    'news': [for (final item in news) item.toJson()],
    'chronicle': [for (final item in chronicle) item.toJson()],
    'history': [for (final point in history) point.toJson()],
    'worldHistory': [for (final point in worldHistory) point.toJson()],
    'relations': relations,
    'influence': influence,
    'treaties': [for (final treaty in treaties) treaty.toJson()],
    'sanctions': [for (final sanction in sanctions) sanction.toJson()],
    'embargoes': [for (final embargo in embargoes) embargo.toJson()],
    'crises': [for (final crisis in crises) crisis.toJson()],
    'eventChains': [for (final chain in eventChains) chain.toJson()],
    'intelMissions': [for (final mission in intelMissions) mission.toJson()],
    'intelReveals': [for (final reveal in intelReveals) reveal.toJson()],
    'intelEffects': [for (final effect in intelEffects) effect.toJson()],
    'wars': [for (final war in wars) war.toJson()],
    'alliances': [for (final alliance in alliances) alliance.toJson()],
    'fronts': [for (final front in fronts) front.toJson()],
    'negotiations': [for (final session in negotiations) session.toJson()],
    'postures': [for (final posture in postures) posture.toJson()],
    'initiatives': [for (final initiative in initiatives) initiative.toJson()],
    'coalitions': [for (final coalition in coalitions) coalition.toJson()],
    'warCouncils': [for (final council in warCouncils) council.toJson()],
    'movements': [for (final movement in movements) movement.toJson()],
    'pows': [for (final pow in pows) pow.toJson()],
    'powReturns': [for (final item in powReturns) item.toJson()],
    'aiDecisions': [for (final decision in aiDecisions) decision.toJson()],
    'newspaperReadDay': newspaperReadDay,
    'aiDifficulty': aiDifficulty.code,
    'pendingEvent': pendingEvent?.toJson(),
    'pendingPeace': pendingPeace?.toJson(),
    'pendingNote': pendingNote?.toJson(),
    'noteQueue': [for (final note in noteQueue) note.toJson()],
    'warningDays': warningDays,
    'recentEvents': recentEvents,
    'tutorialDone': tutorialDone,
    'seenHints': seenHints,
    'ambition': ambition.code,
    'challenge': challenge.code,
    'horizonDays': horizonDays,
    'scenarioCode': scenarioCode,
    'lowStabilityDays': lowStabilityDays,
    'gameEnd': gameEnd?.toJson(),
    'gameEndAcknowledged': gameEndAcknowledged,
  };

  factory WorldState.fromJson(Map<String, dynamic> json) {
    final countries = <String, CountryState>{};
    final rawCountries = json['countries'];
    if (rawCountries is Map) {
      for (final entry in rawCountries.entries) {
        if (entry.value is Map<String, dynamic>) {
          final country = CountryState.fromJson(
            entry.value as Map<String, dynamic>,
          );
          countries[country.id] = country;
        }
      }
    }

    final regions = <String, RegionState>{};
    final rawRegions = json['regions'];
    if (rawRegions is Map) {
      for (final entry in rawRegions.entries) {
        if (entry.value is Map<String, dynamic>) {
          final region = RegionState.fromJson(
            entry.value as Map<String, dynamic>,
          );
          regions[region.id] = region;
        }
      }
    }

    final news = <NewsItem>[];
    final rawNews = json['news'];
    if (rawNews is List) {
      for (final item in rawNews) {
        if (item is Map<String, dynamic>) {
          news.add(NewsItem.fromJson(item));
        }
      }
    }
    final chronicle = <NewsItem>[];
    final rawChronicle = json['chronicle'];
    if (rawChronicle is List) {
      for (final item in rawChronicle) {
        if (item is Map<String, dynamic>) {
          chronicle.add(NewsItem.fromJson(item));
        }
      }
    } else {
      chronicle.addAll(news);
    }

    final history = <HistoryPoint>[];
    final rawHistory = json['history'];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map<String, dynamic>) {
          try {
            history.add(HistoryPoint.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую точку истории.
          }
        }
      }
    }

    final worldHistory = <WorldHistoryPoint>[];
    final rawWorldHistory = json['worldHistory'];
    if (rawWorldHistory is List) {
      for (final item in rawWorldHistory) {
        if (item is Map<String, dynamic>) {
          try {
            worldHistory.add(WorldHistoryPoint.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую точку истории мира.
          }
        }
      }
    }

    final relations = <String, int>{};
    final rawRelations = json['relations'];
    if (rawRelations is Map) {
      for (final entry in rawRelations.entries) {
        final value = entry.value;
        if (value is num) {
          relations[entry.key.toString()] = value.toInt();
        }
      }
    }

    final treaties = <Treaty>[];
    final rawTreaties = json['treaties'];
    if (rawTreaties is List) {
      for (final item in rawTreaties) {
        if (item is Map<String, dynamic>) {
          try {
            treaties.add(Treaty.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый договор, остальное сохранение валидно.
          }
        }
      }
    }

    final sanctions = <Sanction>[];
    final rawSanctions = json['sanctions'];
    if (rawSanctions is List) {
      for (final item in rawSanctions) {
        if (item is Map<String, dynamic>) {
          try {
            sanctions.add(Sanction.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённые санкции.
          }
        }
      }
    }

    final embargoes = <Embargo>[];
    final rawEmbargoes = json['embargoes'];
    if (rawEmbargoes is List) {
      for (final item in rawEmbargoes) {
        if (item is Map<String, dynamic>) {
          try {
            embargoes.add(Embargo.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённые эмбарго.
          }
        }
      }
    }

    final crises = <PoliticalCrisis>[];
    final rawCrises = json['crises'];
    if (rawCrises is List) {
      for (final item in rawCrises) {
        if (item is Map<String, dynamic>) {
          try {
            crises.add(PoliticalCrisis.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённые кризисы.
          }
        }
      }
    }

    final eventChains = <EventChainState>[];
    final rawChains = json['eventChains'];
    if (rawChains is List) {
      for (final item in rawChains) {
        if (item is Map<String, dynamic>) {
          try {
            eventChains.add(EventChainState.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую цепочку.
          }
        }
      }
    }

    final intelMissions = <IntelMission>[];
    final rawMissions = json['intelMissions'];
    if (rawMissions is List) {
      for (final item in rawMissions) {
        if (item is Map<String, dynamic>) {
          try {
            intelMissions.add(IntelMission.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую запись.
          }
        }
      }
    }

    final intelReveals = <IntelReveal>[];
    final rawReveals = json['intelReveals'];
    if (rawReveals is List) {
      for (final item in rawReveals) {
        if (item is Map<String, dynamic>) {
          try {
            intelReveals.add(IntelReveal.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённые разведданные.
          }
        }
      }
    }

    final intelEffects = <IntelEffect>[];
    final rawEffects = json['intelEffects'];
    if (rawEffects is List) {
      for (final item in rawEffects) {
        if (item is Map<String, dynamic>) {
          try {
            intelEffects.add(IntelEffect.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый эффект.
          }
        }
      }
    }

    final wars = <War>[];
    final rawWars = json['wars'];
    if (rawWars is List) {
      for (final item in rawWars) {
        if (item is Map<String, dynamic>) {
          try {
            wars.add(War.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую запись войны.
          }
        }
      }
    }

    final alliances = <Alliance>[];
    final rawAlliances = json['alliances'];
    if (rawAlliances is List) {
      for (final item in rawAlliances) {
        if (item is Map<String, dynamic>) {
          try {
            alliances.add(Alliance.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый союз.
          }
        }
      }
    }

    final fronts = <Front>[];
    final rawFronts = json['fronts'];
    if (rawFronts is List) {
      for (final item in rawFronts) {
        if (item is Map<String, dynamic>) {
          try {
            fronts.add(Front.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый фронт.
          }
        }
      }
    }

    final negotiations = <NegotiationSession>[];
    final rawNegotiations = json['negotiations'];
    if (rawNegotiations is List) {
      for (final item in rawNegotiations) {
        if (item is Map<String, dynamic>) {
          try {
            negotiations.add(NegotiationSession.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую переговорную сессию.
          }
        }
      }
    }

    final postures = <ForeignPolicyPosture>[];
    final rawPostures = json['postures'];
    if (rawPostures is List) {
      for (final item in rawPostures) {
        if (item is Map<String, dynamic>) {
          try {
            postures.add(ForeignPolicyPosture.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый курс.
          }
        }
      }
    }

    final initiatives = <AiInitiative>[];
    final rawInitiatives = json['initiatives'];
    if (rawInitiatives is List) {
      for (final item in rawInitiatives) {
        if (item is Map<String, dynamic>) {
          try {
            initiatives.add(AiInitiative.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую инициативу.
          }
        }
      }
    }

    final coalitions = <Coalition>[];
    final rawCoalitions = json['coalitions'];
    if (rawCoalitions is List) {
      for (final item in rawCoalitions) {
        if (item is Map<String, dynamic>) {
          try {
            coalitions.add(Coalition.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую коалицию.
          }
        }
      }
    }

    final warCouncils = <WarCouncil>[];
    final rawWarCouncils = json['warCouncils'];
    if (rawWarCouncils is List) {
      for (final item in rawWarCouncils) {
        if (item is Map<String, dynamic>) {
          try {
            warCouncils.add(WarCouncil.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый военный совет.
          }
        }
      }
    }

    final movements = <ArmyMovement>[];
    final rawMovements = json['movements'];
    if (rawMovements is List) {
      for (final item in rawMovements) {
        if (item is Map<String, dynamic>) {
          try {
            movements.add(ArmyMovement.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую колонну, остальной сейв валиден.
          }
        }
      }
    }

    final pows = <PowCohort>[];
    final rawPows = json['pows'];
    if (rawPows is List) {
      for (final item in rawPows) {
        if (item is Map<String, dynamic>) {
          try {
            pows.add(PowCohort.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую группу пленных.
          }
        }
      }
    }

    final powReturns = <PowReturn>[];
    final rawPowReturns = json['powReturns'];
    if (rawPowReturns is List) {
      for (final item in rawPowReturns) {
        if (item is Map<String, dynamic>) {
          try {
            powReturns.add(PowReturn.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённый возврат.
          }
        }
      }
    }

    final aiDecisions = <AiDecisionRecord>[];
    final rawDecisions = json['aiDecisions'];
    if (rawDecisions is List) {
      for (final item in rawDecisions) {
        if (item is Map<String, dynamic>) {
          try {
            aiDecisions.add(AiDecisionRecord.fromJson(item));
          } on FormatException {
            // Пропускаем повреждённую запись журнала решений.
          }
        }
      }
    }

    PendingEvent? pendingEvent;
    final rawPending = json['pendingEvent'];
    if (rawPending is Map<String, dynamic>) {
      try {
        pendingEvent = PendingEvent.fromJson(rawPending);
      } on FormatException {
        // Пропускаем повреждённое событие.
      }
    }

    PendingPeace? pendingPeace;
    final rawPeace = json['pendingPeace'];
    if (rawPeace is Map<String, dynamic>) {
      try {
        pendingPeace = PendingPeace.fromJson(rawPeace);
      } on FormatException {
        // Пропускаем повреждённое предложение мира.
      }
    }

    PendingNote? pendingNote;
    final rawNote = json['pendingNote'];
    if (rawNote is Map<String, dynamic>) {
      try {
        pendingNote = PendingNote.fromJson(rawNote);
      } on FormatException {
        // Пропускаем повреждённое письмо.
      }
    }
    final noteQueue = <PendingNote>[];
    final rawQueue = json['noteQueue'];
    if (rawQueue is List) {
      for (final item in rawQueue) {
        if (item is! Map<String, dynamic>) continue;
        try {
          noteQueue.add(PendingNote.fromJson(item));
        } on FormatException {
          // Пропускаем повреждённое письмо в очереди.
        }
      }
    }

    final warningDays = <String, int>{};
    final rawWarnings = json['warningDays'];
    if (rawWarnings is Map) {
      for (final entry in rawWarnings.entries) {
        final value = entry.value;
        if (value is num) warningDays[entry.key.toString()] = value.toInt();
      }
    }

    GameEnd? gameEnd;
    final rawGameEnd = json['gameEnd'];
    if (rawGameEnd is Map<String, dynamic>) {
      try {
        gameEnd = GameEnd.fromJson(rawGameEnd);
      } on FormatException {
        // Пропускаем повреждённый итог партии.
      }
    }

    final recentEvents = <String>[];
    final rawRecent = json['recentEvents'];
    if (rawRecent is List) {
      for (final item in rawRecent) {
        recentEvents.add(item.toString());
      }
    }

    final seenHints = <String>[];
    final rawHints = json['seenHints'];
    if (rawHints is List) {
      for (final item in rawHints) {
        seenHints.add(item.toString());
      }
    }

    final rawConfig = json['config'];
    return WorldState(
      schemaVersion: _asInt(json['schemaVersion'], currentSaveSchemaVersion),
      seed: _asInt(json['seed']),
      day: _asInt(json['day']),
      playerCountryId: json['playerCountryId']?.toString() ?? '',
      countries: countries,
      regions: regions,
      news: news,
      chronicle: chronicle,
      history: history,
      worldHistory: worldHistory,
      config: rawConfig is Map<String, dynamic>
          ? EconomyConfig.fromJson(rawConfig)
          : EconomyConfig.defaults,
      relations: relations,
      influence: _asInt(
        json['influence'],
        5,
      ).clamp(0, WorldState.maxInfluence).toInt(),
      treaties: treaties,
      sanctions: sanctions,
      embargoes: embargoes,
      crises: crises,
      eventChains: eventChains,
      intelMissions: intelMissions,
      intelReveals: intelReveals,
      intelEffects: intelEffects,
      wars: wars,
      alliances: alliances,
      fronts: fronts.take(200).toList(growable: false),
      negotiations: negotiations.take(50).toList(growable: false),
      postures: postures.take(50).toList(growable: false),
      initiatives: initiatives.take(50).toList(growable: false),
      coalitions: coalitions.take(20).toList(growable: false),
      warCouncils: warCouncils.take(50).toList(growable: false),
      movements: movements.take(200).toList(growable: false),
      pows: pows.take(200).toList(growable: false),
      powReturns: powReturns.take(200).toList(growable: false),
      aiDecisions: aiDecisions.take(2000).toList(growable: false),
      newspaperReadDay: _asInt(json['newspaperReadDay'], -1),
      aiDifficulty:
          AiDifficulty.fromCode(json['aiDifficulty']?.toString()) ??
          AiDifficulty.normal,
      pendingEvent: pendingEvent,
      pendingPeace: pendingPeace,
      pendingNote: pendingNote,
      noteQueue: noteQueue,
      warningDays: warningDays,
      recentEvents: recentEvents,
      tutorialDone: json['tutorialDone'] != false,
      seenHints: seenHints,
      ambition:
          NationalAmbition.fromCode(json['ambition']?.toString()) ??
          NationalAmbition.survival,
      challenge:
          GameChallenge.fromCode(json['challenge']?.toString()) ??
          GameChallenge.none,
      horizonDays: _asInt(json['horizonDays'], 1825).clamp(365, 3650).toInt(),
      scenarioCode: json['scenarioCode']?.toString() ?? 'standard',
      lowStabilityDays: _asInt(json['lowStabilityDays']),
      gameEnd: gameEnd,
      gameEndAcknowledged: json['gameEndAcknowledged'] == true,
    );
  }
}

String relationKey(String a, String b) {
  return a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
}

int relationBetween(WorldState state, String a, String b) {
  final stored = state.relations[relationKey(a, b)];
  if (stored != null) return stored;
  return initialRelationFor(
    a,
    b,
    state.countries[a]?.continent ?? '',
    state.countries[b]?.continent ?? '',
  );
}

/// Страны, которые всё ещё владеют хотя бы одним регионом.
Set<String> activeCountryIds(WorldState state) {
  return {for (final region in state.regions.values) region.ownerId};
}

final Expando<Set<String>> _activeCountriesCache = Expando<Set<String>>(
  'activeCountries',
);

bool isCountryActive(WorldState state, String countryId) {
  final active = _activeCountriesCache[state] ??= activeCountryIds(state);
  return active.contains(countryId);
}
