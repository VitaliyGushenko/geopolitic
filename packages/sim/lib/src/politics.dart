import 'dart:math' as math;

import 'ai_log.dart';
import 'models.dart';
import 'rng.dart';

const Set<String> _democracies = {
  'USA',
  'CAN',
  'GBR',
  'FRA',
  'DEU',
  'ITA',
  'ESP',
  'PRT',
  'NLD',
  'BEL',
  'LUX',
  'DNK',
  'NOR',
  'ISL',
  'SWE',
  'FIN',
  'IRL',
  'AUT',
  'CHE',
  'JPN',
  'KOR',
  'AUS',
  'NZL',
  'IND',
  'BRA',
  'ARG',
  'CHL',
  'URY',
  'ZAF',
  'ISR',
  'TWN',
  'CZE',
  'POL',
  'EST',
  'LVA',
  'LTU',
  'SVN',
  'HRV',
  'GRC',
  'BGR',
  'ROU',
  'SVK',
};

const Set<String> _authoritarian = {
  'RUS',
  'CHN',
  'PRK',
  'IRN',
  'SAU',
  'ARE',
  'QAT',
  'KWT',
  'BHR',
  'OMN',
  'BLR',
  'VEN',
  'CUB',
  'SYR',
  'TKM',
  'UZB',
  'TJK',
  'AZE',
  'ERI',
  'MMR',
  'AFG',
  'KHM',
};

GovernmentType governmentFor(String countryId) {
  if (_democracies.contains(countryId)) return GovernmentType.democracy;
  if (_authoritarian.contains(countryId)) return GovernmentType.authoritarian;
  return GovernmentType.hybrid;
}

/// Пул имён, фамилий и названий партий для культурно-географического региона.
class _NamePool {
  const _NamePool({
    required this.firstNames,
    required this.lastNames,
    required this.parties,
  });

  final List<String> firstNames;
  final List<String> lastNames;
  final List<String> parties;
}

const _NamePool _defaultPool = _NamePool(
  firstNames: [
    'Александр', 'Мария', 'Виктор', 'Елена', 'Даниэль', 'Анна', 'Томас',
    'София', 'Игорь', 'Клара', 'Рафаэль', 'Нина', 'Пётр', 'Лейла', 'Марк',
    'Аида', 'Юрий', 'Инес', 'Хасан', 'Ольга',
  ],
  lastNames: [
    'Морозов', 'Линд', 'Волков', 'Сафина', 'Корн', 'Берг', 'Наварро', 'Хан',
    'Соколов', 'Дюваль', 'Ортега', 'Иванова', 'Ким', 'Ахмед', 'Штерн',
    'Рашид', 'Лебедев', 'Коста', 'Мансур', 'Ковач',
  ],
  parties: [
    'Партия власти', 'Национальное единство', 'Реформаторский блок',
    'Народное движение', 'Технократический альянс', 'Партия порядка',
  ],
);

const _NamePool _eastSlavicPool = _NamePool(
  firstNames: [
    'Александр', 'Мария', 'Виктор', 'Елена', 'Игорь', 'Ольга', 'Пётр',
    'Нина', 'Юрий', 'Анна', 'Сергей', 'Татьяна', 'Дмитрий', 'Ирина',
  ],
  lastNames: [
    'Морозов', 'Волков', 'Соколов', 'Лебедев', 'Смирнова', 'Кузнецов',
    'Орлова', 'Попов', 'Новикова', 'Васильев', 'Ковалёв', 'Зайцева',
  ],
  parties: [
    'Партия власти', 'Народное движение', 'Партия порядка',
    'Реформаторский блок', 'Патриотический союз', 'Гражданская платформа',
  ],
);

const _NamePool _europePool = _NamePool(
  firstNames: [
    'Лукас', 'София', 'Томас', 'Клара', 'Даниэль', 'Анна', 'Марко',
    'Елена', 'Эрик', 'Ингрид', 'Маттео', 'Кьяра', 'Ян', 'Петра', 'Луи',
    'Камилла',
  ],
  lastNames: [
    'Линд', 'Берг', 'Корн', 'Штерн', 'Дюваль', 'Вебер', 'Росси', 'Новак',
    'Келлер', 'Ларсен', 'Моро', 'Ковач', 'Хансен', 'Павлов', 'Силва',
  ],
  parties: [
    'Народная партия', 'Социал-демократы', 'Либеральный блок', 'Зелёные',
    'Консервативный альянс', 'Реформисты',
  ],
);

const _NamePool _anglospherePool = _NamePool(
  firstNames: [
    'Джеймс', 'Эмили', 'Томас', 'Сара', 'Дэниел', 'Клэр', 'Майкл',
    'Оливия', 'Дэвид', 'Грейс', 'Уильям', 'Ханна',
  ],
  lastNames: [
    'Картер', 'Беннетт', 'Харпер', 'Коллинз', 'Райт', 'Доусон', 'Хьюз',
    'Паркер', 'Рид', 'Уолш', 'Митчелл', 'Фостер',
  ],
  parties: [
    'Национальная партия', 'Лейбористы', 'Либералы', 'Консерваторы',
    'Зелёные', 'Гражданский союз',
  ],
);

const _NamePool _eastAsiaPool = _NamePool(
  firstNames: [
    'Вэй', 'Мэй', 'Хироси', 'Юки', 'Мин-джун', 'Со-ён', 'Чэнь', 'Лина',
    'Кэндзи', 'Айко', 'Цзян', 'Хана', 'Джун', 'Субин',
  ],
  lastNames: [
    'Ли', 'Ван', 'Чжан', 'Танака', 'Сато', 'Ким', 'Пак', 'Чэнь', 'Линь',
    'Судзуки', 'Чхве', 'Хуан', 'Ямамото', 'Чжоу',
  ],
  parties: [
    'Народная партия', 'Демократический альянс', 'Партия развития',
    'Консервативный блок', 'Реформисты', 'Партия труда',
  ],
);

const _NamePool _southAsiaPool = _NamePool(
  firstNames: [
    'Арджун', 'Прия', 'Рахул', 'Ананья', 'Имран', 'Айеша', 'Викрам',
    'Кавита', 'Тарик', 'Мира', 'Адиль', 'Снеха',
  ],
  lastNames: [
    'Шарма', 'Патель', 'Сингх', 'Рахман', 'Хан', 'Айер', 'Гупта', 'Дас',
    'Малик', 'Перера', 'Чопра', 'Наир',
  ],
  parties: [
    'Национальный конгресс', 'Партия развития', 'Народный фронт',
    'Демократический альянс', 'Партия труда', 'Региональный блок',
  ],
);

const _NamePool _middleEastPool = _NamePool(
  firstNames: [
    'Хасан', 'Лейла', 'Омар', 'Аида', 'Тарик', 'Нур', 'Карим', 'Лайла',
    'Юсуф', 'Марьям', 'Сами', 'Дария',
  ],
  lastNames: [
    'Ахмед', 'Рашид', 'Мансур', 'Сафина', 'Хан', 'Хаддад', 'Насер',
    'Карими', 'Салех', 'Азиз', 'Джафар', 'Фархад',
  ],
  parties: [
    'Партия развития', 'Национальное единство', 'Партия порядка',
    'Демократический блок', 'Партия возрождения', 'Альянс реформ',
  ],
);

