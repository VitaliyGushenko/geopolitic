import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';

import '../../features/map/map_data.dart';
import 'country_archetype.dart';

enum WorldScenario {
  standard('Стандарт', 'Обычный мир без модификаторов.'),
  regionalCrisis(
    'Региональный кризис',
    'Мир нестабильнее: больше недовольства, армий и напряжённости.',
  ),
  blocConfrontation(
    'Противостояние блоков',
    'Блоки враждебнее, военные расходы выше, разведка активнее.',
  ),
  peaceful(
    'Мирное развитие',
    'Стабильность выше, армии меньше, отношения теплее.',
  );

  const WorldScenario(this.label, this.description);

  final String label;
  final String description;
}

class WorldFactory {
  static WorldState create(
    WorldMapData map,
    String playerCountryId, {
    AiDifficulty difficulty = AiDifficulty.normal,
    NationalAmbition ambition = NationalAmbition.survival,
    WorldScenario scenario = WorldScenario.standard,
    GameChallenge challenge = GameChallenge.none,
    int? horizonDays,
    int? seed,
  }) {
    final effectiveSeed = seed ?? 20271231;
    final sites = map.strategicSites;
    final countries = <String, CountryState>{};
    final regionsByCountry = <String, List<MapRegion>>{};
    for (final region in map.regions) {
      regionsByCountry.putIfAbsent(region.country, () => []).add(region);
    }
    final populationWeights = <String, double>{};
    final gdpWeights = <String, double>{};
    final countryPopulationWeights = <String, double>{};
    final countryGdpWeights = <String, double>{};
    final urbanizationByRegion = <String, double>{};
    for (final entry in regionsByCountry.entries) {
      final countryMeta = map.country(entry.key);
      final countryPopulation = math.max(1.0, countryMeta?.population ?? 0.0);
      var populationTotal = 0.0;
      var gdpTotal = 0.0;
      if (sites == null) {
        // Запасной путь для тестов и карт без стратегических данных.
        for (final region in entry.value) {
          final populationWeight = 1.0 + (region.index % 5) * 0.08;
          populationWeights[region.id] = populationWeight;
          gdpWeights[region.id] = populationWeight;
          populationTotal += populationWeight;
          gdpTotal += populationWeight;
        }
        countryPopulationWeights[entry.key] = populationTotal;
        countryGdpWeights[entry.key] = gdpTotal;
        continue;
      }

      // Реалистичное распределение населения: городское население региона
      // (крупнейший город) + сельское, размазанное по площади регионов.
      // Раньше вес считался от площади в Mercator и завышал население
      // отдельных регионов в разы (Аддис-Абеба, Джакарта и т.п.).
      final areas = <String, double>{};
      var areaTotal = 0.0;
      for (final region in entry.value) {
        final area = _approxRegionAreaKm2(region);
        areas[region.id] = area;
        areaTotal += area;
      }
      final urbanByRegion = <String, double>{};
      var urbanTotal = 0.0;
      for (final region in entry.value) {
        final profile = sites.regionOf(region.id);
        final urban = math.max(0.0, (profile?.cityPopulation ?? 0).toDouble());
        urbanByRegion[region.id] = urban;
        urbanTotal += urban;
      }
      final urbanScale = urbanTotal > countryPopulation * 0.9
          ? (countryPopulation * 0.9) / urbanTotal
          : 1.0;
      urbanTotal *= urbanScale;
      final rural = math.max(0.0, countryPopulation - urbanTotal);

      for (final region in entry.value) {
        final profile = sites.regionOf(region.id);
        final urban = (urbanByRegion[region.id] ?? 0.0) * urbanScale;
        final area = areas[region.id] ?? 0.0;
        final ruralShare = areaTotal > 0 ? area / areaTotal : 0.0;
        var weight = urban + rural * ruralShare;
        if (!weight.isFinite || weight <= 0) {
          weight = 1.0 + (region.index % 5) * 0.08;
        }
        final urbanShare = (urban / weight).clamp(0.02, 0.98).toDouble();
        final profileUrban = (profile?.urbanization ?? 0.1)
            .clamp(0.02, 0.5)
            .toDouble();
        final effectiveUrban = urban > 0 ? urbanShare : profileUrban;
        urbanizationByRegion[region.id] = effectiveUrban;
        populationWeights[region.id] = weight;

        final isCapital = profile?.isCapital ?? false;
        final isPort = profile?.isPort ?? false;
        // ВВП на душу выше в столичных, городских и портовых регионах.
        final productivity =
            0.6 +
            effectiveUrban * 0.9 +
            (isCapital ? 0.35 : 0.0) +
            (isPort ? 0.1 : 0.0);
        gdpWeights[region.id] = weight * productivity;
        populationTotal += weight;
        gdpTotal += weight * productivity;
      }
      countryPopulationWeights[entry.key] = populationTotal;
      countryGdpWeights[entry.key] = gdpTotal;
    }

    final profiles = map.countryProfiles;
    for (final country in map.countries.values) {
      final gdpBn = math.max(0.1, country.gdp / 1000);
      final populationM = math.max(0.01, country.population / 1000000);
      final gdpPerCapita = gdpBn * 1000 / populationM;
      final logIncome = math.log(gdpPerCapita) / math.ln10;

      final profile = profiles?.profileOf(country.id);
      final taxRate = (profile?.taxRate ?? 0.28).clamp(0.15, 0.45);
      final militaryShare = (profile?.militaryShare ?? 0.02).clamp(
        0.01,
        0.10,
      );
      final socialShare = (profile?.socialShare ?? 0.12).clamp(0.05, 0.25);
      final intelShare = (profile?.intelShare ?? 0.005).clamp(0.002, 0.02);
      final infraShare = (profile?.infraShare ?? 0.03).clamp(0.01, 0.08);
      final researchShare = (profile?.researchShare ?? 0.01).clamp(
        0.002,
        0.03,
      );
      final debtRatio = (profile?.debtRatio ?? 0.4).clamp(0.0, 3.0);
      final treasuryRatio = (profile?.treasuryRatio ?? 0.03).clamp(0.0, 0.2);

      final fallbackStability = (50 + (logIncome - 2) * 12).clamp(35.0, 85.0);
      final fallbackInfrastructure = (30 + (logIncome - 2) * 20).clamp(
        10.0,
        95.0,
      );
      final fallbackTech = (1 + (logIncome - 2) * 2.5).clamp(1.0, 10.0);
      final stability = (profile?.stability ?? fallbackStability).clamp(
        15.0,
        95.0,
      );
      final infrastructure =
          (profile?.infrastructure ?? fallbackInfrastructure).clamp(
            5.0,
            100.0,
          );
      final tech = (profile?.tech ?? fallbackTech).clamp(1.0, 10.0);
      final corruption = (profile?.corruption ??
              ((100 - stability) * 0.35).clamp(5.0, 45.0))
          .clamp(0.0, 100.0);
      final armyShare = (profile?.armyShare ?? 0.002).clamp(0.0005, 0.03);
      final manpowerShare = (profile?.manpowerShare ?? 0.005).clamp(
        0.001,
        0.03,
      );

      // Не устраиваем выборы во всех демократиях в один день: иначе
      // новостная лента превращается в сорок одинаковых заголовков.
      final electionOffset =
          country.id.codeUnits.fold<int>(0, (sum, code) => sum * 31 + code) %
          365;
      final government = switch (profile?.government) {
        'democracy' => GovernmentType.democracy,
        'authoritarian' => GovernmentType.authoritarian,
        'hybrid' => GovernmentType.hybrid,
        _ => governmentFor(country.id),
      };
      final researchFocus = switch (profile?.researchFocus) {
        'technology' => ResearchFocus.technology,
        'economy' => ResearchFocus.economy,
        'infrastructure' => ResearchFocus.infrastructure,
        'military' => ResearchFocus.military,
        'intelligence' => ResearchFocus.intelligence,
        _ => ResearchFocus.balanced,
      };
      final partySupport = _partySupportFor(
        government,
        stability,
        gdpPerCapita,
        socialShare,
      );

      // Код мира меняет и правителей: один и тот же мир воспроизводится,
      // а другой seed даёт других лидеров при той же стране.
      final leader = leaderFor(
        country.id,
        government,
        salt: effectiveSeed & 0xffff,
      );
      final base = CountryState(
        id: country.id,
        name: country.nameRu,
        continent: country.continent,
        population: populationM,
        gdp: gdpBn,
        taxRate: taxRate,
        militaryShare: militaryShare,
        socialShare: socialShare,
        intelShare: intelShare,
        infraShare: infraShare,
        researchShare: researchShare,
        debt: gdpBn * debtRatio,
        treasury: gdpBn * treasuryRatio,
        stability: stability,
        legitimacy: (stability * 0.95).clamp(0.0, 100.0),
        corruption: corruption,
        government: government,
        lastElectionDay: -electionOffset,
        eliteSupport: (stability * 0.9 + (100 - corruption) * 0.1).clamp(
          0.0,
          100.0,
        ),
        infrastructure: infrastructure,
        tech: tech,
        manpower: populationM * manpowerShare,
        army: populationM * 1000 * armyShare,
        sovereign: country.sovereign,
        parentId: parentCountryFor(country.id),
        aiProfile: aiProfileFor(effectiveSeed, country.id),
        sectorShares: _sectorSharesFor(country.id, gdpPerCapita),
        inflation: (2 + (100 - stability) * 0.12).clamp(1.0, 25.0),
        unemployment: (profile?.unemployment ??
                (5 + (100 - stability) * 0.15))
            .clamp(2.0, 35.0),
        inequality:
            (0.25 +
                    (100 - stability) * 0.002 +
                    corruption * 0.0015 +
                    (gdpPerCapita < 5000 ? 0.12 : 0))
                .clamp(0.15, 0.75),
        researchFocus: researchFocus,
        reputation: 50,
        partySupport: partySupport,
        armyComposition: _armyCompositionFor(
          tech,
          coastal: !isLandlockedCountryId(country.id),
        ),
      );
      // Характер лидера заметен уже на старте: реформатор чистит аппарат,
      // силовик усиливает армию, популист тратит больше, технократ двигает
      // технологии, жёсткий курс опирается на элиты.
      var tuned = base;
      switch (leader.trait) {
        case LeaderTrait.reformer:
          tuned = base.copyWith(
            corruption: (base.corruption - 3).clamp(0.0, 100.0),
            legitimacy: (base.legitimacy + 4).clamp(0.0, 100.0),
            stability: (base.stability + 1).clamp(0.0, 100.0),
          );
        case LeaderTrait.hardliner:
          tuned = base.copyWith(
            militaryShare: (base.militaryShare + 0.004).clamp(0.01, 0.10),
            eliteSupport: (base.eliteSupport + 4).clamp(0.0, 100.0),
            legitimacy: (base.legitimacy - 2).clamp(0.0, 100.0),
          );
        case LeaderTrait.technocrat:
          tuned = base.copyWith(
            tech: (base.tech + 0.4).clamp(1.0, 10.0),
            researchShare: (base.researchShare + 0.002).clamp(0.002, 0.03),
            corruption: (base.corruption - 1).clamp(0.0, 100.0),
          );
        case LeaderTrait.populist:
          tuned = base.copyWith(
            stability: (base.stability + 3).clamp(0.0, 100.0),
            socialShare: (base.socialShare + 0.01).clamp(0.05, 0.25),
            legitimacy: (base.legitimacy + 2).clamp(0.0, 100.0),
            corruption: (base.corruption + 2).clamp(0.0, 100.0),
            debt: base.debt + base.gdp * 0.02,
          );
        case LeaderTrait.general:
          tuned = base.copyWith(
            militaryShare: (base.militaryShare + 0.008).clamp(0.01, 0.10),
            eliteSupport: (base.eliteSupport + 5).clamp(0.0, 100.0),
            stability: (base.stability - 1).clamp(0.0, 100.0),
            army: base.army * 1.04,
          );
      }
      // Архетип страны — не просто подпись: он задаёт стартовый перекос
      // экономики, армии и институтов, который игроку предстоит учитывать.
      final archetype = CountryArchetype.of(
        id: country.id,
        gdp: gdpBn,
        population: populationM,
        continent: country.continent,
        regions: regionsByCountry[country.id]?.length ?? 1,
        government: profile?.government ?? '',
      );
      var shaped = tuned;
      switch (archetype.code) {
        case 'petro':
          shaped = shaped.copyWith(
            taxRate: (shaped.taxRate - 0.03).clamp(0.15, 0.45),
            militaryShare: (shaped.militaryShare + 0.005).clamp(0.01, 0.10),
            treasury: shaped.treasury + shaped.gdp * 0.01,
          );
        case 'tech':
          shaped = shaped.copyWith(
            researchShare: (shaped.researchShare + 0.005).clamp(0.002, 0.03),
            tech: (shaped.tech + 0.3).clamp(1.0, 10.0),
          );
        case 'island':
          shaped = shaped.copyWith(
            militaryShare: (shaped.militaryShare + 0.004).clamp(0.01, 0.10),
            infrastructure: (shaped.infrastructure + 2).clamp(0.0, 100.0),
            armyComposition: {
              ...shaped.armyComposition,
              'navy': ((shaped.armyComposition['navy'] ?? 0.02) + 0.01)
                  .clamp(0.0, 0.5)
                  .toDouble(),
            },
          );
        case 'landlocked':
          shaped = shaped.copyWith(
            taxRate: (shaped.taxRate - 0.01).clamp(0.15, 0.45),
            infrastructure: (shaped.infrastructure - 2).clamp(0.0, 100.0),
            stability: (shaped.stability + 1).clamp(0.0, 100.0),
          );
        case 'guarantor':
          shaped = shaped.copyWith(
            militaryShare: (shaped.militaryShare + 0.01).clamp(0.01, 0.10),
            legitimacy: (shaped.legitimacy + 3).clamp(0.0, 100.0),
          );
        case 'revanchist':
          shaped = shaped.copyWith(
            militaryShare: (shaped.militaryShare + 0.01).clamp(0.01, 0.10),
            stability: (shaped.stability - 1).clamp(0.0, 100.0),
            revanchism: (shaped.revanchism + 5).clamp(0.0, 100.0),
          );
        case 'smallTrade':
          shaped = shaped.copyWith(
            taxRate: (shaped.taxRate - 0.02).clamp(0.15, 0.45),
            socialShare: (shaped.socialShare + 0.005).clamp(0.05, 0.25),
            corruption: (shaped.corruption - 1).clamp(0.0, 100.0),
          );
        case 'continental':
          shaped = shaped.copyWith(
            infrastructure: (shaped.infrastructure + 3).clamp(0.0, 100.0),
            stability: (shaped.stability + 1).clamp(0.0, 100.0),
            army: shaped.army * 1.02,
          );
        case 'youngDemocracy':
          shaped = shaped.copyWith(
            stability: (shaped.stability - 3).clamp(0.0, 100.0),
            corruption: (shaped.corruption + 3).clamp(0.0, 100.0),
          );
        case 'middlePower':
          shaped = shaped.copyWith(
            researchShare: (shaped.researchShare + 0.002).clamp(0.002, 0.03),
          );
      }
      countries[country.id] = shaped.copyWith(
        leader: leader,
        factions: initialFactions(shaped),
        coalition: _coalitionFor(partySupport),
      );
    }

    final regions = <String, RegionState>{};
    for (final region in map.regions) {
      final country = countries[region.country];
      if (country == null) continue;
      final neighbors = <String>[
        for (final index in region.neighbors)
          if (index >= 0 && index < map.regions.length) map.regions[index].id,
      ];
      final profile = sites?.regionOf(region.id);
      final populationTotal = countryPopulationWeights[region.country] ?? 1;
      final gdpTotal = countryGdpWeights[region.country] ?? 1;
      final populationWeight = populationWeights[region.id] ?? 1;
      final gdpWeight = gdpWeights[region.id] ?? populationWeight;
      final development = profile == null
          ? (country.infrastructure - (region.index % 7 == 0 ? 4 : 0)).clamp(
              0.0,
              100.0,
            )
          : (country.infrastructure * 0.35 +
                    (urbanizationByRegion[region.id] ?? profile.urbanization) *
                        100 *
                        0.65)
                .clamp(0.0, 100.0);
      final landlocked = isLandlockedCountryId(region.country);
      regions[region.id] = RegionState(
        id: region.id,
        name: region.name,
        countryId: region.country,
        ownerId: region.country,
        neighbors: neighbors,
        population: country.population * populationWeight / populationTotal,
        gdp: country.gdp * gdpWeight / gdpTotal,
        unrest: 0,
        fortification: 0,
        development: development,
        isCapital: profile?.isCapital ?? false,
        // У сухопутных стран не бывает морского берега и портов, даже если
        // приблизительная проверка пайплайна отметила регион прибрежным.
        isPort: landlocked ? false : (profile?.isPort ?? false),
        isCoastal: landlocked ? false : (profile?.isCoastal ?? false),
        terrain: _regionTerrain(
          map,
          region,
          profile?.terrain,
          singleRegion: (regionsByCountry[region.country]?.length ?? 1) == 1,
        ),
        cityName: profile?.cityName ?? '',
        cityPopulation: profile?.cityPopulation ?? 0,
        mapX: region.centroid.dx,
        mapY: region.centroid.dy,
      );
    }

    // Столица страны всегда указывает на конкретный регион карты.
    if (sites != null) {
      for (final entry in countries.entries.toList(growable: false)) {
        final capital = sites.capitalOf(entry.key);
        if (capital == null || capital.regionId.isEmpty) continue;
        countries[entry.key] = entry.value.copyWith(
          capitalRegionId: capital.regionId,
        );
      }
    }

    _distributeArmies(regions, countries);
    _assignResources(regions, countries, effectiveSeed);

    final state = WorldState(
      seed: effectiveSeed,
      day: 0,
      playerCountryId: playerCountryId,
      countries: countries,
      regions: regions,
      news: const [],
      config: EconomyConfig.defaults,
      aiDifficulty: difficulty,
      tutorialDone: false,
      ambition: ambition,
      challenge: challenge,
      horizonDays: horizonDays ?? challenge.horizonDays,
      scenarioCode: scenario.name,
    );
    final seeded = refineAiProfiles(
      _applySeedVariation(seedInitialAlliances(state), effectiveSeed),
    );
    return _applyChallenge(_applyScenario(seeded, scenario), challenge);
  }

