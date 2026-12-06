import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';

void main() {
  test('сценарии меняют стартовые условия мира', () {
    final source = File('assets/map/world.json').readAsStringSync();
    final map = WorldMapData.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
    final standard = WorldFactory.create(map, 'DEU');
    final crisis = WorldFactory.create(
      map,
      'DEU',
      scenario: WorldScenario.regionalCrisis,
    );
    final blocs = WorldFactory.create(
      map,
      'DEU',
      scenario: WorldScenario.blocConfrontation,
    );
    final peaceful = WorldFactory.create(
      map,
      'DEU',
      scenario: WorldScenario.peaceful,
    );

    expect(crisis.player.stability, lessThan(standard.player.stability));
    expect(
      blocs.player.militaryShare,
      greaterThan(standard.player.militaryShare),
    );
    expect(
      sim.relationBetween(blocs, 'DEU', 'RUS'),
      lessThan(sim.relationBetween(standard, 'DEU', 'RUS')),
    );
    expect(peaceful.player.stability, greaterThan(standard.player.stability));
  });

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
    expect(state.countries['GIB']?.sovereign, isFalse);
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

    final oldSave = state.copyWith(
      countries: {
        for (final entry in state.countries.entries)
          entry.key: entry.value.copyWith(sovereign: true),
      },
    );
    final withMetadata = WorldFactory.attachCountryMetadata(oldSave, map);
    expect(withMetadata.countries['GIB']!.sovereign, isFalse);

    for (var day = 0; day < 365; day += 1) {
      state = sim.advanceDay(state).state;
    }

    expect(state.day, 365);
    expect(state.player.gdp, greaterThan(0));
    expect(state.player.stability, inInclusiveRange(0, 100));
    expect(state.news, isNotEmpty);

    final active = sim.activeCountryIds(state);
    for (final id in active) {
      final country = state.countries[id]!;
      var regionGdp = 0.0;
      var deployed = 0.0;
      for (final region in state.regions.values) {
        if (region.ownerId == id) regionGdp += region.gdp;
        if (region.controllerId == id) deployed += region.troops;
      }
      expect(
        regionGdp,
        closeTo(country.gdp, (country.gdp * 0.01).clamp(0.1, double.infinity)),
        reason: 'ВВП регионов $id должен совпадать с ВВП страны',
      );
      expect(
        deployed,
        lessThanOrEqualTo(country.army + 0.001),
        reason: 'Гарнизоны $id не должны превышать армию',
      );
    }
    for (final country in state.countries.values) {
      if (active.contains(country.id)) {
        expect(country.collapsed, isFalse);
      }
    }
  });
}