const _NamePool _africaPool = _NamePool(
  firstNames: [
    'Кваме', 'Амина', 'Табо', 'Зола', 'Чиди', 'Ния', 'Кофи', 'Фату',
    'Джума', 'Линдиве', 'Муса', 'Аиша',
  ],
  lastNames: [
    'Менса', 'Окафор', 'Дламини', 'Нкоси', 'Диалло', 'Траоре', 'Камау',
    'Мванги', 'Банда', 'Туре', 'Оби', 'Мариам',
  ],
  parties: [
    'Национальный союз', 'Партия развития', 'Демократический фронт',
    'Народное движение', 'Партия труда', 'Альянс за перемены',
  ],
);

const _NamePool _latinPool = _NamePool(
  firstNames: [
    'Рафаэль', 'Инес', 'Матео', 'Лусия', 'Диего', 'София', 'Лукас',
    'Камила', 'Андрес', 'Валентина', 'Томас', 'Исабель',
  ],
  lastNames: [
    'Наварро', 'Ортега', 'Коста', 'Сильва', 'Вега', 'Эррера', 'Мендоса',
    'Рохас', 'Кастро', 'Дельгадо', 'Моралес', 'Кабрера',
  ],
  parties: [
    'Народная партия', 'Демократический фронт', 'Партия труда',
    'Либеральный альянс', 'Национальное движение', 'Альянс за перемены',
  ],
);

const _NamePool _southeastAsiaPool = _NamePool(
  firstNames: [
    'Ариф', 'Дэви', 'Минь', 'Лан', 'Сомчай', 'Мали', 'Карло', 'Мария',
    'Аун', 'Тида', 'Ризки', 'Нгуен',
  ],
  lastNames: [
    'Сантосо', 'Виджая', 'Нгуен', 'Чан', 'Лим', 'Тан', 'Сантос', 'Рейес',
    'Вин', 'Сок', 'Прато', 'Абдулла',
  ],
  parties: [
    'Партия развития', 'Народный альянс', 'Демократическая партия',
    'Партия труда', 'Национальный фронт', 'Реформисты',
  ],
);

const Set<String> _eastSlavicIds = {'RUS', 'BLR', 'UKR'};

const Set<String> _europeIds = {
  'DEU', 'FRA', 'ITA', 'ESP', 'PRT', 'NLD', 'BEL', 'LUX', 'AUT', 'CHE',
  'DNK', 'NOR', 'SWE', 'FIN', 'ISL', 'IRL', 'POL', 'CZE', 'SVK', 'HUN',
  'ROU', 'BGR', 'GRC', 'HRV', 'SVN', 'SRB', 'BIH', 'MNE', 'MKD', 'ALB',
  'EST', 'LVA', 'LTU', 'CYP', 'MLT', 'AND', 'MCO', 'SMR', 'LIE', 'KOS',
  'MDA',
};

const Set<String> _anglosphereIds = {'USA', 'GBR', 'CAN', 'AUS', 'NZL'};

const Set<String> _eastAsiaIds = {
  'CHN', 'JPN', 'KOR', 'PRK', 'TWN', 'MNG',
};

const Set<String> _southAsiaIds = {
  'IND', 'PAK', 'BGD', 'LKA', 'NPL', 'BTN', 'MDV', 'AFG',
};

const Set<String> _southeastAsiaIds = {
  'IDN', 'MYS', 'SGP', 'THA', 'VNM', 'PHL', 'MMR', 'KHM', 'LAO', 'BRN',
  'TLS',
};

const Set<String> _middleEastIds = {
  'TUR', 'IRN', 'IRQ', 'SAU', 'ARE', 'QAT', 'KWT', 'BHR', 'OMN', 'YEM',
  'JOR', 'LBN', 'SYR', 'ISR', 'PSX', 'AZE', 'ARM', 'GEO', 'KAZ', 'UZB',
  'TKM', 'TJK', 'KGZ', 'DZA', 'EGY', 'LBY', 'TUN', 'MAR', 'SAH', 'MRT',
  'SDN', 'SDS',
};

const Set<String> _africaIds = {
  'ETH', 'ERI', 'DJI', 'SOM', 'SOL', 'KEN', 'UGA', 'TZA', 'RWA', 'BDI',
  'COD', 'COG', 'GAB', 'GNQ', 'CMR', 'CAF', 'TCD', 'NGA', 'NER', 'BEN',
  'TGO', 'GHA', 'CIV', 'LBR', 'SLE', 'GIN', 'GNB', 'SEN', 'GMB', 'MLI',
  'BFA', 'CPV', 'STP', 'AGO', 'ZMB', 'MWI', 'MOZ', 'ZWE', 'BWA', 'NAM',
  'ZAF', 'LSO', 'SWZ', 'MDG', 'COM', 'MUS', 'SYC',
};

const Set<String> _latinIds = {
  'MEX', 'GTM', 'BLZ', 'HND', 'SLV', 'NIC', 'CRI', 'PAN', 'CUB', 'JAM',
  'HTI', 'DOM', 'PRI', 'BHS', 'TTO', 'BRB', 'LCA', 'VCT', 'GRD', 'DMA',
  'ATG', 'KNA', 'VEN', 'COL', 'ECU', 'PER', 'BRA', 'GUY', 'SUR', 'PRY',
  'URY', 'ARG', 'CHL', 'BOL',
};

_NamePool _poolFor(String countryId) {
  if (_eastSlavicIds.contains(countryId)) return _eastSlavicPool;
  if (_europeIds.contains(countryId)) return _europePool;
  if (_anglosphereIds.contains(countryId)) return _anglospherePool;
  if (_eastAsiaIds.contains(countryId)) return _eastAsiaPool;
  if (_southAsiaIds.contains(countryId)) return _southAsiaPool;
  if (_southeastAsiaIds.contains(countryId)) return _southeastAsiaPool;
  if (_middleEastIds.contains(countryId)) return _middleEastPool;
  if (_africaIds.contains(countryId)) return _africaPool;
  if (_latinIds.contains(countryId)) return _latinPool;
  return _defaultPool;
}

