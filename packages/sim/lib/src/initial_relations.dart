/// Стартовые отношения между странами.
///
/// Значения не хранятся в сейве для каждой пары: `relationBetween` берёт
/// базовое значение отсюда, пока игрок или событие не изменили отношения.
library;

class _Bloc {
  const _Bloc(this.value, this.members);

  final int value;
  final Set<String> members;
}

class _HostileBlocs {
  const _HostileBlocs(this.a, this.b, this.value);

  final Set<String> a;
  final Set<String> b;
  final int value;
}

class _Pair {
  const _Pair(this.a, this.b, this.value);

  final String a;
  final String b;
  final int value;
}

const List<_Bloc> _blocs = [
  _Bloc(62, {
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
    'TUR',
    'GRC',
    'POL',
    'CZE',
    'SVK',
    'HUN',
    'ROU',
    'BGR',
    'EST',
    'LVA',
    'LTU',
    'SVN',
    'HRV',
    'ALB',
    'MNE',
    'MKD',
    'FIN',
    'SWE',
  }),
  _Bloc(58, {
    'AUT',
    'BEL',
    'BGR',
    'HRV',
    'CYP',
    'CZE',
    'DNK',
    'EST',
    'FIN',
    'FRA',
    'DEU',
    'GRC',
    'HUN',
    'IRL',
    'ITA',
    'LVA',
    'LTU',
    'LUX',
    'MLT',
    'NLD',
    'POL',
    'PRT',
    'ROU',
    'SVK',
    'SVN',
    'ESP',
    'SWE',
  }),
  _Bloc(55, {
    'AUT',
    'BEL',
    'BGR',
    'HRV',
    'CYP',
    'CZE',
    'DNK',
    'EST',
    'FIN',
    'FRA',
    'DEU',
    'GRC',
    'HUN',
    'IRL',
    'ITA',
    'LVA',
    'LTU',
    'LUX',
    'MLT',
    'NLD',
    'POL',
    'PRT',
    'ROU',
    'SVK',
    'SVN',
    'ESP',
    'SWE',
    'ISL',
    'LIE',
    'NOR',
  }),
  _Bloc(55, {'RUS', 'BLR', 'KAZ', 'ARM', 'KGZ', 'TJK'}),
  _Bloc(62, {'SAU', 'ARE', 'QAT', 'KWT', 'BHR', 'OMN'}),
  _Bloc(42, {
    'IDN',
    'MYS',
    'PHL',
    'SGP',
    'THA',
    'VNM',
    'LAO',
    'KHM',
    'MMR',
    'BRN',
    'TLS',
  }),
  _Bloc(50, {'ARG', 'BRA', 'PRY', 'URY'}),
  _Bloc(75, {'USA', 'GBR', 'CAN', 'AUS', 'NZL'}),
  _Bloc(72, {'CAN', 'GBR', 'AUS', 'NZL'}),
  _Bloc(60, {'USA', 'JPN', 'IND', 'AUS'}),
  _Bloc(48, {
    'USA',
    'GBR',
    'CAN',
    'AUS',
    'NZL',
    'JPN',
    'KOR',
    'PHL',
    'THA',
    'ISR',
  }),
  _Bloc(68, {'DNK', 'NOR', 'SWE', 'FIN', 'ISL'}),
  _Bloc(70, {'EST', 'LVA', 'LTU'}),
  _Bloc(55, {'POL', 'CZE', 'SVK', 'HUN'}),
  _Bloc(55, {'TUR', 'AZE', 'KAZ', 'KGZ', 'UZB', 'TKM'}),
  _Bloc(30, {
    'DZA',
    'BHR',
    'COM',
    'DJI',
    'EGY',
    'IRQ',
    'JOR',
    'KWT',
    'LBN',
    'LBY',
    'MRT',
    'MAR',
    'OMN',
    'PSX',
    'QAT',
    'SAU',
    'SOM',
    'SDN',
    'SYR',
    'TUN',
    'ARE',
    'YEM',
  }),
  _Bloc(15, {
    'DZA',
    'AGO',
    'BEN',
    'BWA',
    'BFA',
    'BDI',
    'CMR',
    'CPV',
    'CAF',
    'TCD',
    'COM',
    'COG',
    'COD',
    'CIV',
    'DJI',
    'EGY',
    'GNQ',
    'ERI',
    'SWZ',
    'ETH',
    'GAB',
    'GMB',
    'GHA',
    'GIN',
    'GNB',
    'KEN',
    'LSO',
    'LBR',
    'LBY',
    'MDG',
    'MWI',
    'MLI',
    'MRT',
    'MUS',
    'MAR',
    'MOZ',
    'NAM',
    'NER',
    'NGA',
    'RWA',
    'STP',
    'SEN',
    'SYC',
    'SLE',
    'SOM',
    'ZAF',
    'SDS',
    'SDN',
    'TZA',
    'TGO',
    'TUN',
    'UGA',
    'ZMB',
    'ZWE',
    'SAH',
  }),
  _Bloc(22, {
    'GBR',
    'CAN',
    'AUS',
    'NZL',
    'IND',
    'PAK',
    'BGD',
    'LKA',
    'NPL',
    'ZAF',
    'NGA',
    'GHA',
    'KEN',
    'TZA',
    'UGA',
    'ZMB',
    'ZWE',
    'BWA',
    'NAM',
    'MOZ',
    'CYP',
    'MLT',
    'SGP',
    'MYS',
    'BRN',
    'LSO',
    'SWZ',
    'FJI',
    'PNG',
    'SLB',
    'VUT',
    'WSM',
    'TON',
    'KIR',
    'TUV',
    'NRU',
    'MDV',
    'MUS',
    'SYC',
    'SLE',
    'GMB',
  }),
  _Bloc(58, {'USA', 'GBR', 'FRA', 'DEU', 'ITA', 'JPN', 'CAN'}),
  _Bloc(35, {'BRA', 'RUS', 'IND', 'CHN', 'ZAF', 'EGY', 'ETH', 'IRN', 'ARE'}),
  _Bloc(35, {'CHN', 'RUS', 'KAZ', 'KGZ', 'TJK', 'UZB', 'IND', 'PAK', 'IRN'}),
  _Bloc(30, {
    'DZA',
    'AGO',
    'COG',
    'EGY',
    'GNQ',
    'GAB',
    'IRN',
    'IRQ',
    'KWT',
    'LBY',
    'NGA',
    'SAU',
    'ARE',
    'VEN',
  }),
  _Bloc(60, {'MLI', 'BFA', 'NER'}),
  _Bloc(45, {'KEN', 'TZA', 'UGA', 'RWA', 'BDI', 'SDS'}),
  _Bloc(45, {'KAZ', 'KGZ', 'TJK', 'UZB', 'TKM'}),
  _Bloc(32, {
    'AUS',
    'NZL',
    'FJI',
    'PNG',
    'SLB',
    'VUT',
    'WSM',
    'TON',
    'KIR',
    'TUV',
    'NRU',
    'PLW',
    'FSM',
    'MHL',
    'COK',
    'NIU',
  }),
];

