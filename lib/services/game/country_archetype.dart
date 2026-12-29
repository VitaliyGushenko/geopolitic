import 'package:geopolitica_sim/geopolitica_sim.dart' show isLandlockedCountryId;

/// Страновой архетип: стартовая роль страны и советы к ней.
///
/// Архетип не добавляет новых правил: он объясняет, какая стратегия уже
/// заложена в географии, экономике и дипломатии страны.
class CountryArchetype {
  const CountryArchetype({
    required this.code,
    required this.title,
    required this.goal,
    required this.bonus,
    required this.risk,
    required this.advice,
  });

  final String code;
  final String title;
  final String goal;
  final String bonus;
  final String risk;
  final List<String> advice;

  static const _petroStates = {
    'SAU',
    'RUS',
    'IRN',
    'IRQ',
    'NGA',
    'VEN',
    'KWT',
    'QAT',
    'ARE',
    'AZE',
    'KAZ',
    'DZA',
    'LBY',
    'BRN',
    'TTO',
    'OMN',
  };

  static const _techStates = {
    'USA',
    'CHN',
    'JPN',
    'DEU',
    'KOR',
    'TWN',
    'CHE',
    'SWE',
    'ISR',
    'FIN',
    'SGP',
    'NLD',
  };

  static const _islandStates = {
    'GBR',
    'JPN',
    'AUS',
    'IDN',
    'PHL',
    'NZL',
    'ISL',
    'IRL',
    'LKA',
    'CUB',
    'MDG',
    'TWN',
    'SGP',
    'CYP',
    'MLT',
    'JAM',
    'HTI',
    'DOM',
  };

  static const _guarantors = {'USA', 'GBR', 'FRA', 'DEU', 'JPN', 'AUS', 'CAN'};

  static const _revanchists = {'RUS', 'TUR', 'HUN', 'SRB', 'PRK', 'IRN', 'ARG'};

