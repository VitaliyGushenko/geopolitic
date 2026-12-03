const int currentSaveSchemaVersion = 3;

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return fallback;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return fallback;
}

class EconomyConfig {
  const EconomyConfig({
    this.interestRate = 0.04,
    this.baseGrowth = 0.015,
    this.infraGrowthFactor = 0.5,
    this.maxGrowth = 0.08,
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

class CountryState {
  const CountryState({
    required this.id,
    required this.name,
    required this.population,
    required this.gdp,
    required this.taxRate,
    required this.militaryShare,
    required this.socialShare,
    required this.intelShare,
    required this.infraShare,
    required this.debt,
    required this.treasury,
    required this.stability,
    required this.infrastructure,
    required this.tech,
    required this.manpower,
  });

  final String id;
  final String name;

  /// Население в миллионах.
  final double population;

  /// ВВП в млрд USD.
  final double gdp;

  final double taxRate;
  final double militaryShare;
  final double socialShare;
  final double intelShare;
  final double infraShare;
  final double debt;
  final double treasury;
  final double stability;
  final double infrastructure;
  final double tech;

  /// Доступные людские ресурсы в миллионах.
  final double manpower;

  double get gdpPerCapita {
    if (population <= 0) return 0;
    return gdp * 1000 / population;
  }

  double get totalSpendingShare =>
      militaryShare + socialShare + intelShare + infraShare;

  double get debtRatio => gdp > 0 ? debt / gdp : 0;

  CountryState copyWith({
    String? name,
    double? population,
    double? gdp,
    double? taxRate,
    double? militaryShare,
    double? socialShare,
    double? intelShare,
    double? infraShare,
    double? debt,
    double? treasury,
    double? stability,
    double? infrastructure,
    double? tech,
    double? manpower,
  }) {
    return CountryState(
      id: id,
      name: name ?? this.name,
      population: population ?? this.population,
      gdp: gdp ?? this.gdp,
      taxRate: taxRate ?? this.taxRate,
      militaryShare: militaryShare ?? this.militaryShare,
      socialShare: socialShare ?? this.socialShare,
      intelShare: intelShare ?? this.intelShare,
      infraShare: infraShare ?? this.infraShare,
      debt: debt ?? this.debt,
      treasury: treasury ?? this.treasury,
      stability: stability ?? this.stability,
      infrastructure: infrastructure ?? this.infrastructure,
      tech: tech ?? this.tech,
      manpower: manpower ?? this.manpower,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'population': population,
    'gdp': gdp,
    'taxRate': taxRate,
    'militaryShare': militaryShare,
    'socialShare': socialShare,
    'intelShare': intelShare,
    'infraShare': infraShare,
    'debt': debt,
    'treasury': treasury,
    'stability': stability,
    'infrastructure': infrastructure,
    'tech': tech,
    'manpower': manpower,
  };

  factory CountryState.fromJson(Map<String, dynamic> json) {
    return CountryState(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      population: _asDouble(json['population']),
      gdp: _asDouble(json['gdp']),
      taxRate: _asDouble(json['taxRate'], 0.28),
      militaryShare: _asDouble(json['militaryShare'], 0.02),
      socialShare: _asDouble(json['socialShare'], 0.12),
      intelShare: _asDouble(json['intelShare'], 0.005),
      infraShare: _asDouble(json['infraShare'], 0.03),
      debt: _asDouble(json['debt']),
      treasury: _asDouble(json['treasury']),
      stability: _asDouble(json['stability'], 60),
      infrastructure: _asDouble(json['infrastructure'], 50),
      tech: _asDouble(json['tech'], 5),
      manpower: _asDouble(json['manpower']),
    );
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
  });

  final String id;
  final String name;
  final String countryId;
  final String ownerId;

  /// Население в миллионах.
  final double population;

  /// ВВП в млрд USD.
  final double gdp;

  final double unrest;
  final double fortification;

  RegionState copyWith({
    String? ownerId,
    double? population,
    double? gdp,
    double? unrest,
    double? fortification,
  }) {
    return RegionState(
      id: id,
      name: name,
      countryId: countryId,
      ownerId: ownerId ?? this.ownerId,
      population: population ?? this.population,
      gdp: gdp ?? this.gdp,
      unrest: unrest ?? this.unrest,
      fortification: fortification ?? this.fortification,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'countryId': countryId,
    'ownerId': ownerId,
    'population': population,
    'gdp': gdp,
    'unrest': unrest,
    'fortification': fortification,
  };

  factory RegionState.fromJson(Map<String, dynamic> json) {
    return RegionState(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      countryId: json['countryId']?.toString() ?? '',
      ownerId: json['ownerId']?.toString() ?? '',
      population: _asDouble(json['population']),
      gdp: _asDouble(json['gdp']),
      unrest: _asDouble(json['unrest']),
      fortification: _asDouble(json['fortification']),
    );
  }
}

class NewsItem {
  const NewsItem({
    required this.day,
    required this.title,
    required this.body,
    required this.type,
  });

  final int day;
  final String title;
  final String body;
  final String type;

  Map<String, dynamic> toJson() => {
    'day': day,
    'title': title,
    'body': body,
    'type': type,
  };

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    return NewsItem(
      day: _asInt(json['day']),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'news',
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
  destabilization('destabilize', 'Дестабилизация');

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

class WorldState {
  const WorldState({
    required this.seed,
    required this.day,
    required this.playerCountryId,
    required this.countries,
    required this.regions,
    required this.news,
    required this.config,
    this.relations = const {},
    this.influence = 5,
    this.treaties = const [],
    this.sanctions = const [],
    this.intelMissions = const [],
    this.intelReveals = const [],
    this.intelEffects = const [],
    this.schemaVersion = currentSaveSchemaVersion,
  });

  static const int maxInfluence = 10;
  static const int influencePerDay = 3;

  final int seed;
  final int day;
  final String playerCountryId;
  final Map<String, CountryState> countries;
  final Map<String, RegionState> regions;
  final List<NewsItem> news;
  final EconomyConfig config;

  /// Разреженные отношения: ключ `AAA|BBB` -> значение −100…100.
  final Map<String, int> relations;

  /// Очки влияния: тратятся на дипломатические действия.
  final int influence;

  /// Действующие и истёкшие договоры. Истёкшие удаляются на тике.
  final List<Treaty> treaties;

  /// Санкции: односторонние, с ограниченным сроком.
  final List<Sanction> sanctions;

  /// История разведывательных операций игрока и ИИ.
  final List<IntelMission> intelMissions;

  /// Успешные разведданные: какие страны раскрыты и до какого дня.
  final List<IntelReveal> intelReveals;

  /// Активные эффекты саботажа и дестабилизации.
  final List<IntelEffect> intelEffects;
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
    EconomyConfig? config,
    Map<String, int>? relations,
    int? influence,
    List<Treaty>? treaties,
    List<Sanction>? sanctions,
    List<IntelMission>? intelMissions,
    List<IntelReveal>? intelReveals,
    List<IntelEffect>? intelEffects,
    int? schemaVersion,
  }) {
    return WorldState(
      seed: seed ?? this.seed,
      day: day ?? this.day,
      playerCountryId: playerCountryId ?? this.playerCountryId,
      countries: countries ?? this.countries,
      regions: regions ?? this.regions,
      news: news ?? this.news,
      config: config ?? this.config,
      relations: relations ?? this.relations,
      influence: influence ?? this.influence,
      treaties: treaties ?? this.treaties,
      sanctions: sanctions ?? this.sanctions,
      intelMissions: intelMissions ?? this.intelMissions,
      intelReveals: intelReveals ?? this.intelReveals,
      intelEffects: intelEffects ?? this.intelEffects,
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
    'relations': relations,
    'influence': influence,
    'treaties': [for (final treaty in treaties) treaty.toJson()],
    'sanctions': [for (final sanction in sanctions) sanction.toJson()],
    'intelMissions': [for (final mission in intelMissions) mission.toJson()],
    'intelReveals': [for (final reveal in intelReveals) reveal.toJson()],
    'intelEffects': [for (final effect in intelEffects) effect.toJson()],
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

    final rawConfig = json['config'];
    return WorldState(
      schemaVersion: _asInt(json['schemaVersion'], currentSaveSchemaVersion),
      seed: _asInt(json['seed']),
      day: _asInt(json['day']),
      playerCountryId: json['playerCountryId']?.toString() ?? '',
      countries: countries,
      regions: regions,
      news: news,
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
      intelMissions: intelMissions,
      intelReveals: intelReveals,
      intelEffects: intelEffects,
    );
  }
}

String relationKey(String a, String b) {
  return a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
}

int relationBetween(WorldState state, String a, String b) {
  return state.relations[relationKey(a, b)] ?? 0;
}