const Set<String> _west = {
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
  'TUR',
  'GRC',
  'POL',
  'CZE',
  'SVK',
  'HUN',
  'ROU',
  'BGR',
  'EST',
  'LVA',
  'LTU',
  'SVN',
  'HRV',
  'ALB',
  'MNE',
  'MKD',
  'FIN',
  'SWE',
  'AUS',
  'NZL',
  'JPN',
  'KOR',
  'PHL',
  'THA',
  'ISR',
  'UKR',
  'TWN',
};

const List<_HostileBlocs> _hostile = [
  _HostileBlocs(
    {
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
      'TUR',
      'GRC',
      'POL',
      'CZE',
      'SVK',
      'HUN',
      'ROU',
      'BGR',
      'EST',
      'LVA',
      'LTU',
      'SVN',
      'HRV',
      'ALB',
      'MNE',
      'MKD',
      'FIN',
      'SWE',
    },
    {'RUS', 'BLR', 'KAZ', 'ARM', 'KGZ', 'TJK'},
    -35,
  ),
  _HostileBlocs(_west, {'RUS', 'BLR', 'SYR', 'PRK'}, -40),
  _HostileBlocs({'SAU', 'ARE', 'QAT', 'KWT', 'BHR', 'OMN'}, {'IRN'}, -35),
  _HostileBlocs(
    {'ISR'},
    {
      'DZA',
      'BHR',
      'COM',
      'DJI',
      'EGY',
      'IRQ',
      'JOR',
      'KWT',
      'LBN',
      'LBY',
      'MRT',
      'MAR',
      'OMN',
      'PSX',
      'QAT',
      'SAU',
      'SOM',
      'SDN',
      'SYR',
      'TUN',
      'ARE',
      'YEM',
    },
    -35,
  ),
];

