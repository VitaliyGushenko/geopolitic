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

bool isLandlockedCountryId(String countryId) =>
    landlockedCountryIds.contains(countryId);

/// Страны без континента — тестовые/неизвестные государства; для них
/// далёкая война недоступна, чтобы не менять поведение старых сценариев.
bool isLandlockedCountry(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null || country.continent.isEmpty) return true;
  return isLandlockedCountryId(countryId);
}
