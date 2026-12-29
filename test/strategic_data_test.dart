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

  test('столицы привязаны к реальным регионам', () {
    final state = WorldFactory.create(map, 'DEU', seed: 12345);
    expect(state.countries['DEU']!.capitalRegionId, 'DE-BE');
    expect(state.countries['USA']!.capitalRegionId, 'US-DC');
    expect(state.countries['RUS']!.capitalRegionId, 'RU-MOS');
    expect(state.regions['DE-BE']!.isCapital, isTrue);
    expect(state.regions['DE-BE']!.cityName, isNotEmpty);
  });

  test('регионы внутри крупных стран различаются по ВВП на душу', () {
    final state = WorldFactory.create(map, 'DEU', seed: 12345);
    double ratio(String countryId) {
      final regions = state.regions.values
          .where((region) => region.ownerId == countryId)
          .map((region) => region.gdp / (region.population * 1000))
          .toList()
        ..sort();
      return regions.last / regions.first;
    }

    expect(ratio('RUS'), greaterThan(2.0));
    expect(ratio('CHN'), greaterThan(2.0));
    expect(ratio('IND'), greaterThan(2.0));
    expect(ratio('DEU'), greaterThan(2.0));
  });

  test('порты не появляются у стран без выхода к морю', () {
    for (final entry in sites.ports.entries) {
      expect(
        sim.isLandlockedCountryId(entry.key),
        isFalse,
        reason: '${entry.key} без выхода к морю',
      );
    }
  });

  test('у стран есть объяснимый национальный план', () {
    final state = WorldFactory.create(map, 'DEU', seed: 12345);
    final plan = sim.nationalPlanFor(state, 'DEU');
    expect(plan.reason, isNotEmpty);
    expect(plan.goal, isA<sim.AiGoal>());
    expect(
      state.countries.values.where((country) => country.sovereign).length,
      greaterThan(150),
    );
  });

  test('память о войне и доверие постепенно затухают', () {
    final base = WorldFactory.create(map, 'DEU', seed: 12345);
    final country = base.countries['DEU']!;
    final withMemory = base.copyWith(
      countries: {
        ...base.countries,
        'DEU': country.copyWith(
          memory: country.memory.copyWith(
            trust: {'FRA': 60},
            grudges: {'RUS': 60},
          ),
        ),
      },
    );
    final next = sim.decayMemories(withMemory);
    expect(next.countries['DEU']!.memory.trustOf('FRA'), lessThan(60));
    expect(next.countries['DEU']!.memory.grudgeOf('RUS'), lessThan(60));
  });
}
