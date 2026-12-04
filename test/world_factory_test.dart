import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';

void main() {
  test('реальная карта превращается в играбельный мир', () {
    final source = File('assets/map/world.json').readAsStringSync();
    final map = WorldMapData.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
    var state = WorldFactory.create(map, 'DEU');

    expect(state.countries.length, greaterThan(190));
    expect(state.regions.length, greaterThan(1500));
    expect(state.player.name, 'Германия');
    expect(state.player.gdp, greaterThan(0));
    expect(state.player.population, greaterThan(0));
    expect(state.player.aiProfile, isA<sim.AiProfile>());
    expect(state.player.continent, isNotEmpty);
    expect(state.ambition, sim.NationalAmbition.survival);
    expect(state.alliances.any((alliance) => alliance.name == 'НАТО'), isTrue);
    expect(
      state.alliances.any((alliance) => alliance.name == 'Европейский союз'),
      isTrue,
    );
    expect(state.alliances.any((alliance) => alliance.name == 'ОДКБ'), isTrue);
    expect(sim.militaryAllianceOf(state, 'DEU')?.name, 'НАТО');
    expect(state.aiDifficulty, sim.AiDifficulty.normal);
    expect(sim.relationBetween(state, 'DEU', 'FRA'), greaterThan(0));
    expect(sim.relationBetween(state, 'DEU', 'RUS'), lessThan(0));
    expect(
      WorldFactory.create(
        map,
        'DEU',
        difficulty: sim.AiDifficulty.hard,
        ambition: sim.NationalAmbition.greatPower,
      ).ambition,
      sim.NationalAmbition.greatPower,
    );
    expect(
      state.regions.values.any((region) => region.neighbors.isNotEmpty),
      isTrue,
    );

    final deuRegion = state.regions.values.firstWhere(
      (region) => region.countryId == 'DEU' && region.neighbors.isNotEmpty,
    );
    final stripped = state.copyWith(
      regions: {
        for (final entry in state.regions.entries)
          entry.key: entry.value.copyWith(neighbors: const []),
      },
    );
    final restored = WorldFactory.attachNeighbors(stripped, map);
    expect(restored.regions[deuRegion.id]!.neighbors, isNotEmpty);

    for (var day = 0; day < 365; day += 1) {
      state = sim.advanceDay(state).state;
    }

    expect(state.day, 365);
    expect(state.player.gdp, greaterThan(0));
    expect(state.player.stability, inInclusiveRange(0, 100));
    expect(state.news, isNotEmpty);
  });
}
