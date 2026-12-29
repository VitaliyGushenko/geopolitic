import 'dart:math' as math;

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
  // Декелия — британская военная база на Кипре, а не Испания.
  'ESB': 'GBR',
  'KAB': 'KAZ',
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

/// Есть ли у страны контролируемый морской порт.
final Expando<Map<String, List<RegionState>>> _portCache =
    Expando<Map<String, List<RegionState>>>('countryPorts');

List<RegionState> countryPorts(WorldState state, String countryId) {
  final cache = _portCache[state] ??= {};
  final existing = cache[countryId];
  if (existing != null) return existing;
  final ports = <RegionState>[
    for (final region in state.regions.values)
      if (region.controllerId == countryId && region.isPort) region,
  ];
  cache[countryId] = ports;
  return ports;
}

bool countryHasPort(WorldState state, String countryId) =>
    countryPorts(state, countryId).isNotEmpty;

/// Регион пригоден для морской высадки: это берег или порт.
bool regionAllowsNavalLanding(RegionState region) =>
    region.isCoastal || region.isPort;

/// Дальность морской проекции в нормализованных координатах карты.
///
/// Зависит от технологий: ранняя страна воюет у своего побережья,
/// технологичная — в другом полушарии.
double navalRangeFor(WorldState state, String countryId) {
  final country = state.countries[countryId];
  final tech = country?.tech ?? 5;
  return (0.16 + tech * 0.026).clamp(0.18, 0.46);
}

/// Широта точки по нормализованной Mercator-координате y (0 — север).
double _latitudeRadFromMapY(double y) {
  return math.atan((math.exp(math.pi * (1 - 2 * y)) -
              math.exp(-math.pi * (1 - 2 * y))) /
          2);
}

/// Расстояние между центрами регионов в долях длины экватора.
///
/// В отличие от простой разницы координат Mercator, учитывает широту:
/// на высоких широтах градус долготы короче, а север-юг меряется по
/// реальной широте, а не по растянутой Mercator-координате.
double regionDistance(RegionState a, RegionState b) {
  var dx = (a.mapX - b.mapX).abs();
  if (dx > 0.5) dx = 1 - dx;
  final latA = _latitudeRadFromMapY(a.mapY);
  final latB = _latitudeRadFromMapY(b.mapY);
  final midLat = (latA + latB) / 2;
  const earthRadiusKm = 6371.0;
  const circumferenceKm = 2 * math.pi * earthRadiusKm;
  final dxKm = dx * circumferenceKm * math.cos(midLat).abs();
  final dyKm = (latA - latB).abs() * earthRadiusKm;
  return math.sqrt(dxKm * dxKm + dyKm * dyKm) / circumferenceKm;
}

/// Сколько дней идёт морской конвой между регионами.
///
/// Дальность важнее флота: даже технологичная страна не пересекает
/// полмира за один ход.
int navalTravelDaysFor(
  WorldState state,
  String countryId,
  RegionState source,
  RegionState target,
) {
  final country = state.countries[countryId];
  if (country == null) return 2;
  final navy = country.armyComposition['navy'] ?? 0;
  final days =
      (regionDistance(source, target) *
              60 /
              (1 + country.tech * 0.08 + navy * 2))
          .ceil();
  return days.clamp(2, 30);
}

/// Может ли страна провести морскую высадку в регион.
bool canProjectNavalPower(
  WorldState state,
  String countryId,
  RegionState target,
) {
  if (isLandlockedCountry(state, countryId)) return false;
  if (!regionAllowsNavalLanding(target)) return false;
  final ports = countryPorts(state, countryId);
  if (ports.isEmpty) return false;
  final range = navalRangeFor(state, countryId);
  var best = double.infinity;
  for (final region in ports) {
    final distance = regionDistance(region, target);
    if (distance < best) best = distance;
  }
  return best <= range;
}