int _leaderHash(String countryId, int salt) {
  var hash = salt & 0x7fffffff;
  for (final code in countryId.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return hash;
}

/// Новый лидер страны. [salt] позволяет получить другого человека после
/// выборов или переворота, сохраняя детерминированность.
Leader leaderFor(
  String countryId,
  GovernmentType government, {
  int day = 0,
  int salt = 0,
  Leader? previous,
}) {
  final hash = _leaderHash(countryId, day + salt * 7919);
  final pool = _poolFor(countryId);
  var firstName = pool.firstNames[hash % pool.firstNames.length];
  var lastName = pool.lastNames[(hash ~/ 7) % pool.lastNames.length];
  var name = '$firstName $lastName';
  if (previous != null && previous.name == name) {
    firstName = pool.firstNames[(hash + 3) % pool.firstNames.length];
    lastName = pool.lastNames[(hash ~/ 11 + 5) % pool.lastNames.length];
    name = '$firstName $lastName';
  }
  final trait = LeaderTrait.values[(hash ~/ 13) % LeaderTrait.values.length];
  final title = switch (government) {
    GovernmentType.democracy => trait == LeaderTrait.general
        ? 'Министр обороны'
        : 'Премьер-министр',
    GovernmentType.authoritarian => trait == LeaderTrait.general
        ? 'Председатель военного совета'
        : 'Президент',
    GovernmentType.hybrid => trait == LeaderTrait.general
        ? 'Глава переходного совета'
        : 'Президент',
  };
  return Leader(
    name: name,
    title: title,
    party: pool.parties[(hash ~/ 17) % pool.parties.length],
    trait: trait,
    sinceDay: day,
  );
}

Map<String, double> initialFactions(CountryState country) {
  return {
    'army': (45 + country.militaryShare * 400 + country.eliteSupport * 0.2)
        .clamp(0.0, 100.0),
    'business': (55 - country.corruption * 0.35 + country.tech * 2)
        .clamp(0.0, 100.0),
    'society': (country.legitimacy * 0.7 + country.stability * 0.3)
        .clamp(0.0, 100.0),
    'regions': (country.stability * 0.8 + country.infrastructure * 0.2)
        .clamp(0.0, 100.0),
  };
}

/// Поддержка партий с учётом экономики, войны и социальной политики.
Map<String, double> nextPartySupport(CountryState country, {required bool atWar}) {
  final current = country.partySupport.isEmpty
      ? <String, double>{
          PoliticalParty.order.code: 25,
          PoliticalParty.business.code: 25,
          PoliticalParty.social.code: 25,
          PoliticalParty.regional.code: 15,
          PoliticalParty.green.code: 10,
        }
      : <String, double>{...country.partySupport};
  current[PoliticalParty.order.code] =
      (current[PoliticalParty.order.code] ?? 20) +
      (atWar ? 0.02 : 0) +
      (country.stability < 45 ? 0.03 : -0.01);
  current[PoliticalParty.business.code] =
      (current[PoliticalParty.business.code] ?? 20) +
      (country.gdpPerCapita > 15000 ? 0.02 : 0) -
      country.corruption / 100 * 0.02;
  current[PoliticalParty.social.code] =
      (current[PoliticalParty.social.code] ?? 20) +
      (country.unemployment > 10 ? 0.03 : 0) +
      (country.inequality > 0.45 ? 0.03 : 0) +
      country.socialShare * 0.05;
  current[PoliticalParty.regional.code] =
      (current[PoliticalParty.regional.code] ?? 15) +
      (country.stability < 40 ? 0.02 : 0) -
      country.infrastructure / 100 * 0.01;
  current[PoliticalParty.green.code] =
      (current[PoliticalParty.green.code] ?? 10) +
      (country.tech > 6 ? 0.02 : 0) +
      (country.infrastructure > 60 ? 0.01 : 0);
  final total = current.values.fold<double>(0, (sum, value) => sum + value);
  if (total > 0) {
    for (final key in current.keys.toList(growable: false)) {
      current[key] = (current[key]! / total * 100).clamp(0.0, 100.0);
    }
  }
  return current;
}

/// Программа партии для интерфейса и коалиционных эффектов.
String partyProgram(PoliticalParty party) {
  return switch (party) {
    PoliticalParty.order => 'Порядок: стабильность и силовые структуры.',
    PoliticalParty.business => 'Бизнес: рост, инвестиции и низкие налоги.',
    PoliticalParty.social => 'Социал-демократы: занятость и равенство.',
    PoliticalParty.regional => 'Регионы: децентрализация и местные элиты.',
    PoliticalParty.green => 'Зелёные: технологии и инфраструктура.',
  };
}

/// Вклад правящей коалиции в годовой рост.
double coalitionGrowthBonus(CountryState country) {
  var bonus = 0.0;
  if (country.coalition.contains(PoliticalParty.business.code)) {
    bonus += 0.0015;
  }
  if (country.coalition.contains(PoliticalParty.green.code)) {
    bonus += 0.0005;
  }
  if (country.coalition.contains(PoliticalParty.social.code) &&
      country.unemployment > 10) {
    bonus += 0.0005;
  }
  return bonus;
}

/// Вклад коалиции в стабильность.
double coalitionStabilityBonus(CountryState country) {
  var bonus = 0.0;
  if (country.coalition.contains(PoliticalParty.order.code)) bonus += 0.005;
  if (country.coalition.contains(PoliticalParty.social.code) &&
      country.socialShare >= 0.12) {
    bonus += 0.004;
  }
  if (country.coalition.contains(PoliticalParty.regional.code) &&
      country.infrastructure >= 50) {
    bonus += 0.003;
  }
  return bonus;
}

/// Вклад коалиции в технологии.
double coalitionTechBonus(CountryState country) {
  return country.coalition.contains(PoliticalParty.green.code) ? 0.0004 : 0.0;
}

List<String> coalitionForSupport(Map<String, double> support) {
  final sorted = support.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (sorted.isEmpty) return const [];
  final coalition = <String>[sorted.first.key];
  var total = sorted.first.value;
  for (final entry in sorted.skip(1)) {
    if (total >= 50) break;
    if (entry.value < 8) break;
    coalition.add(entry.key);
    total += entry.value;
  }
  return coalition;
}

Map<String, double> shiftFactions(
  Map<String, double> factions,
  Map<String, double> delta,
) {
  final result = <String, double>{...factions};
  for (final entry in delta.entries) {
    result[entry.key] = ((result[entry.key] ?? 50) + entry.value).clamp(
      0.0,
      100.0,
    );
  }
  return result;
}

double factionSupport(CountryState country, String faction) =>
    country.factions[faction] ?? 50;

enum PoliticalAction {
  antiCorruption('Антикоррупционная кампания'),
  elitePatronage('Поддержка элит'),
  publicCampaign('Публичная кампания'),
  securityCrackdown('Силовой порядок'),
  welfarePackage('Социальный пакет');

  const PoliticalAction(this.label);

  final String label;
}

enum PoliticalCrisisResponse {
  reforms('Реформы'),
  crackdown('Силовой ответ'),
  concessions('Уступки обществу');

  const PoliticalCrisisResponse(this.label);

  final String label;
}

class PoliticalActionOutcome {
  const PoliticalActionOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

double politicalActionCostFor(
  WorldState state,
  String countryId,
  PoliticalAction action,
) {
  final country = state.countries[countryId];
  if (country == null) return 0;
  final share = switch (action) {
    PoliticalAction.antiCorruption => 0.0032,
    PoliticalAction.elitePatronage => 0.0020,
    PoliticalAction.publicCampaign => 0.0024,
    PoliticalAction.securityCrackdown => 0.0028,
    PoliticalAction.welfarePackage => 0.0036,
  };
  return math.max(0.001, country.gdp * share);
}

double politicalActionCost(WorldState state, PoliticalAction action) =>
    politicalActionCostFor(state, state.playerCountryId, action);

PoliticalActionOutcome performPoliticalAction(
  WorldState state,
  PoliticalAction action,
) => performPoliticalActionFor(
  state,
  state.playerCountryId,
  action,
  withNews: true,
);

PoliticalActionOutcome performPoliticalActionFor(
  WorldState state,
  String countryId,
  PoliticalAction action, {
  bool withNews = false,
}) {
  final country = state.countries[countryId];
  if (country == null) {
    return PoliticalActionOutcome(
      state: state,
      ok: false,
      message: 'Страна не найдена',
    );
  }
  final cooldownKey = 'politics|$countryId|${action.name}';
  final lastDay = state.warningDays[cooldownKey];
  if (lastDay != null && state.day - lastDay < politicalActionCooldownDays) {
    return PoliticalActionOutcome(
      state: state,
      ok: false,
      message:
          '${action.label} уже проводилась: подождите ещё '
          '${politicalActionCooldownDays - (state.day - lastDay)} дн.',
    );
  }
  final cost = politicalActionCostFor(state, countryId, action);
  if (country.treasury < cost) {
    return PoliticalActionOutcome(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств',
    );
  }

  final updated = switch (action) {
    PoliticalAction.antiCorruption => country.copyWith(
      corruption: (country.corruption - 5).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 3).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 2).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
      factions: shiftFactions(country.factions, {
        'society': 4,
        'business': 2,
        'army': -2,
      }),
    ),
    PoliticalAction.elitePatronage => country.copyWith(
      eliteSupport: (country.eliteSupport + 5).clamp(0.0, 100.0),
      corruption: (country.corruption + 4).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy - 1).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
      factions: shiftFactions(country.factions, {
        'army': 3,
        'business': 2,
        'society': -2,
      }),
    ),
    PoliticalAction.publicCampaign => country.copyWith(
      legitimacy: (country.legitimacy + 3).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 1).clamp(0.0, 100.0),
      corruption: (country.corruption - 1).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
      factions: shiftFactions(country.factions, {
        'society': 4,
        'regions': 2,
        'business': -1,
      }),
    ),
    PoliticalAction.securityCrackdown => country.copyWith(
      stability: (country.stability + 3).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy - 4).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport + 5).clamp(0.0, 100.0),
      corruption: (country.corruption + 2).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
      factions: shiftFactions(country.factions, {
        'army': 8,
        'society': -6,
        'business': -2,
      }),
    ),
    PoliticalAction.welfarePackage => country.copyWith(
      stability: (country.stability + 2).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 3).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 2).clamp(0.0, 100.0),
      treasury: country.treasury - cost,
      factions: shiftFactions(country.factions, {
        'society': 7,
        'regions': 4,
        'business': -4,
        'army': -1,
      }),
    ),
  };

  var next = state.copyWith(
    countries: {...state.countries, countryId: updated},
    warningDays: {...state.warningDays, cooldownKey: state.day},
  );
  if (withNews) {
    next = next.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: action.label,
          body:
              '${updated.name}: ${action.label.toLowerCase()} обошлась в '
              '${cost.toStringAsFixed(2)} млрд.',
          type: 'politics',
          importance: NewsImportance.normal,
        ),
        ...next.news,
      ].take(80).toList(growable: false),
    );
  }
  return PoliticalActionOutcome(
    state: next,
    ok: true,
    message: '${action.label}: выполнено.',
  );
}

