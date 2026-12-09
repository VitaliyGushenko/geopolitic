import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/services/game/seed_code.dart';
import 'package:geopolitica/services/meta/meta_progress.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

void main() {
  test('код мира кодируется и декодируется', () {
    final code = SeedCode.encode(123456789);
    expect(code, hasLength(6));
    expect(SeedCode.decode(code), 123456789);
    expect(SeedCode.decode(' ${code.toLowerCase()} '), 123456789);
    expect(SeedCode.decode(''), isNull);
    expect(SeedCode.decode('!!!'), isNull);
  });

  test('набор достижений достаточен для мета-прогресса', () {
    expect(achievementDefinitions.length, greaterThanOrEqualTo(24));
  });

  test('история партии сохраняет запись и достижение', () async {
    final directory = await Directory.systemTemp.createTemp('geo_meta_test');
    addTearDown(() => directory.delete(recursive: true));
    final state = sim.endGame(
      sim.WorldState(
        seed: 424242,
        day: 365,
        playerCountryId: 'AAA',
        countries: {
          'AAA': sim.CountryState(
            id: 'AAA',
            name: 'Тестландия',
            population: 10,
            gdp: 50,
            taxRate: 0.28,
            militaryShare: 0.02,
            socialShare: 0.12,
            intelShare: 0.005,
            infraShare: 0.03,
            debt: 5,
            treasury: 10,
            stability: 80,
            infrastructure: 50,
            tech: 5,
            manpower: 1,
            army: 10,
          ),
        },
        regions: {
          'AAA-1': sim.RegionState(
            id: 'AAA-1',
            name: 'Север',
            countryId: 'AAA',
            ownerId: 'AAA',
            neighbors: const [],
            troops: 10,
            population: 10,
            gdp: 50,
            unrest: 0,
            fortification: 0,
          ),
        },
        news: const [],
        config: sim.EconomyConfig.defaults,
        ambition: sim.NationalAmbition.survival,
      ),
      sim.GameEndReason.playerEnded,
    );
    final repository = MetaProgressRepository(directory: directory);
    final progress = await repository.recordRun(state);

    expect(progress.runs, hasLength(1));
    expect(progress.runs.first.countryName, 'Тестландия');
    expect(progress.runs.first.seedCode, SeedCode.encode(424242));
    expect(progress.has('first_run'), isTrue);
    expect(progress.has('first_win'), isTrue);
  });
}