const List<_Pair> _pairs = [
  // Ближайшие союзники и партнёры.
  _Pair('USA', 'ISR', 80),
  _Pair('USA', 'JPN', 75),
  _Pair('USA', 'KOR', 75),
  _Pair('USA', 'PHL', 65),
  _Pair('USA', 'THA', 55),
  _Pair('USA', 'MEX', 55),
  _Pair('USA', 'IND', 45),
  _Pair('USA', 'VNM', 35),
  _Pair('USA', 'TWN', 50),
  _Pair('USA', 'SAU', 45),
  _Pair('USA', 'ARE', 45),
  _Pair('USA', 'QAT', 40),
  _Pair('USA', 'KWT', 40),
  _Pair('USA', 'BHR', 40),
  _Pair('USA', 'EGY', 35),
  _Pair('USA', 'JOR', 40),
  _Pair('USA', 'UKR', 55),
  _Pair('USA', 'POL', 60),
  _Pair('USA', 'BRA', 30),
  _Pair('USA', 'TUR', 15),
  _Pair('GBR', 'UKR', 65),
  _Pair('GBR', 'POL', 55),
  _Pair('POL', 'UKR', 75),
  _Pair('DEU', 'UKR', 55),
  _Pair('FRA', 'UKR', 55),
  _Pair('CAN', 'UKR', 55),
  _Pair('GRC', 'CYP', 75),
  _Pair('GRC', 'EGY', 45),
  _Pair('GRC', 'ISR', 40),
  _Pair('JPN', 'KOR', 40),
  _Pair('JPN', 'AUS', 55),
  _Pair('JPN', 'PHL', 50),
  _Pair('JPN', 'VNM', 40),
  _Pair('JPN', 'TWN', 45),
  _Pair('KOR', 'AUS', 45),
  _Pair('AUS', 'NZL', 85),
  _Pair('AUS', 'JPN', 55),
  _Pair('AUS', 'KOR', 45),
  _Pair('AUS', 'IDN', 45),
  _Pair('AUS', 'PNG', 55),
  _Pair('AUS', 'FJI', 45),
  _Pair('IND', 'JPN', 55),
  _Pair('IND', 'AUS', 45),
  _Pair('IND', 'FRA', 45),
  _Pair('IND', 'GBR', 40),
  _Pair('IND', 'ISR', 40),
  _Pair('IND', 'ARE', 40),
  _Pair('IND', 'SAU', 35),
  _Pair('IND', 'BRA', 35),
  _Pair('IND', 'ZAF', 35),

  // Россия и её партнёры.
  _Pair('RUS', 'BLR', 85),
  _Pair('RUS', 'CHN', 65),
  _Pair('RUS', 'IND', 55),
  _Pair('RUS', 'IRN', 55),
  _Pair('RUS', 'PRK', 45),
  _Pair('RUS', 'SYR', 55),
  _Pair('RUS', 'VEN', 50),
  _Pair('RUS', 'CUB', 50),
  _Pair('RUS', 'NIC', 45),
  _Pair('RUS', 'KAZ', 60),
  _Pair('RUS', 'ARM', 20),
  _Pair('RUS', 'UZB', 40),
  _Pair('RUS', 'TKM', 35),
  _Pair('RUS', 'TJK', 55),
  _Pair('RUS', 'KGZ', 55),
  _Pair('RUS', 'MNG', 45),
  _Pair('BLR', 'CHN', 45),
  _Pair('SRB', 'RUS', 45),
  _Pair('SRB', 'CHN', 45),

  // Китай и его партнёры.
  _Pair('CHN', 'PAK', 75),
  _Pair('CHN', 'IRN', 50),
  _Pair('CHN', 'PRK', 55),
  _Pair('CHN', 'LAO', 50),
  _Pair('CHN', 'KHM', 45),
  _Pair('CHN', 'MMR', 40),
  _Pair('CHN', 'SRB', 45),
  _Pair('CHN', 'VEN', 45),
  _Pair('CHN', 'CUB', 40),
  _Pair('CHN', 'EGY', 35),
  _Pair('CHN', 'SAU', 35),
  _Pair('CHN', 'ARE', 35),
  _Pair('CHN', 'BRA', 35),
  _Pair('CHN', 'ZAF', 40),
  _Pair('CHN', 'MNG', 45),

  // Ближний Восток и Африка.
  _Pair('TUR', 'AZE', 80),
  _Pair('TUR', 'PAK', 55),
  _Pair('TUR', 'QAT', 50),
  _Pair('TUR', 'LBY', 35),
  _Pair('TUR', 'UKR', 45),
  _Pair('TUR', 'RUS', 15),
  _Pair('AZE', 'ISR', 55),
  _Pair('ISR', 'ARE', 45),
  _Pair('ISR', 'BHR', 40),
  _Pair('ISR', 'MAR', 35),
  _Pair('ISR', 'EGY', 25),
  _Pair('ISR', 'JOR', 30),
  _Pair('SAU', 'ARE', 65),
  _Pair('SAU', 'EGY', 55),
  _Pair('SAU', 'PAK', 55),
  _Pair('SAU', 'RUS', 25),
  _Pair('ARE', 'IND', 40),
  _Pair('IRN', 'SYR', 60),
  _Pair('IRN', 'VEN', 50),
  _Pair('IRN', 'CUB', 45),
  _Pair('IRN', 'PRK', 40),
  _Pair('IRN', 'PAK', 30),
  _Pair('NGA', 'GHA', 50),
  _Pair('NGA', 'ZAF', 35),
  _Pair('ZAF', 'NAM', 45),
  _Pair('ZAF', 'BWA', 45),
  _Pair('KEN', 'TZA', 45),
  _Pair('KEN', 'UGA', 45),
  _Pair('RWA', 'UGA', 35),
  _Pair('ETH', 'DJI', 35),
  _Pair('ETH', 'SOM', 20),

  // Латинская Америка.
  _Pair('BRA', 'ARG', 55),
  _Pair('BRA', 'URY', 55),
  _Pair('BRA', 'PRY', 50),
  _Pair('ARG', 'URY', 60),
  _Pair('ARG', 'PRY', 45),
  _Pair('MEX', 'CAN', 55),
  _Pair('CUB', 'VEN', 60),
  _Pair('CUB', 'NIC', 55),
  _Pair('VEN', 'NIC', 55),
  _Pair('VEN', 'BOL', 50),

  // Азия и Океания.
  _Pair('IDN', 'MYS', 40),
  _Pair('IDN', 'SGP', 45),
  _Pair('IDN', 'VNM', 30),
  _Pair('MYS', 'SGP', 55),
  _Pair('THA', 'VNM', 30),
  _Pair('KAZ', 'UZB', 55),
  _Pair('KAZ', 'KGZ', 55),
  _Pair('UZB', 'TJK', 40),
  _Pair('UZB', 'TKM', 40),

  // Известные конфликты и соперничества.
  _Pair('USA', 'RUS', -65),
  _Pair('USA', 'CHN', -40),
  _Pair('USA', 'IRN', -75),
  _Pair('USA', 'PRK', -85),
  _Pair('USA', 'SYR', -70),
  _Pair('USA', 'CUB', -60),
  _Pair('USA', 'VEN', -55),
  _Pair('USA', 'BLR', -55),
  _Pair('USA', 'AFG', -40),
  _Pair('USA', 'PAK', -10),
  _Pair('RUS', 'UKR', -95),
  _Pair('RUS', 'GBR', -65),
  _Pair('RUS', 'POL', -60),
  _Pair('RUS', 'EST', -60),
  _Pair('RUS', 'LVA', -60),
  _Pair('RUS', 'LTU', -60),
  _Pair('RUS', 'GEO', -55),
  _Pair('RUS', 'MDA', -40),
  _Pair('RUS', 'FIN', -35),
  _Pair('RUS', 'SWE', -35),
  _Pair('RUS', 'NOR', -30),
  _Pair('RUS', 'JPN', -35),
  _Pair('RUS', 'KOR', -25),
  _Pair('RUS', 'AUS', -35),
  _Pair('RUS', 'CAN', -40),
  _Pair('RUS', 'CZE', -45),
  _Pair('RUS', 'SVK', -25),
  _Pair('RUS', 'HUN', -15),
  _Pair('CHN', 'TWN', -70),
  _Pair('CHN', 'IND', -45),
  _Pair('CHN', 'JPN', -35),
  _Pair('CHN', 'PHL', -30),
  _Pair('CHN', 'VNM', -25),
  _Pair('CHN', 'AUS', -25),
  _Pair('CHN', 'CAN', -25),
  _Pair('CHN', 'GBR', -20),
  _Pair('CHN', 'KOR', -20),
  _Pair('CHN', 'LTU', -25),
  _Pair('CHN', 'CZE', -20),
  _Pair('IND', 'PAK', -80),
  _Pair('ISR', 'IRN', -95),
  _Pair('ISR', 'PSX', -90),
  _Pair('ISR', 'LBN', -70),
  _Pair('ISR', 'SYR', -75),
  _Pair('ISR', 'YEM', -60),
  _Pair('ISR', 'DZA', -50),
  _Pair('ISR', 'TUN', -35),
  _Pair('ISR', 'LBY', -50),
  _Pair('ISR', 'AFG', -60),
  _Pair('IRN', 'SAU', -55),
  _Pair('IRN', 'ARE', -35),
  _Pair('IRN', 'BHR', -40),
  _Pair('IRN', 'KWT', -25),
  _Pair('TUR', 'GRC', -35),
  _Pair('TUR', 'ARM', -45),
  _Pair('TUR', 'CYP', -45),
  _Pair('TUR', 'SYR', -50),
  _Pair('TUR', 'IRQ', -20),
  _Pair('ARM', 'AZE', -80),
  _Pair('KOR', 'PRK', -75),
  _Pair('JPN', 'PRK', -65),
  _Pair('UKR', 'BLR', -60),
  _Pair('SRB', 'KOS', -70),
  _Pair('MAR', 'DZA', -35),
  _Pair('MAR', 'SAH', -70),
  _Pair('EGY', 'ETH', -30),
  _Pair('VEN', 'COL', -35),
  _Pair('VEN', 'GUY', -40),
  _Pair('PAK', 'AFG', -30),
  _Pair('BLR', 'POL', -45),
  _Pair('BLR', 'LTU', -45),
  _Pair('ETH', 'ERI', -40),
  _Pair('RWA', 'COD', -40),
  _Pair('SDN', 'SDS', -35),
  _Pair('SOM', 'SOL', -60),
];

