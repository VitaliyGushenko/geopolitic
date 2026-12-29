import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/services/game/save_repository.dart';
import 'package:geopolitica/services/game/save_transfer.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

sim.WorldState testState() {
  final a = sim.CountryState(
    id: 'AAA',
    name: 'Тестландия',
    population: 50,
    gdp: 1000,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: 400,
    treasury: 20,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
  );
  return sim.WorldState(
    seed: 42,
    day: 12,
    playerCountryId: 'AAA',
    countries: {'AAA': a},
    regions: {
      'AAA-1': sim.RegionState(
        id: 'AAA-1',
        name: 'AAA-1',
        countryId: 'AAA',
        ownerId: 'AAA',
        population: 50,
        gdp: 1000,
        unrest: 0,
        fortification: 0,
      ),
    },
    news: const [],
    config: sim.EconomyConfig.defaults,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('сохранение экспортируется и импортируется через текст', () {
    final state = testState();
    final text = SaveTransfer.exportState(state);

    expect(text, startsWith('GEO1:'));
    final restored = SaveTransfer.importState(text);

    expect(restored.day, 12);
    expect(restored.playerCountryId, 'AAA');
    expect(restored.countries['AAA']!.gdp, closeTo(1000, 1e-9));
    expect(restored.schemaVersion, sim.currentSaveSchemaVersion);
  });

  test('чужой текст не принимается как сохранение', () {
    expect(
      () => SaveTransfer.importState('not a save'),
      throwsA(isA<FormatException>()),
    );
  });

  test('репозиторий сохраняет и загружает мир через сжатый файл', () async {
    final saves = SaveRepository();
    await saves.save(99, testState());
    final restored = await saves.load(99);
    await saves.delete(99);

    expect(restored, isNotNull);
    expect(restored!.day, 12);
    expect(restored.playerCountryId, 'AAA');
  });

  test('метаданные слота пишутся вместе с сохранением и чистятся', () async {
    final saves = SaveRepository();
    await saves.save(99, testState());

    final info = await saves.info(99);
    expect(info, isNotNull);
    expect(info!.countryName, 'Тестландия');
    expect(info.day, 12);
    expect(info.difficulty, 'normal');
    expect(info.scenario, 'standard');
    expect(info.savedAt, isNotNull);

    await saves.delete(99);
    expect(await saves.info(99), isNull);
  });
}
