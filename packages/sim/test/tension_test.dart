import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState tensionCountry(
  String id, {
  double gdp = 500,
  double population = 50,
  double army = 100,
  double treasury = 50,
  AiProfile profile = AiProfile.defender,
}) {
  return CountryState(
    id: id,
    name: id,
    population: population,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: treasury,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: population * 0.005,
    army: army,
    aiProfile: profile,
  );
}

RegionState tensionRegion(
  String id, {
  required String country,
  required List<String> neighbors,
  double troops = 0,
  double gdp = 100,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: troops,
    population: 10,
    gdp: gdp,
    unrest: 0,
    fortification: 0,
  );
}

/// AAA граничит с BBB двумя регионами из четырёх, BBB — двумя регионами.
WorldState tensionWorld({
  int seed = 7,
  int day = 10,
  double aaaBorder = 25,
  double aaaInterior = 25,
  double bbbBorder = 25,
  double bbbInterior = 25,
  int relation = 0,
  AiProfile bbbProfile = AiProfile.defender,
}) {
  final aaaArmy = aaaBorder * 2 + aaaInterior * 2;
  final bbbArmy = bbbBorder + bbbInterior;
  return WorldState(
    seed: seed,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': tensionCountry('AAA', gdp: 1000, army: aaaArmy),
      'BBB': tensionCountry('BBB', army: bbbArmy, profile: bbbProfile),
      'CCC': tensionCountry('CCC', army: 30),
    },
    regions: {
      'AAA-1': tensionRegion(
        'AAA-1',
        country: 'AAA',
        neighbors: ['AAA-2', 'AAA-3', 'BBB-1'],
        troops: aaaBorder,
      ),
      'AAA-2': tensionRegion(
        'AAA-2',
        country: 'AAA',
        neighbors: ['AAA-1', 'AAA-4', 'BBB-1'],
        troops: aaaBorder,
      ),
      'AAA-3': tensionRegion(
        'AAA-3',
        country: 'AAA',
        neighbors: ['AAA-1', 'AAA-4'],
        troops: aaaInterior,
      ),
      'AAA-4': tensionRegion(
        'AAA-4',
        country: 'AAA',
        neighbors: ['AAA-2', 'AAA-3'],
        troops: aaaInterior,
      ),
      'BBB-1': tensionRegion(
        'BBB-1',
        country: 'BBB',
        neighbors: ['AAA-1', 'AAA-2', 'BBB-2'],
        troops: bbbBorder,
      ),
      'BBB-2': tensionRegion(
        'BBB-2',
        country: 'BBB',
        neighbors: ['BBB-1'],
        troops: bbbInterior,
      ),
      'CCC-1': tensionRegion(
        'CCC-1',
        country: 'CCC',
        neighbors: ['BBB-2'],
        troops: 30,
      ),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    relations: {relationKey('AAA', 'BBB'): relation},
  );
}

WorldState concentratedWorld({int day = 10, int seed = 7}) => tensionWorld(
  day: day,
  seed: seed,
  aaaBorder: 90,
  aaaInterior: 10,
  bbbBorder: 10,
  bbbInterior: 90,
);