const int politicalCrisisCooldownDays = 180;
const int politicalActionCooldownDays = 30;
const int politicalCrisisEscalationDays = 7;
const int politicalCrisisDurationDays = 21;

PoliticalCrisis? politicalCrisisOf(WorldState state, String countryId) {
  for (final crisis in state.crises) {
    if (crisis.countryId == countryId) return crisis;
  }
  return null;
}

double politicalCrisisSeverity(WorldState state, String countryId) =>
    politicalCrisisOf(state, countryId)?.severity ?? 0;

/// Насколько страна близка к политическому кризису: 0–100.
double politicalCrisisPressure(
  WorldState state,
  CountryState country, {
  double? maxUnrest,
}) {
  var pressure = 0.0;
  if (country.legitimacy < 40) pressure += (40 - country.legitimacy) * 1.2;
  if (country.stability < 45) pressure += 45 - country.stability;
  if (country.corruption > 55) pressure += (country.corruption - 55) * 0.6;
  if (country.eliteSupport < 35) pressure += (35 - country.eliteSupport) * 0.9;
  if (state.wars.any((war) => war.involves(country.id))) pressure += 12;
  if (country.civilWar) pressure += 25;
  if (country.revanchism > 50) pressure += (country.revanchism - 50) * 0.12;
  if (country.government == GovernmentType.democracy) pressure -= 6;
  if (country.government == GovernmentType.authoritarian) pressure += 4;
  // Долг, санкции и война — реальные причины уличного недовольства,
  // а не только абстрактная «низкая легитимность».
  if (country.debtRatio > 0.7) pressure += (country.debtRatio - 0.7) * 40;
  final activeSanctions = state.sanctions
      .where(
        (sanction) =>
            sanction.targetId == country.id && sanction.isActiveOn(state.day),
      )
      .length;
  pressure += activeSanctions * 4;
  if (country.treasury <= 0 && country.debtRatio > 0.5) pressure += 8;
  var maxUnrestValue = maxUnrest ?? 0.0;
  if (maxUnrest == null) {
    for (final region in state.regions.values) {
      if (region.ownerId != country.id) continue;
      if (region.unrest > maxUnrestValue) maxUnrestValue = region.unrest;
    }
  }
  if (maxUnrestValue > 60) pressure += (maxUnrestValue - 60) * 0.8;
  return pressure.clamp(0.0, 100.0).toDouble();
}

PoliticalCrisisCause politicalCrisisCauseFor(
  WorldState state,
  CountryState country,
) {
  if (state.wars.any((war) => war.involves(country.id))) {
    return PoliticalCrisisCause.war;
  }
  if (country.corruption >= 60) return PoliticalCrisisCause.corruption;
  if (country.eliteSupport < 30) return PoliticalCrisisCause.repression;
  if (country.legitimacy < 30) return PoliticalCrisisCause.legitimacy;
  for (final region in state.regions.values) {
    if (region.ownerId == country.id && region.unrest >= 70) {
      return PoliticalCrisisCause.separatism;
    }
  }
  return PoliticalCrisisCause.inequality;
}

/// Начать политический кризис вручную: используется тиком и тестами.
WorldState beginPoliticalCrisis(
  WorldState state,
  String countryId, {
  PoliticalCrisisCause? cause,
}) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed) return state;
  if (politicalCrisisOf(state, countryId) != null) return state;

  final pressure = politicalCrisisPressure(state, country);
  final crisis = PoliticalCrisis(
    countryId: countryId,
    startDay: state.day,
    stage: PoliticalCrisisStage.protests,
    severity: pressure.clamp(30.0, 85.0).toDouble(),
    cause: cause ?? politicalCrisisCauseFor(state, country),
  );
  final updated = country.copyWith(lastCrisisDay: state.day);
  var next = state.copyWith(
    countries: {...state.countries, countryId: updated},
    crises: [...state.crises, crisis],
    news: [
      NewsItem(
        day: state.day,
        title: 'Протесты',
        body:
            '${country.name}: ${crisis.cause.label.toLowerCase()} вывела людей '
            'на улицы. Начался политический кризис.',
        type: 'politics',
        importance: NewsImportance.major,
      ),
      ...state.news,
    ].take(80).toList(growable: false),
  );
  if (countryId != state.playerCountryId) {
    next = recordAiDecision(
      next,
      countryId: countryId,
      action: 'crisis',
      summary:
          '${country.name}: протесты из-за '
          '${crisis.cause.label.toLowerCase()}.',
      factors: [
        AiDecisionFactor('Давление кризиса', pressure.round()),
        AiDecisionFactor('Легитимность', -(60 - country.legitimacy).round()),
        AiDecisionFactor('Коррупция', country.corruption.round()),
      ],
    );
  }
  return next;
}