// Дополнительные реальные связи: микрогосударства, Карибы, Латинская
// Америка и нейтральные страны, которые раньше оставались вне явных пар.
// Дубликаты безопасны: итоговая карта собирается функцией _buildPairMap.
const List<_Pair> _extraPairs = [
  // Европа и микрогосударства.
  _Pair('CHE', 'DEU', 70),
  _Pair('CHE', 'FRA', 70),
  _Pair('CHE', 'ITA', 70),
  _Pair('CHE', 'AUT', 75),
  _Pair('CHE', 'LIE', 85),
  _Pair('CHE', 'USA', 55),
  _Pair('SMR', 'ITA', 80),
  _Pair('MCO', 'FRA', 75),
  _Pair('AND', 'FRA', 70),
  _Pair('AND', 'ESP', 75),
  _Pair('BIH', 'HRV', 45),
  _Pair('BIH', 'TUR', 35),
  _Pair('BIH', 'SRB', 15),

  // Латинская Америка и Карибы.
  _Pair('CHL', 'ARG', 45),
  _Pair('CHL', 'PER', 40),
  _Pair('CHL', 'BRA', 45),
  _Pair('CHL', 'MEX', 40),
  _Pair('CHL', 'USA', 35),
  _Pair('PER', 'BRA', 35),
  _Pair('PER', 'COL', 40),
  _Pair('PER', 'ECU', 30),
  _Pair('ECU', 'COL', 50),
  _Pair('COL', 'PAN', 45),
  _Pair('COL', 'USA', 40),
  _Pair('PAN', 'CRI', 60),
  _Pair('CRI', 'NIC', 30),
  _Pair('GTM', 'MEX', 45),
  _Pair('GTM', 'SLV', 50),
  _Pair('GTM', 'HND', 45),
  _Pair('HND', 'SLV', 50),
  _Pair('BLZ', 'GTM', 35),
  _Pair('DOM', 'USA', 40),
  _Pair('DOM', 'PRI', 50),
  _Pair('JAM', 'USA', 40),
  _Pair('JAM', 'GBR', 45),
  _Pair('TTO', 'USA', 40),
  _Pair('TTO', 'GBR', 40),
  _Pair('SUR', 'NLD', 35),
  _Pair('SUR', 'BRA', 30),
  _Pair('BHS', 'USA', 45),
  _Pair('BHS', 'GBR', 40),
  _Pair('BRB', 'JAM', 40),
  _Pair('BRB', 'TTO', 40),
  _Pair('LCA', 'DOM', 35),
  _Pair('GRD', 'TTO', 40),
  _Pair('VCT', 'BRB', 35),
  _Pair('DMA', 'BRB', 30),
  _Pair('ATG', 'BRB', 30),
  _Pair('KNA', 'BRB', 30),

  // Азия и Океания.
  _Pair('BTN', 'IND', 55),
  _Pair('CYN', 'TUR', 70),
  _Pair('PGA', 'USA', 50),
  _Pair('NZL', 'USA', 65),
  _Pair('NZL', 'GBR', 60),
  _Pair('CAN', 'GBR', 70),
  _Pair('CAN', 'USA', 85),

  // Крупные двусторонние связи и региональные партнёрства.
  _Pair('USA', 'GBR', 80),
  _Pair('USA', 'AUS', 70),
  _Pair('USA', 'FRA', 55),
  _Pair('USA', 'DEU', 55),
  _Pair('USA', 'NGA', 30),
  _Pair('USA', 'KEN', 35),
  _Pair('USA', 'ZAF', 30),
  _Pair('GBR', 'AUS', 70),
  _Pair('GBR', 'JPN', 50),
  _Pair('FRA', 'DEU', 85),
  _Pair('FRA', 'ESP', 70),
  _Pair('FRA', 'MAR', 35),
  _Pair('FRA', 'DZA', 25),
  _Pair('FRA', 'TUN', 35),
  _Pair('DEU', 'NLD', 80),
  _Pair('ESP', 'PRT', 80),
  _Pair('SWE', 'NOR', 80),
  _Pair('SWE', 'FIN', 75),
  _Pair('TUR', 'BGR', 30),
  _Pair('TUR', 'ROU', 25),
  _Pair('TUR', 'GEO', 35),
  _Pair('TUR', 'TKM', 40),
  _Pair('TUR', 'UZB', 35),
  _Pair('TUR', 'KAZ', 40),
  _Pair('TUR', 'KGZ', 35),
  _Pair('TUR', 'TJK', 30),
  _Pair('AZE', 'GEO', 35),
  _Pair('AZE', 'KAZ', 35),

  // Азия и Африка.
  _Pair('CHN', 'IDN', 25),
  _Pair('CHN', 'THA', 30),
  _Pair('CHN', 'MYS', 35),
  _Pair('CHN', 'KAZ', 25),
  _Pair('CHN', 'NGA', 25),
  _Pair('CHN', 'KEN', 30),
  _Pair('CHN', 'ETH', 35),
  _Pair('JPN', 'THA', 45),
  _Pair('JPN', 'IDN', 45),
  _Pair('KOR', 'VNM', 40),
  _Pair('KOR', 'IDN', 40),
  _Pair('IND', 'VNM', 30),
  _Pair('IND', 'IDN', 35),
  _Pair('IND', 'SGP', 40),
  _Pair('AUS', 'VNM', 35),
  _Pair('RUS', 'VNM', 40),
  _Pair('RUS', 'THA', 30),
  _Pair('RUS', 'IDN', 35),
  _Pair('RUS', 'MYS', 30),
  _Pair('RUS', 'HUN', 25),
  _Pair('EGY', 'ARE', 40),
  _Pair('EGY', 'JOR', 40),
  _Pair('SAU', 'JOR', 45),
  _Pair('IRQ', 'IRN', 30),
  _Pair('IRQ', 'TUR', 15),
  _Pair('IRQ', 'SAU', 20),
  _Pair('NGA', 'KEN', 35),
  _Pair('KEN', 'ZAF', 35),
  _Pair('ETH', 'KEN', 35),
  _Pair('AGO', 'ZAF', 35),
  _Pair('AGO', 'COD', 30),
  _Pair('ZMB', 'ZWE', 35),
  _Pair('MOZ', 'ZAF', 35),

  // Латинская Америка.
  _Pair('MEX', 'BRA', 35),
  _Pair('MEX', 'ARG', 40),
  _Pair('MEX', 'COL', 40),
  _Pair('MEX', 'CHL', 35),
  _Pair('BRA', 'COL', 30),
];

