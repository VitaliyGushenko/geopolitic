import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/services/game/world_factory.dart';

void main() {
  late WorldMapData map;

  setUpAll(() {
    final source = File('assets/map/world.json').readAsStringSync();
    map = WorldMapData.fromJson(jsonDecode(source) as Map<String, dynamic>);
  });

  test('в новом мире нет столиц и морских портов', () {
    final state = WorldFactory.create(map, 'RUS');
    expect(
      state.countries.values.every(
        (country) => country.capitalRegionId.isEmpty,
      ),
      isTrue,
    );
    expect(
      state.regions.values.any((region) => region.isCapital || region.isPort),
      isFalse,
    );
  });

  test('старый сейв очищает столицы и порты при загрузке', () {
    final state = WorldFactory.create(map, 'RUS');
    final capital = state.regions['RU-MOS']!;
    final port = state.regions['RU-LEN'] ?? state.regions.values.first;
    final broken = state.copyWith(
      countries: {
        ...state.countries,
        'RUS': state.countries['RUS']!.copyWith(capitalRegionId: 'RU-MOS'),
      },
      regions: {
        ...state.regions,
        'RU-MOS': capital.copyWith(isCapital: true, isPort: true),
        port.id: port.copyWith(isPort: true),
      },
    );

    final fixed = WorldFactory.attachCountryMetadata(broken, map);
    expect(fixed.countries['RUS']!.capitalRegionId, isEmpty);
    expect(fixed.regions['RU-MOS']!.isCapital, isFalse);
    expect(fixed.regions['RU-MOS']!.isPort, isFalse);
    expect(fixed.regions[port.id]!.isPort, isFalse);
  });
}