  /// Рельеф региона: данные карты, но для однорегиональных стран размером
  /// больше города-государства «urban» из пайплайна (столица = весь регион)
  /// заменяется на рельеф по координатам.
  static TerrainType _regionTerrain(
    WorldMapData map,
    MapRegion region,
    String? profileTerrain, {
    required bool singleRegion,
  }) {
    if (profileTerrain == null) return _terrainFor(region);
    final stored = TerrainType.fromCode(profileTerrain);
    // Старый ассет strategic_sites.json не содержал forest/tundra.
    // Уточняем равнинные регионы по координатам, не ломая явные горы,
    // пустыни и джунгли из данных.
    if (stored == TerrainType.plains) {
      final geo = _terrainFromGeo(region);
      if (geo != TerrainType.plains) return geo;
    }
    if (!singleRegion || stored != TerrainType.urban) return stored;
    final area = map.country(region.country)?.areaKm2 ?? 0;
    if (area > 0 && area <= 15000) return stored;
    return _terrainFromGeo(region);
  }

  /// Уточнение рельефа для сохранений: те же правила, что при создании мира,
  /// но по нормализованным координатам региона.
  static TerrainType _terrainFromStored(
    String? profileTerrain,
    double mapX,
    double mapY,
  ) {
    if (profileTerrain == null) return TerrainType.plains;
    final stored = TerrainType.fromCode(profileTerrain);
    if (stored == TerrainType.plains) {
      final lon = mapX * 360 - 180;
      final lat = _mercatorYToLat(mapY);
      final geo = _terrainAtLatLon(lat, lon);
      if (geo != TerrainType.plains) return geo;
    }
    return stored;
  }

