import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/strategic_sites.dart';
import 'package:geopolitica/services/game/world_factory.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

void main() {
  late WorldMapData map;
  late StrategicSites sites;

  setUpAll(() {
    final source = File('assets/map/world.json').readAsStringSync();
    final sitesSource = File(
      'assets/map/strategic_sites.json',
    ).readAsStringSync();
    sites = StrategicSites.fromJson(
      jsonDecode(sitesSource) as Map<String, dynamic>,
    );
    map = WorldMapData.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
      strategicSites: sites,
    );
  });

  test('у каждой страны есть реальная столица в своём регионе', () {
    final state = WorldFactory.create(map, 'RUS');
    for (final country in map.countries.values) {
      final capital = sites.capitalOf(country.id);
      expect(capital, isNotNull, reason: '${country.id} без столицы');
      final region = state.regions[capital!.regionId];
      expect(region, isNotNull, reason: '${country.id}: регион столицы');
      expect(region!.ownerId, country.id);
      expect(region.isCapital, isTrue);
      expect(state.countries[country.id]!.capitalRegionId, capital.regionId);
    }
  });

  test('порты стоят на берегу и принадлежат своей стране', () {
    final state = WorldFactory.create(map, 'RUS');
    for (final entry in sites.ports.entries) {
      final countryId = entry.key;
      if (sim.isLandlockedCountryId(countryId)) {
        fail('$countryId не имеет выхода к морю, но получил порт');
      }
      for (final port in entry.value) {
        final region = state.regions[port.regionId];
        expect(region, isNotNull);
        expect(region!.ownerId, countryId);
        expect(region.isPort, isTrue);
        expect(region.isCoastal, isTrue);
        expect(port.name, isNotEmpty);
      }
    }
  });

  test('старый сейв восстанавливает столицы и порты из данных карты', () {
    final state = WorldFactory.create(map, 'RUS');
    final capital = sites.capitalOf('RUS')!;
    final port = sites.portsOf('RUS').first;
    final broken = state.copyWith(
      countries: {
        ...state.countries,
        'RUS': state.countries['RUS']!.copyWith(capitalRegionId: ''),
      },
      regions: {
        ...state.regions,
        capital.regionId: state.regions[capital.regionId]!.copyWith(
          isCapital: false,
          isPort: false,
          isCoastal: false,
        ),
        port.regionId: state.regions[port.regionId]!.copyWith(isPort: false),
      },
    );

    final fixed = WorldFactory.attachCountryMetadata(broken, map);
    expect(fixed.countries['RUS']!.capitalRegionId, capital.regionId);
    expect(fixed.regions[capital.regionId]!.isCapital, isTrue);
    expect(fixed.regions[port.regionId]!.isPort, isTrue);
  });
}