/// Ответ игрока на собственный политический кризис.
WorldState resolvePlayerCrisis(
  WorldState state,
  PoliticalCrisisResponse response,
) {
  final index = state.crises.indexWhere(
    (crisis) => crisis.countryId == state.playerCountryId,
  );
  if (index < 0) return state;
  final crisis = state.crises[index];
  final country = state.countries[state.playerCountryId];
  if (country == null) return state;
  final updated = switch (response) {
    PoliticalCrisisResponse.reforms => country.copyWith(
      legitimacy: (country.legitimacy + 8).clamp(0.0, 100.0),
      corruption: (country.corruption - 7).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 4).clamp(0.0, 100.0),
      stability: (country.stability + 3).clamp(0.0, 100.0),
      factions: shiftFactions(country.factions, {
        'society': 6,
        'business': 3,
        'army': -3,
      }),
      lastCrisisDay: state.day,
    ),
    PoliticalCrisisResponse.crackdown => country.copyWith(
      stability: (country.stability + 6).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy - 7).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport + 8).clamp(0.0, 100.0),
      corruption: (country.corruption + 4).clamp(0.0, 100.0),
      factions: shiftFactions(country.factions, {
        'army': 10,
        'society': -9,
        'business': -2,
      }),
      lastCrisisDay: state.day,
    ),
    PoliticalCrisisResponse.concessions => country.copyWith(
      stability: (country.stability + 4).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 5).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 2).clamp(0.0, 100.0),
      treasury: math.max(0, country.treasury - country.gdp * 0.004),
      factions: shiftFactions(country.factions, {
        'society': 8,
        'regions': 5,
        'business': -3,
      }),
      lastCrisisDay: state.day,
    ),
  };
  final crises = [...state.crises]..removeAt(index);
  return state.copyWith(
    countries: {...state.countries, updated.id: updated},
    crises: crises,
    news: [
      NewsItem(
        day: state.day,
        title: 'Кризис урегулирован',
        body:
            '${country.name}: власть выбрала «${response.label.toLowerCase()}». '
            'Причина кризиса — ${crisis.cause.label.toLowerCase()}.',
        type: 'politics',
        importance: NewsImportance.major,
      ),
      ...state.news,
    ].take(80).toList(growable: false),
  );
}

