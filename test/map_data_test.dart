import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';

void main() {
  late WorldMapData data;

  setUpAll(() {
    final source = File('assets/map/world.json').readAsStringSync();
    final json = jsonDecode(source) as Map<String, dynamic>;
    data = WorldMapData.fromJson(json);
  });

  test('малые страны и мелкие единицы агрегированы', () {
    expect(data.regions.length, lessThan(3000));
    expect(data.countries['BEL']!.regionCount, 1);
    expect(data.countries['NLD']!.regionCount, 1);
    expect(data.countries['CHE']!.regionCount, 1);
    expect(data.countries['GRC']!.regionCount, 1);
    expect(data.countries['BLR']!.nameRu, 'Беларусь');
    expect(data.countries['DEU']!.regionCount, 16);
    expect(data.countries['RUS']!.regionCount, greaterThan(50));
    expect(data.countries['TUR']!.regionCount, greaterThan(50));
    expect(data.countries['FRA']!.regionCount, lessThan(30));
    expect(data.countries['GBR']!.regionCount, lessThan(30));
  });

  test('соседние страны получают разные цвета', () {
    var checked = 0;
    for (final region in data.regions) {
      for (final neighborIndex in region.neighbors) {
        final neighbor = data.regions[neighborIndex];
        if (neighbor.country == region.country) continue;

        final left = data.colorIndex[region.country];
        final right = data.colorIndex[neighbor.country];
        expect(
          left,
          isNot(right),
          reason: '${region.country} и ${neighbor.country} одного цвета',
        );
        checked += 1;
      }
    }
    expect(checked, greaterThan(100));
  });
}
