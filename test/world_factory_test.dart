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

    for (var day = 0; day < 365; day += 1) {
      state = sim.advanceDay(state).state;
    }

    expect(state.day, 365);
    expect(state.player.gdp, greaterThan(0));
    expect(state.player.stability, inInclusiveRange(0, 100));
    expect(state.news, isNotEmpty);
  });
}
