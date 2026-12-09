import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/game_controller.dart';
import 'package:geopolitica/services/game/world_factory.dart';

void main() {
  test('первый день игры проходим без подсказок извне', () async {
    final source = File('assets/map/world.json').readAsStringSync();
    final map = WorldMapData.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
    final state = WorldFactory.create(map, 'DEU');
    final controller = GameController(state);

    expect(controller.advisorHint, isNotNull);
    expect(controller.state.day, 0);
    expect(controller.state.gameEnd, isNull);
    expect(controller.country.gdp, greaterThan(0));
    expect(controller.country.treasury.isFinite, isTrue);
    expect(controller.country.stability, inInclusiveRange(0, 100));

    await controller.advanceDayAsync();

    expect(controller.state.day, 1);
    expect(controller.state.gameEnd, isNull);
    expect(controller.state.player.gdp, greaterThan(0));
    expect(controller.state.player.army.isFinite, isTrue);
    expect(controller.state.news, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