class CivilWarOutcome {
  const CivilWarOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

/// Ежедневное развитие гражданской войны: повстанцы удерживают регионы,
/// правительство давит их армией, при слабости повстанцы расширяются.
WorldState advanceCivilWar(WorldState state) {
  var regions = <String, RegionState>{...state.regions};
  final countries = <String, CountryState>{...state.countries};
  var news = state.news;
  var changed = false;

  for (final entry in state.countries.entries) {
    final country = entry.value;
    if (!country.civilWar || country.collapsed) continue;
    final rebels = regions.values
        .where((region) => region.ownerId == country.id && region.rebelControl)
        .toList(growable: false);
    if (rebels.isEmpty) {
      countries[country.id] = country.copyWith(
        civilWar: false,
        civilWarDay: -1,
        stability: (country.stability + 3).clamp(0.0, 100.0),
      );
      news = [
        NewsItem(
          day: state.day,
          title: 'Гражданская война завершена',
          body: '${country.name}: повстанцы потеряли последний регион.',
          type: 'politics',
          importance: NewsImportance.major,
          cause: 'Подавление мятежа',
        ),
        ...news,
      ].take(80).toList(growable: false);
      changed = true;
      continue;
    }

    final armyRatio = (country.army / math.max(1, country.population * 5))
        .clamp(0.0, 0.6);
    final governmentStrength =
        (country.stability / 100 * 0.5 + armyRatio * 0.5)
            .clamp(0.15, 0.85)
            .toDouble();
    for (final region in rebels) {
      final roll = random01(
        state.seed,
        state.day,
        'civil-war-battle|${country.id}|${region.id}',
      );
      if (roll < 0.05 + governmentStrength * 0.10) {
        final nextStrength =
            (region.rebelStrength - (4 + governmentStrength * 10)).clamp(
              0.0,
              100.0,
            );
        if (nextStrength <= 0) {
          regions[region.id] = region.copyWith(
            rebelControl: false,
            rebelStrength: 0,
            separatism: (region.separatism - 25).clamp(0.0, 100.0),
            unrest: (region.unrest - 20).clamp(0.0, 100.0),
          );
          countries[country.id] = country.copyWith(
            stability: (country.stability + 1).clamp(0.0, 100.0),
          );
        } else {
          regions[region.id] = region.copyWith(rebelStrength: nextStrength);
        }
        changed = true;
      } else {
        final nextStrength = (region.rebelStrength + 1.5).clamp(0.0, 100.0);
        regions[region.id] = region.copyWith(rebelStrength: nextStrength);
        changed = true;
        if (nextStrength >= 80 &&
            random01(
                  state.seed,
                  state.day,
                  'civil-war-spread|${country.id}|${region.id}',
                ) <
                0.03) {
          for (final neighborId in region.neighbors) {
            final neighbor = regions[neighborId];
            if (neighbor == null ||
                neighbor.ownerId != country.id ||
                neighbor.rebelControl ||
                neighbor.separatism < 55) {
              continue;
            }
            regions[neighborId] = neighbor.copyWith(
              rebelControl: true,
              rebelStrength: 40,
              unrest: 85,
            );
            news = [
              NewsItem(
                day: state.day,
                title: 'Мятеж расширяется',
                body: '${country.name}: повстанцы взяли ${neighbor.name}.',
                type: 'politics',
                importance: NewsImportance.major,
                cause: 'Слабость власти',
              ),
              ...news,
            ].take(80).toList(growable: false);
            break;
          }
        }
      }
    }
  }

  return changed
      ? state.copyWith(regions: regions, countries: countries, news: news)
      : state;
}

/// Подавление мятежа в конкретном регионе за казну.
CivilWarOutcome suppressRebelsFor(
  WorldState state,
  String countryId,
  String regionId,
) {
  final country = state.countries[countryId];
  final region = state.regions[regionId];
  if (country == null || region == null) {
    return CivilWarOutcome(state: state, ok: false, message: 'Регион не найден');
  }
  if (!country.civilWar || !region.rebelControl) {
    return CivilWarOutcome(
      state: state,
      ok: false,
      message: 'В регионе нет активного мятежа',
    );
  }
  final cost = math.max(0.001, country.gdp * 0.002);
  if (country.treasury < cost) {
    return CivilWarOutcome(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств',
    );
  }
  final armyRatio = (country.army / math.max(1, country.population * 5))
      .clamp(0.0, 0.6);
  final damage = (18 + armyRatio * 40 + country.stability * 0.1).clamp(
    18.0,
    60.0,
  );
  final strength = (region.rebelStrength - damage).clamp(0.0, 100.0);
  final nextRegion = strength <= 0
      ? region.copyWith(
          rebelControl: false,
          rebelStrength: 0,
          separatism: (region.separatism - 30).clamp(0.0, 100.0),
          unrest: (region.unrest - 25).clamp(0.0, 100.0),
        )
      : region.copyWith(rebelStrength: strength);
  final next = state.copyWith(
    regions: {...state.regions, regionId: nextRegion},
    countries: {
      ...state.countries,
      countryId: country.copyWith(
        treasury: country.treasury - cost,
        stability: (country.stability + 1).clamp(0.0, 100.0),
      ),
    },
    news: [
      NewsItem(
        day: state.day,
        title: 'Операция против мятежников',
        body:
            '${country.name}: ${region.name}. Сила повстанцев '
            '${nextRegion.rebelStrength.toStringAsFixed(0)}%.',
        type: 'politics',
        importance: NewsImportance.normal,
      ),
      ...state.news,
    ].take(80).toList(growable: false),
  );
  return CivilWarOutcome(
    state: next,
    ok: true,
    message: strength <= 0
        ? 'Регион возвращён под контроль'
        : 'Сила повстанцев снижена',
  );
}

WorldState advanceInternalPolitics(WorldState state) {
  final countries = <String, CountryState>{...state.countries};
  Map<String, RegionState>? regions;
  var news = state.news;
  var crises = <PoliticalCrisis>[...state.crises];
  var decisions = state.aiDecisions;
  var changed = false;
  final electionRoundup = <String>[];
  final separatismByCountry = <String, double>{};
  final maxUnrestByCountry = <String, double>{};
  for (final region in state.regions.values) {
    final current = separatismByCountry[region.ownerId] ?? 0;
    if (region.separatism > current) {
      separatismByCountry[region.ownerId] = region.separatism;
    }
    final unrest = maxUnrestByCountry[region.ownerId] ?? 0;
    if (region.unrest > unrest) {
      maxUnrestByCountry[region.ownerId] = region.unrest;
    }
  }

  for (final entry in state.countries.entries) {
    final country = state.countries[entry.key];
    if (country == null || country.collapsed) continue;

    var atWar = state.wars.any((war) => war.involves(country.id));
    final support = nextPartySupport(country, atWar: atWar);
    final coalition = coalitionForSupport(support);
    var current = country.copyWith(
      partySupport: support,
      coalition: coalition,
    );

    // Гражданская война: крайняя степень сепаратизма и слабости власти.
    if (current.civilWar) {
      final age = state.day - current.civilWarDay;
      if (current.stability > 50 || age >= 180) {
        current = current.copyWith(
          civilWar: false,
          civilWarDay: -1,
          stability: (current.stability + 3).clamp(0.0, 100.0),
        );
        regions ??= {...state.regions};
        for (final region in state.regions.values) {
          if (region.ownerId != current.id || !region.rebelControl) continue;
          regions[region.id] = region.copyWith(
            rebelControl: false,
            rebelStrength: 0,
            separatism: (region.separatism - 25).clamp(0.0, 100.0),
            unrest: (region.unrest - 20).clamp(0.0, 100.0),
          );
        }
        news = [
          NewsItem(
            day: state.day,
            title: 'Гражданская война завершена',
            body:
                '${current.name}: власть восстановила контроль. '
                'Разрушения и беженцы остаются.',
            type: 'politics',
            importance: NewsImportance.major,
            cause: 'Восстановление стабильности',
          ),
          ...news,
        ].take(80).toList(growable: false);
        changed = true;
      }
    } else if ((separatismByCountry[current.id] ?? 0) >= 75 &&
        current.stability < 35 &&
        (current.lastCrisisDay < 0 ||
            state.day - current.lastCrisisDay >= 180)) {
      if (random01(
            state.seed,
            state.day,
            'civil-war|${current.id}',
          ) <
          0.03) {
        current = current.copyWith(
          civilWar: true,
          civilWarDay: state.day,
          lastCrisisDay: state.day,
          stability: (current.stability - 10).clamp(0.0, 100.0),
          legitimacy: (current.legitimacy - 8).clamp(0.0, 100.0),
        );
        regions ??= {...state.regions};
        final owned =
            state.regions.values
                .where((region) => region.ownerId == current.id)
                .toList(growable: false)
              ..sort((a, b) => b.separatism.compareTo(a.separatism));
        final rebelCount = owned
            .where((region) => region.separatism >= 60)
            .length
            .clamp(1, 4);
        for (final region in owned.take(rebelCount)) {
          regions[region.id] = region.copyWith(
            rebelControl: true,
            rebelStrength: 45,
            unrest: 85,
          );
        }
        news = [
          NewsItem(
            day: state.day,
            title: 'Гражданская война',
            body:
                '${current.name}: сепаратистские регионы подняли оружие. '
                'Экономика и армия страны несут тяжёлые потери.',
            type: 'politics',
            importance: NewsImportance.breaking,
            cause: 'Сепаратизм и слабость власти',
          ),
          ...news,
        ].take(80).toList(growable: false);
        changed = true;
      }
    }

    var elite = country.eliteSupport;
    if (country.corruption > 50) elite -= 0.01;
    if (country.corruption < 20) elite += 0.003;
    if (country.legitimacy > 60) elite += 0.005;
    if (country.legitimacy < 30) elite -= 0.01;
    if (country.stability < 35) elite -= 0.01;
    if (country.stability > 70) elite += 0.003;
    if (country.socialShare < 0.08) elite -= 0.005;
    if (country.taxRate > 0.35) elite -= 0.005;
    elite = elite.clamp(0.0, 100.0);
    final factions = <String, double>{
      'army': factionSupport(country, 'army'),
      'business': factionSupport(country, 'business'),
      'society': factionSupport(country, 'society'),
      'regions': factionSupport(country, 'regions'),
    };
    if (country.stability < 35) {
      factions['society'] = factions['society']! - 0.02;
      factions['regions'] = factions['regions']! - 0.02;
    }
    if (country.corruption > 50) {
      factions['business'] = factions['business']! - 0.015;
    }
    if (country.stability > 75) {
      factions['business'] = factions['business']! + 0.006;
    }
    if (state.wars.any((war) => war.involves(country.id))) {
      factions['army'] = factions['army']! + 0.01;
      factions['society'] = factions['society']! - 0.008;
    }
    for (final key in factions.keys.toList(growable: false)) {
      factions[key] = factions[key]!.clamp(0.0, 100.0);
    }
    current = current.copyWith(
      eliteSupport: elite,
      factions: factions,
    );

    if (current.government == GovernmentType.democracy &&
        state.day - current.lastElectionDay >= 365) {
      final election = _runElection(state, current);
      current = election.$1;
      if (current.id == state.playerCountryId || current.gdp >= 1500) {
        news = [election.$2, ...news].take(80).toList(growable: false);
      } else {
        electionRoundup.add(
          '${current.name}: '
          '${election.$2.title == 'Смена власти' ? 'смена власти' : 'власть сохранилась'}',
        );
      }
    }

    var crisisIndex = crises.indexWhere(
      (crisis) => crisis.countryId == current.id,
    );
    var crisis = crisisIndex >= 0 ? crises[crisisIndex] : null;

    // Новый кризис начинается только у ИИ и только при высоком давлении.
    if (crisis == null &&
        (current.lastCrisisDay < 0 ||
            state.day - current.lastCrisisDay >=
                politicalCrisisCooldownDays)) {
      final pressure = politicalCrisisPressure(
        state,
        current,
        maxUnrest: maxUnrestByCountry[current.id] ?? 0,
      );
      if (pressure >= 30) {
        final chance = ((pressure - 22) / 500).clamp(0.0, 0.12);
        if (random01(
              state.seed,
              state.day,
              'crisis-start|${current.id}',
            ) <
            chance) {
          final started = beginPoliticalCrisis(
            state.copyWith(
              countries: {...countries, current.id: current},
              crises: crises,
              news: news,
            ),
            current.id,
          );
          current = started.countries[current.id]!;
          crises = [...started.crises];
          news = started.news;
          decisions = started.aiDecisions;
          crisisIndex = crises.indexWhere(
            (item) => item.countryId == current.id,
          );
          crisis = crisisIndex >= 0 ? crises[crisisIndex] : null;
          changed = true;
        }
      }
    }

    if (crisis != null) {
      final age = state.day - crisis.startDay;
      final pressure = politicalCrisisPressure(
        state,
        current,
        maxUnrest: maxUnrestByCountry[current.id] ?? 0,
      );
      var stage = crisis.stage;
      var severity = (crisis.severity +
              0.3 +
              math.max(0.0, pressure - 40) * 0.02)
          .clamp(0.0, 100.0)
          .toDouble();

      if (stage == PoliticalCrisisStage.protests &&
          age >= politicalCrisisEscalationDays) {
        stage = PoliticalCrisisStage.crisis;
        current = current.copyWith(
          stability: (current.stability - 4).clamp(0.0, 100.0),
          legitimacy: (current.legitimacy - 3).clamp(0.0, 100.0),
          eliteSupport: (current.eliteSupport - 2).clamp(0.0, 100.0),
        );
        news = [
          NewsItem(
            day: state.day,
            title: 'Политический кризис',
            body:
                '${current.name}: протесты переросли в политический кризис. '
                'Причина: ${crisis.cause.label.toLowerCase()}.',
            type: 'politics',
            importance: NewsImportance.major,
          ),
          ...news,
        ].take(80).toList(growable: false);
      }

      final escalated = stage == PoliticalCrisisStage.crisis;
      current = current.copyWith(
        stability: (current.stability - (escalated ? 0.2 : 0.12)).clamp(
          0.0,
          100.0,
        ),
        legitimacy: (current.legitimacy - (escalated ? 0.08 : 0.05)).clamp(
          0.0,
          100.0,
        ),
        eliteSupport: (current.eliteSupport - (escalated ? 0.05 : 0.03)).clamp(
          0.0,
          100.0,
        ),
        corruption: (current.corruption + (escalated ? 0.03 : 0.02)).clamp(
          0.0,
          100.0,
        ),
      );

      regions ??= {...state.regions};
      final unrestGain = escalated ? 0.1 : 0.06;
      for (final region in state.regions.values) {
        if (region.ownerId != current.id) continue;
        regions[region.id] = region.copyWith(
          unrest: (region.unrest + unrestGain).clamp(0.0, 100.0),
        );
      }

      if (current.id == state.playerCountryId &&
          age < 45 &&
          severity > 12) {
        crises[crisisIndex] = crisis.copyWith(
          stage: stage,
          severity: severity,
        );
        changed = true;
        countries[entry.key] = current;
        continue;
      }
      if (age >= politicalCrisisDurationDays || severity <= 12) {
        final resolution = _resolvePoliticalCrisis(
          state,
          current,
          crisis.copyWith(stage: stage, severity: severity),
        );
        current = resolution.$1;
        news = [resolution.$2, ...news].take(80).toList(growable: false);
        crises.removeAt(crisisIndex);
        crisis = null;
        changed = true;
      } else {
        crises[crisisIndex] = crisis.copyWith(
          stage: stage,
          severity: severity,
        );
        changed = true;
      }
    }

    if (crisis == null &&
        current.eliteSupport < 15 &&
        current.legitimacy < 30 &&
        random01(state.seed, state.day, 'coup-risk|${current.id}') < 0.08) {
      current = current.copyWith(
        stability: (current.stability - 12).clamp(0.0, 100.0),
        legitimacy: (current.legitimacy - 10).clamp(0.0, 100.0),
        eliteSupport: (current.eliteSupport - 5).clamp(0.0, 100.0),
        corruption: (current.corruption + 5).clamp(0.0, 100.0),
      );
      news = [
        NewsItem(
          day: state.day,
          title: 'Попытка переворота',
          body:
              '${current.name}: силовики и часть элит попытались '
              'сменить власть. Режим удержался, но потерял контроль.',
          type: 'politics',
          importance: NewsImportance.major,
        ),
        ...news,
      ].take(80).toList(growable: false);
    }

    // ИИ реагирует на политические проблемы; в кризис — активнее.
    final actionChance = crisis == null ? 0.06 : 0.30;
    if (current.id != state.playerCountryId &&
        random01(state.seed, state.day, 'ai-politics|${current.id}') <
            actionChance) {
      final action = _chooseAiPoliticalAction(current, crisis);
      if (action != null) {
        final actionState = state.copyWith(
          countries: {...countries, current.id: current},
        );
        final outcome = performPoliticalActionFor(
          actionState,
          current.id,
          action,
        );
        if (outcome.ok) {
          final logged = recordAiDecision(
            outcome.state,
            countryId: current.id,
            action: 'politics',
            summary: '${current.name}: ${action.label.toLowerCase()}.',
            factors: [
              AiDecisionFactor('Стабильность', current.stability.round()),
              AiDecisionFactor('Коррупция', current.corruption.round()),
              if (crisis != null)
                AiDecisionFactor('Кризис', crisis.severity.round()),
            ],
          );
          current = logged.countries[current.id]!;
          decisions = logged.aiDecisions;
          changed = true;
        }
      }
    }

    if (current.eliteSupport != country.eliteSupport ||
        current.stability != country.stability ||
        current.legitimacy != country.legitimacy ||
        current.corruption != country.corruption ||
        current.leader != country.leader ||
        current.factions != country.factions ||
        current.lastElectionDay != country.lastElectionDay ||
        current.lastCrisisDay != country.lastCrisisDay) {
      countries[entry.key] = current;
      changed = true;
    }
  }

  if (electionRoundup.isNotEmpty) {
    final changes = electionRoundup
        .where((item) => item.contains('смена власти'))
        .toList(growable: false);
    final detail = changes.isEmpty
        ? 'Правящие силы сохранили большинство.'
        : 'Смена власти: ${changes.take(5).join('; ')}'
              '${changes.length > 5 ? ' и др.' : ''}.';
    news = [
      NewsItem(
        day: state.day,
        title: 'Выборы в мире',
        body:
            'Выборы прошли в ${electionRoundup.length} странах. $detail',
        type: 'politics',
        importance: NewsImportance.normal,
      ),
      ...news,
    ].take(80).toList(growable: false);
    changed = true;
  }

  return changed
      ? state.copyWith(
          countries: countries,
          regions: regions,
          news: news,
          crises: crises,
          aiDecisions: decisions,
        )
      : state;
}

PoliticalAction? _chooseAiPoliticalAction(
  CountryState country,
  PoliticalCrisis? crisis,
) {
  if (crisis != null) return _crisisAction(crisis);
  final army = factionSupport(country, 'army');
  final business = factionSupport(country, 'business');
  final society = factionSupport(country, 'society');
  final regions = factionSupport(country, 'regions');
  if (country.leader.trait == LeaderTrait.general && society < 45) {
    return PoliticalAction.securityCrackdown;
  }
  if (society < 35 || regions < 35) return PoliticalAction.welfarePackage;
  if (business < 35 || country.corruption > 55) {
    return PoliticalAction.antiCorruption;
  }
  if (army < 30) return PoliticalAction.elitePatronage;
  if (country.legitimacy < 40) return PoliticalAction.publicCampaign;
  return null;
}

PoliticalAction _crisisAction(PoliticalCrisis crisis) {
  return switch (crisis.cause) {
    PoliticalCrisisCause.corruption => PoliticalAction.antiCorruption,
    PoliticalCrisisCause.repression => PoliticalAction.elitePatronage,
    _ => PoliticalAction.publicCampaign,
  };
}

(CountryState, NewsItem) _resolvePoliticalCrisis(
  WorldState state,
  CountryState country,
  PoliticalCrisis crisis,
) {
  if (country.government == GovernmentType.democracy) {
    final election = _runElection(state, country);
    return (
      election.$1.copyWith(lastCrisisDay: state.day),
      NewsItem(
        day: state.day,
        title: 'Досрочные выборы',
        body:
            '${country.name}: на фоне кризиса прошли досрочные выборы. '
            '${election.$2.body}',
        type: 'politics',
        importance: NewsImportance.major,
      ),
    );
  }

  if (country.government == GovernmentType.authoritarian) {
    final coup =
        crisis.severity >= 80 &&
        country.eliteSupport < 20 &&
        random01(state.seed, state.day, 'crisis-coup|${country.id}') < 0.35;
    if (coup) {
      final leader = leaderFor(
        country.id,
        country.government,
        day: state.day,
        salt: 7,
        previous: country.leader,
      ).copyWith(trait: LeaderTrait.general, party: 'Военный совет');
      return (
        country.copyWith(
          stability: (country.stability - 12).clamp(0.0, 100.0),
          legitimacy: 35,
          eliteSupport: 45,
          corruption: (country.corruption + 8).clamp(0.0, 100.0),
          leader: leader,
          factions: shiftFactions(country.factions, {
            'army': 15,
            'society': -10,
            'business': -5,
          }),
          lastCrisisDay: state.day,
        ),
        NewsItem(
          day: state.day,
          title: 'Переворот',
          body:
              '${country.name}: на фоне кризиса силовики отстранили власть. '
              'Новый лидер — ${leader.displayName}.',
          type: 'politics',
          importance: NewsImportance.major,
        ),
      );
    }
    return (
      country.copyWith(
        stability: (country.stability - 5).clamp(0.0, 100.0),
        legitimacy: (country.legitimacy - 3).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport + 3).clamp(0.0, 100.0),
        corruption: (country.corruption + 4).clamp(0.0, 100.0),
        lastCrisisDay: state.day,
      ),
      NewsItem(
        day: state.day,
        title: 'Разгон протестов',
        body:
            '${country.name}: власть подавила протесты силой. '
            'Порядок восстановлен ценой доверия.',
        type: 'politics',
        importance: NewsImportance.major,
      ),
    );
  }

