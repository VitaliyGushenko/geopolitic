import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:geopolitica/features/map/country_profiles.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';

WorldMapData _realMapWithProfiles() {
  final world = jsonDecode(
    File('assets/map/world.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final profilesJson = jsonDecode(
    File('assets/map/country_profiles.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  // Профили передаём напрямую, без rootBundle: тест проверяет реальные данные.
  return WorldMapData.fromJson(
    world,
    countryProfiles: CountryProfiles.fromJson(profilesJson),
  );
}

void main() {
  test('профили стран дают реальное разнообразие старта', () {
    final map = _realMapWithProfiles();
    final state = WorldFactory.create(map, 'DEU');

    final japan = state.countries['JPN']!;
    expect(japan.debt / japan.gdp, greaterThan(2.0));

    expect(state.countries['USA']!.militaryShare, greaterThan(0.03));
    expect(state.countries['ISR']!.militaryShare, greaterThan(0.05));
    expect(state.countries['UKR']!.militaryShare, greaterThan(0.05));

    final sovereign = state.countries.values
        .where((country) => country.sovereign)
        .toList(growable: false);
    final taxValues = sovereign.map((c) => c.taxRate).toList()..sort();
    final militaryValues =
        sovereign.map((c) => c.militaryShare).toList()..sort();
    final corruptionValues = sovereign.map((c) => c.corruption).toList()
      ..sort();
    final debtValues = sovereign
        .map((c) => c.debt / c.gdp)
        .toList()
      ..sort();

    expect(taxValues.first, lessThan(0.22));
    expect(taxValues.last, greaterThan(0.40));
    expect(militaryValues.first, lessThanOrEqualTo(0.012));
    expect(militaryValues.last, greaterThanOrEqualTo(0.06));
    expect(corruptionValues.first, lessThan(10));
    expect(corruptionValues.last, greaterThan(45));
    expect(debtValues.last, greaterThan(1.5));

    // Стартовые армии больше не равны доле населения у всех.
    final usaArmy = state.countries['USA']!.army;
    final israelArmy = state.countries['ISR']!.army;
    expect(usaArmy, greaterThan(israelArmy));
    expect(
      state.countries['ISR']!.army / state.countries['ISR']!.population,
      greaterThan(0.01),
    );

    // Правительства не сводятся к одной категории.
    final governments = sovereign.map((c) => c.government).toSet();
    expect(governments.length, 3);
    final hybrids = sovereign
        .where((c) => c.government == sim.GovernmentType.hybrid)
        .length;
    expect(hybrids, lessThan(sovereign.length * 0.7));

    // У стран разные бюджеты и фокусы исследований.
    final uniqueBudgets = sovereign
        .map(
          (c) =>
              '${c.taxRate.toStringAsFixed(3)}|'
              '${c.militaryShare.toStringAsFixed(3)}|'
              '${c.debtRatio.toStringAsFixed(2)}',
        )
        .toSet();
    expect(uniqueBudgets.length, greaterThan(sovereign.length * 0.8));
    expect(sovereign.map((c) => c.researchFocus).toSet().length, greaterThan(2));
  });

  test('код мира меняет стартовые отношения', () {
    final map = _realMapWithProfiles();
    final first = WorldFactory.create(map, 'DEU', seed: 101);
    final second = WorldFactory.create(map, 'DEU', seed: 202);
    final keys = {...first.relations.keys, ...second.relations.keys};
    final different = keys
        .where((key) => first.relations[key] != second.relations[key])
        .length;
    expect(keys, isNotEmpty);
    expect(different, greaterThan(0));
  });

  test('мир на профилях стабилен в течение года', () {
    final map = _realMapWithProfiles();
    var state = WorldFactory.create(map, 'DEU');
    for (var day = 0; day < 365; day += 1) {
      state = sim.advanceDay(state).state;
    }
    expect(state.day, 365);
    for (final country in state.countries.values) {
      expect(country.gdp.isFinite, isTrue);
      expect(country.stability.isFinite, isTrue);
      expect(country.stability, inInclusiveRange(0, 100));
      expect(country.army.isFinite, isTrue);
    }
    expect(state.player.gdp, greaterThan(0));
  });
}