  static TerrainType _terrainFromGeo(MapRegion region) {
    final lon = region.centroid.dx * 360 - 180;
    final lat = _mercatorYToLat(region.centroid.dy);
    return _terrainAtLatLon(lat, lon);
  }

  static bool _inGeoBox(
    double lat,
    double lon,
    double minLat,
    double maxLat,
    double minLon,
    double maxLon,
  ) =>
      lat >= minLat && lat <= maxLat && lon >= minLon && lon <= maxLon;

  /// Приближённый рельеф по координатам: основные горные системы, пустыни,
  /// джунгли и возвышенности. Используется для однорегиональных стран,
  /// у которых пайплайн помечал всю территорию как «город».
  static TerrainType _terrainAtLatLon(double lat, double lon) {
    // Горы.
    if (_inGeoBox(lat, lon, -55, 12, -82, -63)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 30, 62, -128, -104)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 44, 48, 5, 16)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 42, 44, -2, 3)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 44, 49, 17, 27)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 40, 44, 40, 50)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 50, 68, 55, 65)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 30, 36, -10, 10)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 27, 38, 44, 55)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 33, 38, 65, 75)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 26, 40, 72, 100)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 40, 45, 70, 85)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 45, 52, 85, 95)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 5, 15, 35, 40)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, -33, -25, 27, 31)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, -38, -15, 145, 152)) {
      return TerrainType.mountains;
    }
    if (_inGeoBox(lat, lon, 35, 38.5, 137, 140)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 22, 25.5, 120, 122.2)) return TerrainType.mountains;
    if (_inGeoBox(lat, lon, 33.5, 37.5, 35.5, 36.5)) {
      return TerrainType.mountains;
    }
    if (_inGeoBox(lat, lon, -4, 6, 137, 150)) return TerrainType.mountains;

    // Пустыни.
    if (_inGeoBox(lat, lon, 15, 30, -15, 35)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 15, 30, 35, 55)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 40, 48, 90, 110)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 37, 42, 75, 90)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, -30, -18, 12, 25)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, -30, -18, -72, -68)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, -30, -20, 120, 145)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 24, 30, 68, 75)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 38, 42, 55, 65)) return TerrainType.desert;
    if (_inGeoBox(lat, lon, 24, 32, 34, 48)) return TerrainType.desert;

    // Джунгли.
    if (_inGeoBox(lat, lon, -15, 5, -75, -45)) return TerrainType.jungle;
    if (_inGeoBox(lat, lon, -5, 5, 10, 30)) return TerrainType.jungle;
    if (_inGeoBox(lat, lon, -10, 10, 95, 140)) return TerrainType.jungle;

    // Холмы и возвышенности.
    if (_inGeoBox(lat, lon, 33, 45, -85, -75)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 12, 22, 73, 80)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 50, 57, 32, 45)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 48, 52, 8, 20)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 45, 55, 60, 80)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 52, 58, -10, -2)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 35, 42, 19, 26)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 35, 39, 126, 129.5)) return TerrainType.hills;
    if (_inGeoBox(lat, lon, 30.5, 37.5, 34, 36.5)) return TerrainType.hills;

    // Тайга и тундра для однорегиональных северных стран.
    if (_inGeoBox(lat, lon, 50, 66, 20, 140)) return TerrainType.forest;
    if (_inGeoBox(lat, lon, 45, 62, -125, -60)) return TerrainType.forest;
    if (_inGeoBox(lat, lon, 63, 82, -140, 180)) return TerrainType.tundra;

    return TerrainType.plains;
  }

  /// Приближённая площадь региона в км² по его bbox в Web Mercator.
  ///
  /// Нужна только для того, чтобы размазать сельское население страны по
  /// территории. Широта берётся из Mercator-координат, поэтому искажение
  /// проекции не превращает северные регионы в «гигантов».
  static double _approxRegionAreaKm2(MapRegion region) {
    final bounds = region.bounds;
    if (bounds.width <= 0 || bounds.height <= 0) return 0;
    final lon1 = bounds.left * 360 - 180;
    final lon2 = bounds.right * 360 - 180;
    final lat1 = _mercatorYToLat(bounds.top);
    final lat2 = _mercatorYToLat(bounds.bottom);
    final midLat = ((lat1 + lat2) / 2).clamp(-85.0, 85.0);
    final heightKm = (lat2 - lat1).abs() * 111.32;
    final widthKm =
        (lon2 - lon1).abs() *
        111.32 *
        math.cos(midLat * math.pi / 180).abs();
    return heightKm * widthKm;
  }

  static double _mercatorYToLat(double y) {
    final rad = math.atan(_sinh(math.pi * (1 - 2 * y)));
    return rad * 180 / math.pi;
  }

  static double _sinh(double x) {
    final e = math.exp(x);
    return (e - 1 / e) / 2;
  }

  /// Код мира меняет стартовые отношения: у каждой пары есть небольшой
  /// детерминированный сдвиг, поэтому два разных seed — два разных мира,
  /// а одинаковый код полностью воспроизводит партию.
  /// Детерминированное число 0…1 из seed и строки. Нужно для вариаций мира,
  /// которые должны повторяться при том же коде мира.
  static double _seedUnit(int seed, String text) {
    var hash = seed & 0x7fffffff;
    for (final code in text.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return (hash % 1000) / 1000.0;
  }

  static WorldState _applySeedVariation(WorldState state, int seed) {
    final relations = seededInitialRelations(state.countries.keys, seed);
    if (relations.isEmpty) return state;
    // 2–3 «горячие точки»: самые враждебные пары получают дополнительный
    // заряд напряжённости, чтобы разные коды мира давали разные конфликты.
    final adjusted = <String, int>{...relations};
    final hostile = adjusted.entries
        .where((entry) => entry.value <= -55)
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    if (hostile.isNotEmpty) {
      final hotspots = math.min(3, hostile.length);
      final offset = seed.abs() % hostile.length;
      for (var i = 0; i < hotspots; i++) {
        final entry = hostile[(offset + i) % hostile.length];
        adjusted[entry.key] = math.min(entry.value, -85);
      }
    }
    var next = state.copyWith(relations: adjusted);
    // Исторические обиды для самых враждебных пар: воспоминание о прошлом
    // приходит из стартовых отношений и не зависит от случайных войн.
    final countries = <String, CountryState>{...next.countries};
    var changed = false;
    // Небольшой детерминированный разброс институтов: тот же seed
    // воспроизводит то же состояние, новый — слегка другой характер мира.
    for (final entry in countries.entries.toList(growable: false)) {
      final country = entry.value;
      if (country.collapsed) continue;
      final jitter = _seedUnit(seed, 'state|${country.id}') - 0.5;
      final taxJitter = _seedUnit(seed, 'tax|${country.id}') - 0.5;
      final socialJitter = _seedUnit(seed, 'social|${country.id}') - 0.5;
      final nextStability = (country.stability + jitter * 2).clamp(0.0, 100.0);
      final nextCorruption = (country.corruption + jitter * 1.5).clamp(
        0.0,
        100.0,
      );
      final nextTaxRate = (country.taxRate + taxJitter * 0.03).clamp(
        0.15,
        0.45,
      );
      final nextSocialShare =
          (country.socialShare + socialJitter * 0.01).clamp(0.05, 0.25);
      if ((nextStability - country.stability).abs() < 1e-9 &&
          (nextCorruption - country.corruption).abs() < 1e-9 &&
          (nextTaxRate - country.taxRate).abs() < 1e-9 &&
          (nextSocialShare - country.socialShare).abs() < 1e-9) {
        continue;
      }
      countries[country.id] = country.copyWith(
        stability: nextStability,
        corruption: nextCorruption,
        taxRate: nextTaxRate,
        socialShare: nextSocialShare,
      );
      changed = true;
    }
    for (final entry in adjusted.entries) {
      if (entry.value > -70) continue;
      final parts = entry.key.split('|');
      if (parts.length != 2) continue;
      for (var i = 0; i < 2; i++) {
        final holder = parts[i];
        final other = parts[1 - i];
        final country = countries[holder];
        if (country == null) continue;
        final grievance = ((-entry.value) - 50).clamp(5.0, 35.0).toDouble();
        final grudges = <String, int>{...country.memory.grudges};
        final current = grudges[other] ?? 0;
        final nextGrudge = math.min(60, math.max(current, grievance.round()));
        if (nextGrudge == current) continue;
        grudges[other] = nextGrudge;
        countries[holder] = country.copyWith(
          revanchism: math.max(country.revanchism, grievance * 0.5),
          memory: country.memory.copyWith(grudges: grudges),
        );
        changed = true;
      }
    }
    if (changed) next = next.copyWith(countries: countries);
    return next;
  }

  static Map<String, double> _sectorSharesFor(
    String countryId,
    double gdpPerCapita,
  ) {
    final exports = resourceExports(countryId);
    var agriculture = gdpPerCapita < 4000
        ? 0.30
        : gdpPerCapita < 15000
        ? 0.14
        : 0.04;
    var energy = 0.08;
    var industry = gdpPerCapita < 4000
        ? 0.18
        : gdpPerCapita < 15000
        ? 0.24
        : 0.20;
    var services = gdpPerCapita < 4000
        ? 0.38
        : gdpPerCapita < 15000
        ? 0.45
        : 0.55;
    var technology = gdpPerCapita < 4000
        ? 0.06
        : gdpPerCapita < 15000
        ? 0.09
        : 0.16;
    if (exports.contains(ResourceKind.energy)) energy += 0.08;
    if (exports.contains(ResourceKind.food)) agriculture += 0.06;
    if (exports.contains(ResourceKind.metals)) industry += 0.04;
    if (exports.contains(ResourceKind.technology)) technology += 0.05;
    return _normalizedShares({
      'agriculture': agriculture,
      'energy': energy,
      'industry': industry,
      'services': services,
      'technology': technology,
    });
  }

  static Map<String, double> _normalizedShares(Map<String, double> raw) {
    final total = raw.values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return raw;
    return {
      for (final entry in raw.entries)
        entry.key: (entry.value / total).clamp(0.01, 0.90),
    };
  }

  static Map<String, double> _partySupportFor(
    GovernmentType government,
    double stability,
    double gdpPerCapita,
    double socialShare,
  ) {
    final raw = <String, double>{
      PoliticalParty.order.code: 24 + (100 - stability) * 0.15,
      PoliticalParty.business.code: 22 + (gdpPerCapita / 5000).clamp(0, 12),
      PoliticalParty.social.code: 22 + socialShare * 60,
      PoliticalParty.regional.code: 18 + (100 - stability) * 0.08,
      PoliticalParty.green.code:
          8 +
          (government == GovernmentType.democracy ? 6 : 0) +
          (gdpPerCapita / 8000).clamp(0, 8),
    };
    return _normalizedShares(raw);
  }

  static List<String> _coalitionFor(Map<String, double> support) {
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

  static Map<String, double> _armyCompositionFor(
    double tech, {
    required bool coastal,
  }) {
    final air = (0.04 + tech * 0.006).clamp(0.03, 0.12);
    final navy = coastal ? (0.03 + tech * 0.004).clamp(0.02, 0.10) : 0.0;
    final armor = (0.14 + tech * 0.008).clamp(0.10, 0.24);
    final artillery = (0.12 + tech * 0.004).clamp(0.10, 0.18);
    final infantry = (1 - air - navy - armor - artillery).clamp(0.35, 0.70);
    return _normalizedShares({
      'infantry': infantry,
      'armor': armor,
      'artillery': artillery,
      'air': air,
      'navy': navy,
    });
  }

  static TerrainType _terrainFor(MapRegion region) {
    var hash = 0;
    for (final code in region.id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return switch (hash % 20) {
      0 || 1 => TerrainType.mountains,
      2 || 3 || 4 => TerrainType.hills,
      5 => TerrainType.desert,
      6 => TerrainType.jungle,
      _ => TerrainType.plains,
    };
  }

  static WorldState _applyScenario(WorldState state, WorldScenario scenario) {
    if (scenario == WorldScenario.standard) return state;

    // «Региональный кризис» — не одинаковый штраф всему миру, а несколько
    // реальных очагов: самые враждебные пары из стартовых отношений.
    final hotspots = <String>{};
    if (scenario == WorldScenario.regionalCrisis) {
      for (final entry in state.relations.entries) {
        if (entry.value > -55) continue;
        final parts = entry.key.split('|');
        if (parts.length != 2) continue;
        hotspots.addAll(parts);
      }
    }

    final countries = <String, CountryState>{};
    for (final entry in state.countries.entries) {
      final country = entry.value;
      final isHotspot = hotspots.contains(entry.key);
      final updated = switch (scenario) {
        WorldScenario.regionalCrisis => country.copyWith(
          stability:
              (country.stability - (isHotspot ? 11 : 3)).clamp(0.0, 100.0),
          legitimacy:
              (country.legitimacy - (isHotspot ? 8 : 2)).clamp(0.0, 100.0),
          corruption:
              (country.corruption + (isHotspot ? 6 : 2)).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare + (isHotspot ? 0.008 : 0.002))
              .clamp(0.01, 0.10),
        ),
        WorldScenario.blocConfrontation => country.copyWith(
          stability: (country.stability - 3).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare + 0.012).clamp(0.01, 0.10),
          intelShare: (country.intelShare + 0.002).clamp(0.002, 0.02),
        ),
        WorldScenario.peaceful => country.copyWith(
          stability: (country.stability + 6).clamp(0.0, 100.0),
          legitimacy: (country.legitimacy + 4).clamp(0.0, 100.0),
          corruption: (country.corruption - 3).clamp(0.0, 100.0),
          militaryShare: (country.militaryShare - 0.005).clamp(0.01, 0.10),
        ),
        WorldScenario.standard => country,
      };
      countries[entry.key] = updated;
    }

    final relations = <String, int>{...state.relations};
    if (scenario == WorldScenario.blocConfrontation) {
      // Охлаждаем только нейтральные и враждебные связи; дружественные
      // внутриблоковые отношения не должны падать от «противостояния блоков».
      for (final entry in state.relations.entries) {
        if (entry.value <= 20) {
          relations[entry.key] = (entry.value - 20).clamp(-100, 100);
        }
      }
      for (final id in state.countries.keys) {
        if (id == state.playerCountryId) continue;
        final base = relationBetween(state, state.playerCountryId, id);
        if (base <= 20) {
          relations[relationKey(state.playerCountryId, id)] =
              (base - 20).clamp(-100, 100);
        }
      }
    } else {
      final relationDelta = scenario == WorldScenario.peaceful ? 8 : -3;
      for (final entry in state.relations.entries) {
        relations[entry.key] = (entry.value + relationDelta).clamp(-100, 100);
      }
      for (final id in state.countries.keys) {
        if (id == state.playerCountryId) continue;
        final key = relationKey(state.playerCountryId, id);
        relations[key] =
            (relationBetween(state, state.playerCountryId, id) + relationDelta)
                .clamp(-100, 100);
      }
    }

    final regions = <String, RegionState>{};
    for (final entry in state.regions.entries) {
      final region = entry.value;
      if (scenario != WorldScenario.regionalCrisis) {
        regions[entry.key] = region;
        continue;
      }
      final isHotspot = hotspots.contains(region.ownerId);
      regions[entry.key] = region.copyWith(
        unrest: (region.unrest + (isHotspot ? 14 : 2)).clamp(0.0, 100.0),
      );
    }

    return state.copyWith(
      countries: countries,
      relations: relations,
      regions: regions,
    );
  }

  static WorldState _applyChallenge(WorldState state, GameChallenge challenge) {
    if (challenge == GameChallenge.none ||
        challenge == GameChallenge.smallPower ||
        challenge == GameChallenge.pacifist ||
        challenge == GameChallenge.shortShift ||
        challenge == GameChallenge.marathon) {
      return state;
    }

    final playerId = state.playerCountryId;
    final player = state.player;
    final countries = <String, CountryState>{...state.countries};
    final relations = <String, int>{...state.relations};
    final alliances = [...state.alliances];
    final sanctions = [...state.sanctions];
    final ranked =
        state.countries.values
            .where(
              (country) =>
                  country.id != playerId &&
                  country.sovereign &&
                  !country.collapsed,
            )
            .toList(growable: false)
          ..sort((a, b) => b.gdp.compareTo(a.gdp));

    switch (challenge) {
      case GameChallenge.debtLoop:
        countries[playerId] = player.copyWith(
          debt: player.gdp * 1.2,
          treasury: math.max(0, player.treasury * 0.3),
        );
        break;
      case GameChallenge.isolation:
        for (final country in ranked.take(10)) {
          relations[relationKey(playerId, country.id)] = -35;
        }
        alliances.removeWhere((alliance) => alliance.involves(playerId));
        break;
      case GameChallenge.armsRace:
        for (final entry in countries.entries) {
          final country = entry.value;
          final extra = entry.key == playerId ? 0.02 : 0.012;
          countries[entry.key] = country.copyWith(
            militaryShare: (country.militaryShare + extra).clamp(0.01, 0.12),
            army: country.army * 1.12,
          );
        }
        for (final country in ranked.take(6)) {
          final key = relationKey(playerId, country.id);
          relations[key] = (relationBetween(state, playerId, country.id) - 12)
              .clamp(-100, 100);
        }
        break;
      case GameChallenge.underSanctions:
        for (final country in ranked.take(5)) {
          sanctions.add(
            Sanction(
              senderId: country.id,
              targetId: playerId,
              startDay: 0,
              expiresDay: 365,
              severity: 2,
            ),
          );
        }
        break;
      case GameChallenge.none:
      case GameChallenge.smallPower:
      case GameChallenge.pacifist:
      case GameChallenge.shortShift:
      case GameChallenge.marathon:
        break;
    }

    return state.copyWith(
      countries: countries,
      relations: relations,
      alliances: alliances,
      sanctions: sanctions,
    );
  }

  /// Восстанавливает метаданные стран и стратегические признаки регионов
  /// для старых сохранений: суверенитет, столицу, порты, берег, рельеф.
  static WorldState attachCountryMetadata(WorldState state, WorldMapData map) {
    final sites = map.strategicSites;
    var changed = false;
    final countries = <String, CountryState>{...state.countries};
    for (final entry in state.countries.entries) {
      final meta = map.country(entry.key);
      if (meta == null) continue;
      var country = entry.value;
      final parentId = parentCountryFor(entry.key);
      if (country.parentId != parentId) {
        country = country.copyWith(parentId: parentId);
        changed = true;
      }
      if (meta.sovereign != country.sovereign) {
        country = country.copyWith(sovereign: meta.sovereign);
        changed = true;
      }
      final capital = sites?.capitalOf(entry.key);
      if (capital != null && capital.regionId.isNotEmpty) {
        if (country.capitalRegionId != capital.regionId) {
          country = country.copyWith(capitalRegionId: capital.regionId);
          changed = true;
        }
      } else if (sites == null && country.capitalRegionId.isNotEmpty) {
        country = country.copyWith(capitalRegionId: '');
        changed = true;
      }
      // Старые сохранения начинали все выборы в один день. Разносим их
      // при загрузке, чтобы лента новостей не превращалась в спам.
      if (country.government == GovernmentType.democracy &&
          country.lastElectionDay == 0) {
        final offset =
            entry.key.codeUnits.fold<int>(0, (sum, code) => sum * 31 + code) %
            365;
        country = country.copyWith(lastElectionDay: -offset);
        changed = true;
      }
      if (country.leader.isEmpty) {
        country = country.copyWith(
          leader: leaderFor(entry.key, country.government),
        );
        changed = true;
      }
      if (country.factions.isEmpty) {
        country = country.copyWith(factions: initialFactions(country));
        changed = true;
      }
      if (!identical(country, entry.value)) {
        countries[entry.key] = country;
      }
    }
    final regions = <String, RegionState>{...state.regions};
    var regionsChanged = false;
    for (final entry in state.regions.entries) {
      final country = countries[entry.value.ownerId];
      if (country == null) continue;
      final profile = sites?.regionOf(entry.key);
      final region = entry.value;
      final isCapital = profile?.isCapital ?? false;
      final landlocked = isLandlockedCountryId(region.ownerId);
      final isPort = landlocked ? false : (profile?.isPort ?? false);
      final coastal = landlocked ? false : (profile?.isCoastal ?? true);
      final terrain = profile == null
          ? region.terrain
          : _terrainFromStored(profile.terrain, region.mapX, region.mapY);
      final cityName = profile?.cityName ?? region.cityName;
      final cityPopulation = profile?.cityPopulation ?? region.cityPopulation;
      if (region.isCapital != isCapital ||
          region.isPort != isPort ||
          region.isCoastal != coastal ||
          region.terrain != terrain ||
          region.cityName != cityName ||
          region.cityPopulation != cityPopulation) {
        regions[entry.key] = region.copyWith(
          isCapital: isCapital,
          isPort: isPort,
          isCoastal: coastal,
          terrain: terrain,
          cityName: cityName,
          cityPopulation: cityPopulation,
        );
        regionsChanged = true;
      }
    }
    return changed || regionsChanged
        ? state.copyWith(
            countries: countries,
            regions: regionsChanged ? regions : null,
          )
        : state;
  }

  /// Восстанавливает соседство регионов для старых сейвов без поля neighbors.
  static WorldState attachNeighbors(WorldState state, WorldMapData map) {
    final byId = <String, MapRegion>{
      for (final region in map.regions) region.id: region,
    };
    var changed = false;
    final regions = <String, RegionState>{...state.regions};
    for (final entry in state.regions.entries) {
      final mapRegion = byId[entry.key];
      if (mapRegion == null || entry.value.neighbors.isNotEmpty) continue;
      final neighbors = <String>[
        for (final index in mapRegion.neighbors)
          if (index >= 0 && index < map.regions.length) map.regions[index].id,
      ];
      if (neighbors.isEmpty) continue;
      regions[entry.key] = entry.value.copyWith(neighbors: neighbors);
      changed = true;
    }
    return changed ? state.copyWith(regions: regions) : state;
  }

  /// Для старых сейвов: армия из населения и гарнизоны по регионам.
  static WorldState ensureArmies(WorldState state) {
    final anyTroops = state.regions.values.any((region) => region.troops > 0);
    final regions = <String, RegionState>{...state.regions};
    final countries = <String, CountryState>{...state.countries};
    var changed = false;

    for (final entry in state.countries.entries) {
      var country = entry.value;
      if (country.collapsed) continue;
      if (country.army <= 0) {
        country = country.copyWith(army: country.population * 2);
        changed = true;
      }
      final owned = regions.values
          .where((region) => region.ownerId == country.id)
          .toList(growable: false);
      if (!anyTroops && owned.isNotEmpty) {
        final per = country.army / owned.length;
        for (final region in owned) {
          regions[region.id] = region.copyWith(troops: per);
        }
        changed = true;
      }
      countries[country.id] = country;
    }

    return changed
        ? state.copyWith(countries: countries, regions: regions)
        : state;
  }

  /// Привязывает ресурсные сектора к конкретным регионам. При захвате
  /// региона ресурс переходит к новому владельцу вместе с землёй.
  static void _assignResources(
    Map<String, RegionState> regions,
    Map<String, CountryState> countries,
    int seed,
  ) {
    for (final country in countries.values) {
      final exports = resourceExports(country.id).toList(growable: false);
      if (exports.isEmpty) continue;
      final owned = regions.values
          .where((region) => region.ownerId == country.id)
          .toList(growable: false);
      if (owned.isEmpty) continue;
      final used = <String>{};
      // Крупные страны имеют несколько ресурсных регионов на каждый ресурс:
      // потеря одного региона не обнуляет весь экспорт.
      final perKind =
          1 + (owned.length >= 8 ? 1 : 0) + (owned.length >= 24 ? 1 : 0);
      for (final kind in exports) {
        final candidates =
            owned
                .where((region) => !used.contains(region.id))
                .toList(growable: false)
              ..sort((a, b) {
                final scoreA =
                    _resourceScore(a, kind) +
                    _seedUnit(seed, 'res|${a.id}|${kind.code}') * 0.35;
                final scoreB =
                    _resourceScore(b, kind) +
                    _seedUnit(seed, 'res|${b.id}|${kind.code}') * 0.35;
                final byScore = scoreB.compareTo(scoreA);
                if (byScore != 0) return byScore;
                return a.id.compareTo(b.id);
              });
        var assigned = 0;
        for (final region in candidates) {
          if (assigned >= perKind) break;
          if (used.contains(region.id)) continue;
          used.add(region.id);
          regions[region.id] = region.copyWith(resource: kind);
          assigned += 1;
        }
        if (assigned == 0) break;
      }
    }
  }

  static double _resourceScore(RegionState region, ResourceKind kind) {
    final population = math.max(0.01, region.population);
    switch (kind) {
      case ResourceKind.energy:
        final terrain = switch (region.terrain) {
          TerrainType.desert => 0.6,
          TerrainType.plains => 0.35,
          TerrainType.hills => 0.1,
          _ => 0.0,
        };
        return terrain + 1 / (1 + population) + (region.isCoastal ? 0.05 : 0);
      case ResourceKind.food:
        final terrain = switch (region.terrain) {
          TerrainType.plains => 0.6,
          TerrainType.jungle => 0.4,
          TerrainType.hills => 0.15,
          TerrainType.desert => -0.5,
          _ => 0.0,
        };
        return terrain + population / 50 + (region.isCoastal ? 0.05 : 0);
      case ResourceKind.metals:
        final terrain = switch (region.terrain) {
          TerrainType.mountains => 0.7,
          TerrainType.hills => 0.45,
          TerrainType.desert => 0.2,
          _ => 0.0,
        };
        return terrain + 1 / (1 + population) + region.development / 300;
      case ResourceKind.technology:
        final terrain = switch (region.terrain) {
          TerrainType.urban => 0.8,
          TerrainType.plains => 0.2,
          _ => 0.0,
        };
        return terrain +
            region.development / 100 +
            population / 40 +
            (region.isCapital ? 0.5 : 0);
    }
  }

  static void _distributeArmies(
    Map<String, RegionState> regions,
    Map<String, CountryState> countries,
  ) {
    final byCountry = <String, List<String>>{};
    for (final region in regions.values) {
      byCountry.putIfAbsent(region.ownerId, () => []).add(region.id);
    }
    for (final entry in byCountry.entries) {
      final country = countries[entry.key];
      if (country == null || entry.value.isEmpty) continue;
      final weights = <String, double>{};
      var totalWeight = 0.0;
      for (final regionId in entry.value) {
        final region = regions[regionId];
        if (region == null) continue;
        final bordersOther = region.neighbors.any((neighborId) {
          final neighbor = regions[neighborId];
          return neighbor != null && neighbor.ownerId != country.id;
        });
        final weight =
            math.max(0.01, region.population) *
            (region.isCapital ? 0.7 : 1.0) *
            (region.isPort ? 0.9 : 1.0) *
            (bordersOther ? 2.0 : 1.0);
        weights[regionId] = weight;
        totalWeight += weight;
      }
      if (totalWeight <= 0) continue;
      for (final regionId in entry.value) {
        final region = regions[regionId];
        if (region == null) continue;
        final weight = weights[regionId] ?? 0;
        regions[regionId] = region.copyWith(
          troops: country.army * weight / totalWeight,
        );
      }
    }
  }
}
