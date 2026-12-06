import 'models.dart';

/// Страны без выхода к морю. Для морской высадки нужен хотя бы один берег.
const Set<String> landlockedCountryIds = {
  'AFG',
  'AND',
  'ARM',
  'AUT',
  'AZE',
  'BLR',
  'BTN',
  'BOL',
  'BWA',
  'BFA',
  'BDI',
  'CAF',
  'TCD',
  'CZE',
  'ETH',
  'HUN',
  'KAZ',
  'KGZ',
  'LAO',
  'LSO',
  'LIE',
  'LUX',
  'MWI',
  'MLI',
  'MDA',
  'MNG',
  'NER',
  'NPL',
  'MKD',
  'PRY',
  'RWA',
  'SMR',
  'SRB',
  'SVK',
  'SDS',
  'SWZ',
  'CHE',
  'TJK',
  'TKM',
  'UGA',
  'UZB',
  'ZMB',
  'ZWE',
  'KOS',
  'KAB',
  'KAS',
};

/// Зависимые территории и их суверенная страна-опекун.
///
/// Natural Earth отдаёт их отдельными странами; в симуляции они не должны
/// вести самостоятельную внешнюю политику, но остаются на карте и могут
/// быть заняты. Если родителя нет в списке, parentId остаётся пустым.
const Map<String, String> dependentTerritoryParents = {
  'MAF': 'FRA',
  'SXM': 'NLD',
  'USG': 'USA',
  'GIB': 'GBR',
  'HKG': 'CHN',
  'NCL': 'FRA',
  'CUW': 'NLD',
  'ABW': 'NLD',
  'TCA': 'GBR',
  'SPM': 'FRA',
  'GRL': 'DNK',
  'PCN': 'GBR',
  'PYF': 'FRA',
  'ATF': 'FRA',
  'UMI': 'USA',
  'MSR': 'GBR',
  'VIR': 'USA',
  'BLM': 'FRA',
  'PRI': 'USA',
  'AIA': 'GBR',
  'VGB': 'GBR',
  'CYM': 'GBR',
  'BMU': 'GBR',
  'HMD': 'AUS',
  'SHN': 'GBR',
  'JEY': 'GBR',
  'GGY': 'GBR',
  'IMN': 'GBR',
  'ALD': 'FIN',
  'FRO': 'DNK',
  'IOA': 'AUS',
  'IOT': 'GBR',
  'NFK': 'AUS',
  'COK': 'NZL',
  'WLF': 'FRA',
  'SGS': 'GBR',
  'FLK': 'GBR',
  'NIU': 'NZL',
  'ASM': 'USA',
  'GUM': 'USA',
  'MNP': 'USA',
  'CSI': 'AUS',
  'CLP': 'FRA',
  'MAC': 'CHN',
  'ATC': 'AUS',
  'ESB': 'ESP',
  'PSX': 'PSE',
  'WSB': 'PSE',
};

String parentCountryFor(String countryId) =>
    dependentTerritoryParents[countryId] ?? '';

bool isLandlockedCountryId(String countryId) =>
    landlockedCountryIds.contains(countryId);

/// Страны без континента — тестовые/неизвестные государства; для них
/// далёкая война недоступна, чтобы не менять поведение старых сценариев.
bool isLandlockedCountry(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null || country.continent.isEmpty) return true;
  return isLandlockedCountryId(countryId);
}