  return (
    country.copyWith(
      stability: (country.stability + 4).clamp(0.0, 100.0),
      legitimacy: (country.legitimacy + 8).clamp(0.0, 100.0),
      corruption: (country.corruption - 5).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport - 3).clamp(0.0, 100.0),
      lastCrisisDay: state.day,
    ),
    NewsItem(
      day: state.day,
      title: 'Реформы',
      body:
          '${country.name}: власть пошла на уступки и объявила реформы. '
          'Кризис пошёл на спад.',
      type: 'politics',
      importance: NewsImportance.major,
    ),
  );
}

(CountryState, NewsItem) _runElection(WorldState state, CountryState country) {
  final mood = randomInt(
    state.seed,
    state.day,
    'election|${country.id}',
    -10,
    10,
  );
  final score =
      country.legitimacy * 0.45 +
      country.eliteSupport * 0.30 +
      (100 - country.corruption) * 0.15 +
      (country.stability - 50) * 0.10 +
      mood;
  final support = country.partySupport.isEmpty
      ? nextPartySupport(country, atWar: false)
      : country.partySupport;
  final sorted = support.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final top = sorted.isEmpty
      ? PoliticalParty.order
      : PoliticalParty.fromCode(sorted.first.key);
  final coalition = coalitionForSupport(support);
  if (score >= 50) {
    final leader = country.leader.isEmpty
        ? leaderFor(country.id, country.government, day: state.day)
        : country.leader;
    return (
      country.copyWith(
        lastElectionDay: state.day,
        legitimacy: (country.legitimacy + 3).clamp(0.0, 100.0),
        eliteSupport: (country.eliteSupport + 3).clamp(0.0, 100.0),
        stability: (country.stability + 2).clamp(0.0, 100.0),
        leader: leader.copyWith(party: top.label),
        coalition: coalition,
        partySupport: support,
        factions: shiftFactions(country.factions, {
          'society': 2,
          'business': 1,
          'army': -0.5,
        }),
      ),
      NewsItem(
        day: state.day,
        title: 'Выборы',
        body:
            '${country.name}: партия «${top.label}» сохранила большинство. '
            'Лидер — ${leader.displayName}.',
        type: 'politics',
        importance: NewsImportance.normal,
        cause: 'Очередные выборы',
      ),
    );
  }
  final leader = leaderFor(
    country.id,
    country.government,
    day: state.day,
    salt: 3,
    previous: country.leader,
  );
  return (
    country.copyWith(
      lastElectionDay: state.day,
      legitimacy: (country.legitimacy * 0.5 + 45).clamp(0.0, 100.0),
      eliteSupport: (country.eliteSupport + 5).clamp(0.0, 100.0),
      corruption: (country.corruption - 4).clamp(0.0, 100.0),
      stability: (country.stability - 2).clamp(0.0, 100.0),
      leader: leader.copyWith(party: top.label),
      coalition: coalition,
      partySupport: support,
      factions: shiftFactions(country.factions, {
        'society': 4,
        'business': -1,
        'army': -1,
      }),
    ),
    NewsItem(
      day: state.day,
      title: 'Смена власти',
      body:
          '${country.name}: оппозиция победила на выборах. '
          'Новая правящая партия — «${top.label}», '
          'лидер — ${leader.displayName}.',
      type: 'politics',
      importance: NewsImportance.major,
      cause: 'Выборы и потеря доверия',
    ),
  );
}
