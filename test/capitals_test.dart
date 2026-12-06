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

  test('столицы крупных стран стоят в реальных столичных регионах', () {
    final state = WorldFactory.create(map, 'RUS');
    const expected = {
      'RUS': 'RU-MOS',
      'USA': 'US-DC',
      'DEU': 'DE-BE',
      'FRA': 'FRA-le-de-france',
      'GBR': 'GBR-greater-london',
      'CHN': 'CN-BJ',
      'IND': 'IN-DL',
      'BRA': 'BR-DF',
      'UKR': 'UA-30',
      'BLR': 'BY-HM',
      'KAZ': 'KZ-AST',
    };
    for (final entry in expected.entries) {
      expect(
        state.countries[entry.key]?.capitalRegionId,
        entry.value,
        reason: 'Столица ${entry.key}',
      );
    }
  });

  test('у каждой страны ровно одна столица', () {
    final state = WorldFactory.create(map, 'DEU');
    for (final country in state.countries.values) {
      final owned = state.regions.values.where(
        (region) => region.ownerId == country.id,
      );
      if (owned.isEmpty) continue;
      final capitals = owned.where((region) => region.isCapital).toList();
      expect(capitals, hasLength(1), reason: country.id);
      expect(capitals.single.id, country.capitalRegionId);
    }
  });

  test('старый сейв с неверной столицей исправляется при загрузке', () {
    final state = WorldFactory.create(map, 'RUS');
    final oldCapital = state.regions['RU-KOS']!;
    final newCapital = state.regions['RU-MOS']!;
    final broken = state.copyWith(
      countries: {
        ...state.countries,
        'RUS': state.countries['RUS']!.copyWith(capitalRegionId: 'RU-KOS'),
      },
      regions: {
        ...state.regions,
        'RU-KOS': oldCapital.copyWith(isCapital: true),
        'RU-MOS': newCapital.copyWith(isCapital: false),
      },
    );

    final fixed = WorldFactory.attachCountryMetadata(broken, map);
    expect(fixed.countries['RUS']!.capitalRegionId, 'RU-MOS');
    expect(fixed.regions['RU-MOS']!.isCapital, isTrue);
    expect(fixed.regions['RU-KOS']!.isCapital, isFalse);
  });
}