void main() {
  group('напряжённость на границе', () {
    test('равномерное распределение войск не считается угрозой', () {
      final state = tensionWorld();

      expect(borderTroops(state, 'AAA', 'BBB'), 50);
      expect(borderTroops(state, 'BBB', 'AAA'), 25);
      expect(borderTension(state, 'AAA', 'BBB').isThreat, isFalse);
      expect(threatsTo(state, 'BBB'), isEmpty);
    });

    test('пороги тревоги и угрозы срабатывают на 4 и 5 тыс. на регион', () {
      const calm = BorderTension(
        fromId: 'AAA',
        toId: 'BBB',
        troops: 18,
        opposing: 21.3,
        share: 0.06,
        concentration: 0.89,
        level: 20,
      );
      const alert = BorderTension(
        fromId: 'AAA',
        toId: 'BBB',
        troops: 24,
        opposing: 21.3,
        share: 0.08,
        concentration: 1.18,
        level: 32,
      );
      const threat = BorderTension(
        fromId: 'AAA',
        toId: 'BBB',
        troops: 30,
        opposing: 21.3,
        share: 0.10,
        concentration: 1.48,
        level: 39,
      );

      expect(calm.isAlert, isFalse);
      expect(calm.isThreat, isFalse);
      expect(alert.isAlert, isTrue);
      expect(alert.isThreat, isFalse);
      expect(threat.isAlert, isTrue);
      expect(threat.isThreat, isTrue);
    });

    test('сосредоточение войск у границы считается угрозой', () {
      final state = concentratedWorld();
      final tension = borderTension(state, 'AAA', 'BBB');

      expect(tension.troops, 180);
      expect(
        tension.concentration,
        greaterThanOrEqualTo(tensionMinConcentration),
      );
      expect(tension.level, greaterThanOrEqualTo(tensionThreatThreshold));
      expect(tension.isThreat, isTrue);
      expect(threatsTo(state, 'BBB').single.fromId, 'AAA');
      expect(threatsFrom(state, 'AAA').single.toId, 'BBB');
    });

    test('союзники и противники в войне не создают напряжённости', () {
      final base = concentratedWorld();
      final war = War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0);

      expect(threatsTo(base.copyWith(wars: [war]), 'BBB'), isEmpty);
      expect(
        threatsTo(
          base.copyWith(
            alliances: [
              const Alliance(
                id: 'AL-TEST',
                name: 'Тест',
                type: AllianceType.military,
                members: ['AAA', 'BBB'],
                founderId: 'AAA',
                createdDay: 0,
              ),
            ],
          ),
          'BBB',
        ),
        isEmpty,
      );
    });

    test('ИИ стягивает войска к границе потенциального агрессора', () {
      final state = concentratedWorld();
      final warned = advanceTension(state);
      final next = advanceTension(warned.copyWith(day: 13));

      expect(next.movements, isNotEmpty);
      final arrived = advanceArmyMovements(next);
      expect(
        arrived.regions['BBB-1']!.troops,
        greaterThan(state.regions['BBB-1']!.troops),
      );
      expect(
        arrived.regions['BBB-2']!.troops,
        lessThan(state.regions['BBB-2']!.troops),
      );
      expect(
        next.countries['BBB']!.armyMovementUsed,
        lessThanOrEqualTo(state.countries['BBB']!.armyMovementCapacity),
      );
    });

    test('ИИ начинает частичную мобилизацию, если стягивание продолжается', () {
      final warned = advanceTension(concentratedWorld());
      expect(warned.countries['BBB']!.mobilization, MobilizationLevel.none);

      final escalated = advanceTension(warned.copyWith(day: 13));
      final bbb = escalated.countries['BBB']!;
      expect(bbb.mobilization, MobilizationLevel.partial);
      expect(bbb.army, greaterThan(warned.countries['BBB']!.army));
    });

    test('ИИ сворачивает мобилизацию после отвода войск', () {
      final escalated = advanceTension(
        advanceTension(concentratedWorld()).copyWith(day: 13),
      );
      expect(
        escalated.countries['BBB']!.mobilization,
        MobilizationLevel.partial,
      );

      final regions = <String, RegionState>{...escalated.regions};
      for (final id in ['AAA-1', 'AAA-2']) {
        final region = regions[id]!;
        regions[id] = region.copyWith(troops: 0);
      }
      var state = escalated.copyWith(regions: regions);
      for (var day = 14; day <= 20; day += 1) {
        state = advanceTension(state.copyWith(day: day));
      }

      expect(state.countries['BBB']!.mobilization, MobilizationLevel.none);
      expect(state.news.any((item) => item.title == 'Демобилизация'), isTrue);
    });

    test('угроза игроку отмечается для частичной мобилизации', () {
      final state = tensionWorld(
        aaaBorder: 10,
        aaaInterior: 90,
        bbbBorder: 90,
        bbbInterior: 10,
      );
      final next = advanceTension(state);

      expect(next.countries['AAA']!.lastThreatDay, state.day);
      expect(
        mobilizationPlan(
          next,
          'AAA',
          target: MobilizationLevel.partial,
        ).available,
        isTrue,
      );
    });

    test('ИИ присылает официальное письмо с требованием отвести войска', () {
      final next = advanceTension(concentratedWorld());
      final note = next.pendingNote;

      expect(note, isNotNull);
      expect(note!.kind, NoteKind.troopWarning);
      expect(note.fromCountryId, 'BBB');
      expect(note.troopsAtBorder, 180);
      expect(note.text, contains('не хотим войны'));
      expect(troopWarningFactors(next, note), isNotEmpty);
      expect(
        next.news.any((item) => item.title == 'Официальное письмо'),
        isTrue,
      );
    });

    test(
      'письмо не приходит без сосредоточения и повторно в течение 14 дней',
      () {
        expect(advanceTension(tensionWorld()).pendingNote, isNull);

        var state = advanceTension(concentratedWorld(day: 10));
        state = respondToNote(state, withdraw: false).state;

        expect(advanceTension(state.copyWith(day: 13)).pendingNote, isNull);
        expect(advanceTension(state.copyWith(day: 25)).pendingNote, isNotNull);
      },
    );

    test('отвод войск снижает напряжённость и улучшает отношения', () {
      final warned = advanceTension(concentratedWorld());
      final result = respondToNote(warned, withdraw: true);
      final state = result.state;

      expect(result.ok, isTrue);
      expect(state.pendingNote, isNull);
      expect(relationBetween(state, 'AAA', 'BBB'), 10);
      expect(borderTroops(state, 'AAA', 'BBB'), lessThan(180));
      expect(borderTension(state, 'AAA', 'BBB').isThreat, isFalse);
    });

    test('игнорирование письма портит отношения', () {
      final warned = advanceTension(concentratedWorld());
      final state = respondToNote(warned, withdraw: false).state;

      expect(state.pendingNote, isNull);
      expect(relationBetween(state, 'AAA', 'BBB'), -8);
      expect(borderTroops(state, 'AAA', 'BBB'), 180);
    });

    test('игрок может сам отвести войска от границы', () {
      final state = playerWithdrawsFromBorder(concentratedWorld(), 'BBB');

      expect(borderTroops(state, 'AAA', 'BBB'), lessThan(180));
      expect(relationBetween(state, 'AAA', 'BBB'), 5);
      expect(
        state.countries['AAA']!.army,
        concentratedWorld().countries['AAA']!.army,
      );
    });

    test('страна под угрозой активнее ищет военный союз', () {
      int firstAllianceDay(int seed, {required bool threatened}) {
        var state = concentratedWorld(
          day: 1,
          seed: seed,
        ).copyWith(relations: {relationKey('BBB', 'CCC'): 60});
        for (var day = 1; day <= 300; day += 1) {
          state = advanceAlliances(
            state.copyWith(day: day),
            threatenedIds: threatened ? const {'BBB'} : const {},
          );
          if (isInMilitaryAlliance(state, 'BBB')) return day;
        }
        return 999;
      }

      for (var seed = 1; seed <= 5; seed += 1) {
        expect(
          firstAllianceDay(seed, threatened: true),
          lessThanOrEqualTo(firstAllianceDay(seed, threatened: false)),
        );
      }
    });

    test('письмо и память о предупреждениях переживают сохранение', () {
      final state = advanceTension(concentratedWorld());
      final decoded = SaveCodec.decode(SaveCodec.encode(state));

      expect(decoded.pendingNote, isNotNull);
      expect(decoded.pendingNote!.fromCountryId, 'BBB');
      expect(decoded.warningDays[relationKey('AAA', 'BBB')], state.day);
    });

    test('сохранение v13 мигрирует до текущей схемы', () {
      final json = SaveCodec.encode(advanceTension(concentratedWorld()));
      json['schemaVersion'] = 13;
      json.remove('pendingNote');
      json.remove('warningDays');
      final rawCountries = json['countries'] as Map<String, dynamic>;
      for (final value in rawCountries.values) {
        (value as Map<String, dynamic>).remove('mobilizedDay');
      }

      final decoded = SaveCodec.decode(json);

      expect(decoded.schemaVersion, currentSaveSchemaVersion);
      expect(decoded.pendingNote, isNull);
      expect(decoded.warningDays, isEmpty);
      expect(decoded.countries['BBB']!.mobilizedDay, neverMobilizedDay);
    });
  });
}