String _key(String a, String b) => a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

Map<String, int> _buildPairMap() {
  final result = <String, int>{};
  for (final pair in [..._pairs, ..._extraPairs]) {
    result[_key(pair.a, pair.b)] = pair.value;
  }
  return result;
}

final Map<String, int> _pairMap = _buildPairMap();

int _seededRelationDelta(int seed, String key, int spread) {
  var hash = seed & 0x7fffffff;
  for (final code in key.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return (hash % (spread * 2 + 1)) - spread;
}

/// Стартовые отношения явных пар с детерминированным сдвигом от кода мира.
///
/// Сохраняются только пары с заданным базовым отношением, поэтому сейв
/// не разрастается, а разные seed дают разные стартовые расклады.
Map<String, int> seededInitialRelations(
  Iterable<String> countryIds,
  int seed, {
  int spread = 5,
}) {
  final ids = countryIds.toSet();
  final result = <String, int>{};
  for (final entry in _pairMap.entries) {
    final parts = entry.key.split('|');
    if (parts.length != 2) continue;
    if (!ids.contains(parts[0]) || !ids.contains(parts[1])) continue;
    // Экстремальные союзы и конфликты (±80 и сильнее) не размываем:
    // иначе исторические casus belli и ядро союзов зависели бы от seed.
    final base = entry.value;
    final delta = base.abs() >= 80
        ? 0
        : _seededRelationDelta(seed, entry.key, spread);
    result[entry.key] = (base + delta).clamp(-100, 100);
  }
  return result;
}

final Map<String, List<_Bloc>> _blocsByCountry = () {
  final result = <String, List<_Bloc>>{};
  for (final bloc in _blocs) {
    for (final id in bloc.members) {
      result.putIfAbsent(id, () => []).add(bloc);
    }
  }
  return result;
}();

final Map<String, int> _cache = {};

/// Базовые отношения для реальной пары стран.
///
/// Для тестовых стран без континента возвращает 0, чтобы не менять
/// поведение существующих сценариев.
int initialRelationFor(
  String a,
  String b,
  String continentA,
  String continentB,
) {
  if (a == b) return 100;
  if (continentA.isEmpty || continentB.isEmpty) return 0;

  final key = '$a|$b|$continentA|$continentB';
  final cached = _cache[key];
  if (cached != null) return cached;

  final override = _pairMap[_key(a, b)];
  if (override != null) {
    _cache[key] = override;
    return override;
  }

  var value = continentA == continentB ? 10 : 4;

  final blocsA = _blocsByCountry[a] ?? const <_Bloc>[];
  final blocsB = _blocsByCountry[b] ?? const <_Bloc>[];
  if (blocsA.isNotEmpty && blocsB.isNotEmpty) {
    final membersB = blocsB.toSet();
    for (final bloc in blocsA) {
      if (membersB.contains(bloc) && bloc.value > value) {
        value = bloc.value;
      }
    }
  }

  for (final hostile in _hostile) {
    final inA = hostile.a.contains(a) && hostile.b.contains(b);
    final inB = hostile.a.contains(b) && hostile.b.contains(a);
    if ((inA || inB) && hostile.value < value) {
      value = hostile.value;
    }
  }

  _cache[key] = value;
  return value;
}
