import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';

/// Метрики «живого мира» на реальной карте.
void main() {
  test('3 года мира проходят пороги живости и баланса', () {
    final source = File('assets/map/world.json').readAsStringSync();
    final map = WorldMapData.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
    var state = WorldFactory.create(map, 'DEU');
    final startGdp = state.countries.values.fold<double>(
      0,
      (sum, country) => sum + country.gdp,
    );
    final startArmy = state.countries.values.fold<double>(
      0,
      (sum, country) => sum + country.army,
    );
    final active = <String, sim.War>{};
    final durations = <int>[];
    final regionChanges = <String, int>{};
    final previousController = {
      for (final region in state.regions.values) region.id: region.controllerId,
    };
    final newsTitles = <String, int>{};
    final tickTimes = <int>[];
    var maxActiveWars = 0;
    final involvedCountries = <String>{};

    for (var day = 0; day < 1095; day += 1) {
      final watch = Stopwatch()..start();
      state = sim.advanceDay(state).state;
      watch.stop();
      tickTimes.add(watch.elapsedMilliseconds);

      for (final region in state.regions.values) {
        if (previousController[region.id] != region.controllerId) {
          regionChanges[region.id] = (regionChanges[region.id] ?? 0) + 1;
          previousController[region.id] = region.controllerId;
        }
      }
      for (final item in state.news.where((item) => item.day == state.day)) {
        newsTitles[item.title] = (newsTitles[item.title] ?? 0) + 1;
      }
      final current = {for (final war in state.wars) war.id: war};
      for (final war in current.values) {
        involvedCountries.addAll(war.attackerSide);
        involvedCountries.addAll(war.defenderSide);
      }
      if (current.length > maxActiveWars) maxActiveWars = current.length;
      for (final entry in current.entries) {
        active.putIfAbsent(entry.key, () => entry.value);
        active[entry.key] = entry.value;
      }
      for (final id in active.keys.toList()) {
        if (!current.containsKey(id)) {
          final war = active.remove(id)!;
          durations.add(state.day - war.startDay);
        }
      }
    }

    durations.sort();
    final totalChanges = regionChanges.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );
    final worldGdp = state.countries.values.fold<double>(
      0,
      (sum, country) => sum + country.gdp,
    );
    final worldArmy = state.countries.values.fold<double>(
      0,
      (sum, country) => sum + country.army,
    );
    final gdpGrowth = worldGdp / startGdp - 1;
    final armyGrowth = worldArmy / startArmy - 1;
    final fullOccupations = newsTitles['Полная оккупация'] ?? 0;
    final wars = durations.length + active.length;
    final median = durations.isEmpty
        ? 0
        : durations[durations.length ~/ 2];
    final tradeTreaties = state.treaties
        .where((treaty) => treaty.type == sim.TreatyType.tradeAgreement)
        .length;
    final tradeShare = state.treaties.isEmpty
        ? 0
        : tradeTreaties / state.treaties.length;

    expect(wars, greaterThanOrEqualTo(5), reason: 'войны должны случаться');
    expect(median, greaterThanOrEqualTo(25), reason: 'войны не должны быть мгновенными');
    expect(maxActiveWars, lessThanOrEqualTo(8), reason: 'нет снежного кома войн');
    expect(
      fullOccupations,
      lessThanOrEqualTo((wars * 0.4).ceil()),
      reason: 'полная оккупация — исключение, а не норма',
    );
    expect(
      totalChanges,
      lessThanOrEqualTo(260),
      reason: 'карта не должна мигать каждую неделю',
    );
    expect(
      armyGrowth,
      lessThanOrEqualTo(gdpGrowth + 0.10),
      reason: 'армии не должны расти быстрее экономики',
    );
    expect(
      tradeShare,
      lessThanOrEqualTo(0.92),
      reason: 'договоры не должны быть одной торговлей',
    );
    expect(
      state.initiatives.length,
      greaterThanOrEqualTo(4),
      reason: 'ИИ должен проявлять инициативу',
    );
    expect(
      involvedCountries.length,
      greaterThanOrEqualTo(12),
      reason: 'война не должна быть делом двух стран',
    );
    expect(
      state.aiDecisions.where((item) => item.isStrategic).length,
      greaterThanOrEqualTo(20),
      reason: 'стратегические решения должны сохраняться',
    );
    for (final country in state.countries.values) {
      expect(country.gdp.isFinite, isTrue);
      expect(country.stability, inInclusiveRange(0, 100));
      expect(country.army.isFinite, isTrue);
    }
    final averageTick =
        tickTimes.fold<int>(0, (sum, value) => sum + value) / tickTimes.length;
    expect(
      averageTick,
      lessThan(250),
      reason: 'день не должен быть слишком дорогим для CI',
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