  /// [gdp] — ВВП в миллиардах, [population] — население в миллионах.
  /// [government] — код профиля ('democracy', 'authoritarian', 'hybrid');
  /// пустая строка допустима для старых вызовов и тестовых карт.
  static CountryArchetype of({
    required String id,
    required double gdp,
    required double population,
    required String continent,
    required int regions,
    String government = '',
  }) {
    if (_petroStates.contains(id)) {
      return const CountryArchetype(
        code: 'petro',
        title: 'Петрогосударство',
        goal: 'Пережить колебания цен и построить запас прочности.',
        bonus: 'Ресурсный экспорт даёт сильный стартовый бюджет.',
        risk: 'Зависимость от сырья: падение цен бьёт по казне и элитам.',
        advice: [
          'Держи подушку в казне не меньше годовых расходов.',
          'Вкладывай в инфраструктуру и отрасли вне сырья.',
          'Не ссорься сразу со всеми покупателями ресурсов.',
        ],
      );
    }
    // Гаранты проверяются раньше tech/island, иначе США, Британия, Германия,
    // Япония и Австралия никогда не получают этот архетип.
    if (_guarantors.contains(id)) {
      return const CountryArchetype(
        code: 'guarantor',
        title: 'Страна-гарант',
        goal: 'Поддержать порядок и не утонуть в чужих конфликтах.',
        bonus: 'Сильный стартовый вес в дипломатии.',
        risk: 'Обязательства перед союзниками тянут в войны.',
        advice: [
          'Выбирай союзников, а не собирай всех подряд.',
          'Держи резерв влияния на кризисы.',
          'Не входи в войну без ясной цели.',
        ],
      );
    }
    if (_techStates.contains(id)) {
      return const CountryArchetype(
        code: 'tech',
        title: 'Технологическая держава',
        goal: 'Удержать лидерство по технологиям и влиянию.',
        bonus: 'Сильная экономика и быстрый рост технологий.',
        risk: 'Дорогая армия и высокие ожидания элит.',
        advice: [
          'Не режь исследования ради сиюминутной стабильности.',
          'Строй союзы с поставщиками ресурсов.',
          'Следи за долгом: рост экономики не бесконечен.',
        ],
      );
    }
    if (_islandStates.contains(id)) {
      return const CountryArchetype(
        code: 'island',
        title: 'Островная держава',
        goal: 'Защитить морские рубежи и торговые пути.',
        bonus: 'Меньше сухопутных соседей и фронтов.',
        risk: 'Дорогая логистика и зависимость от морской торговли.',
        advice: [
          'Развивай флот и береговую оборону.',
          'Ищи союзников на континенте, а не только рядом.',
          'Не распыляй армию по далёким театрам.',
        ],
      );
    }
    if (isLandlockedCountryId(id)) {
      return const CountryArchetype(
        code: 'landlocked',
        title: 'Страна без выхода к морю',
        goal: 'Пробиться к рынкам через соседей и союзы.',
        bonus: 'Сухопутные границы проще оборонять.',
        risk: 'Торговля зависит от доброй воли соседей.',
        advice: [
          'Заключай торговые и транзитные соглашения.',
          'Держи хорошие отношения хотя бы с одним соседом.',
          'Не начинай войну на два фронта.',
        ],
      );
    }
    if (_revanchists.contains(id)) {
      return const CountryArchetype(
        code: 'revanchist',
        title: 'Страна-реваншист',
        goal: 'Вернуть утраченное влияние, не разрушив экономику.',
        bonus: 'Высокая поддержка сильной руки и армии.',
        risk: 'Реваншизм растёт быстрее, чем возможности.',
        advice: [
          'Сначала укрепи экономику, потом требуй реванша.',
          'Используй дипломатию для раскола противников.',
          'Следи за стабильностью: война быстро утомляет.',
        ],
      );
    }
    if (gdp < 400 && population < 40 && regions <= 5) {
      return const CountryArchetype(
        code: 'smallTrade',
        title: 'Малая торговая страна',
        goal: 'Выжить за счёт торговли и союзов.',
        bonus: 'Гибкость и низкая цена ошибки.',
        risk: 'Мало ресурсов и армии для большой войны.',
        advice: [
          'Открой торговые соглашения с крупными рынками.',
          'Не ввязывайся в чужие войны.',
          'Инвестируй в технологии и инфраструктуру.',
        ],
      );
    }
    if (gdp >= 800 && regions >= 8) {
      return const CountryArchetype(
        code: 'continental',
        title: 'Континентальная держава',
        goal: 'Стать центром силы на своём континенте.',
        bonus: 'Большая экономика, армия и рынок.',
        risk: 'Много границ и обязательств одновременно.',
        advice: [
          'Определи один главный фронт, а не пять.',
          'Держи союзников на флангах.',
          'Следи за долгом и стоимостью армии.',
        ],
      );
    }
    if ((continent == 'Africa' || continent == 'South America') &&
        (government.isEmpty ||
            government == 'democracy' ||
            government == 'hybrid')) {
      return const CountryArchetype(
        code: 'youngDemocracy',
        title: 'Молодая демократия',
        goal: 'Укрепить институты и выйти из бедности.',
        bonus: 'Быстрый рост с низкой базы.',
        risk: 'Слабая стабильность и давление элит.',
        advice: [
          'Вкладывай в инфраструктуру и образование.',
          'Не повышай налоги резко: люди ответят недовольством.',
          'Ищи внешнюю помощь и торговых партнёров.',
        ],
      );
    }
    return const CountryArchetype(
      code: 'middlePower',
      title: 'Средняя держава',
      goal: 'Найти нишу и войти в региональную элиту.',
      bonus: 'Достаточный ресурс для любой стратегии.',
      risk: 'Легко застрять между крупными игроками.',
      advice: [
        'Выбери одну специализацию: торговля, армия или технологии.',
        'Не ссорься с более сильным соседом без союзника.',
        'Следи за целью партии и не распыляйся.',
      ],
    );
  }
}
