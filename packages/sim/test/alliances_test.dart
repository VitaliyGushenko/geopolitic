import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  String continent = 'Europe',
  double gdp = 1000,
  double army = 100,
  AiProfile profile = AiProfile.defender,
}) {
  return CountryState(
    id: id,
    name: id,
    continent: continent,
    population: 50,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.4,
    treasury: gdp * 0.03,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: army,
    aiProfile: profile,
  );
}

RegionState _region(
  String id, {
  required String country,
  List<String> neighbors = const [],
  double troops = 10,
}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: neighbors,
    troops: troops,
    population: 20,
    gdp: 100,
    unrest: 0,
    fortification: 0,
  );
}

WorldState _world({
  Map<String, int> relations = const {},
  List<Alliance> alliances = const [],
}) {
  return WorldState(
    seed: 42,
    day: 10,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA', profile: AiProfile.defender),
      'BBB': _country('BBB', profile: AiProfile.defender),
      'CCC': _country('CCC', profile: AiProfile.defender),
      'DDD': _country('DDD', profile: AiProfile.trader),
    },
    regions: {
      'AAA-1': _region('AAA-1', country: 'AAA', neighbors: ['BBB-1']),
      'BBB-1': _region('BBB-1', country: 'BBB', neighbors: ['AAA-1', 'CCC-1']),
      'CCC-1': _region('CCC-1', country: 'CCC', neighbors: ['BBB-1']),
      'DDD-1': _region('DDD-1', country: 'DDD'),
    },
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    relations: relations,
    alliances: alliances,
  );
}

Alliance _military(List<String> members, {String name = 'Тестовый союз'}) {
  return Alliance(
    id: 'AL-1',
    name: name,
    type: AllianceType.military,
    members: members,
    founderId: members.first,
    createdDay: 0,
  );
}

void main() {
  WorldState seededWorld() {
    final base = _world();
    final countries = {...base.countries};
    for (final id in [
      'USA',
      'DEU',
      'FRA',
      'RUS',
      'BLR',
      'SAU',
      'ARE',
      'IDN',
      'MYS',
      'BRA',
      'ARG',
      'NGA',
      'ZAF',
    ]) {
      countries[id] = _country(id);
    }
    return seedInitialAlliances(base.copyWith(countries: countries));
  }

  test('стартовые союзы создаются из мировых блоков', () {
    final state = seededWorld();
    final nato = state.alliances.firstWhere((a) => a.name == 'НАТО');

    expect(nato.type, AllianceType.military);
    expect(nato.members, contains('USA'));
    expect(nato.members, contains('DEU'));
    expect(nato.members.length, greaterThanOrEqualTo(3));
    expect(
      state.alliances.where((a) => a.name == 'Европейский союз'),
      isNotEmpty,
    );
    expect(state.alliances.where((a) => a.name == 'ОДКБ'), isNotEmpty);
  });

  test('игрок создаёт военный союз с дружественной страной', () {
    var accepted = false;
    for (var seed = 0; seed < 30 && !accepted; seed += 1) {
      final state = _world(relations: {relationKey('AAA', 'BBB'): 95})
          .copyWith(seed: seed);
      final result = createAlliance(
        state,
        'AAA',
        'BBB',
        AllianceType.military,
        'Северный союз',
      );
      if (result.ok && result.accepted) {
        accepted = true;
        final alliance = result.state.alliances.first;
        expect(alliance.name, 'Северный союз');
        expect(alliance.members, containsAll(['AAA', 'BBB']));
        expect(alliance.type, AllianceType.military);
        expect(result.decision, isNotNull);
        expect(result.decision!.accepted, isTrue);
      }
    }
    expect(accepted, isTrue);
  });

  test('нельзя создать второй военный союз', () {
    final state = _world(
      relations: {relationKey('AAA', 'BBB'): 95, relationKey('AAA', 'CCC'): 95},
      alliances: [
        _military(['AAA', 'BBB']),
      ],
    );

    final result = createAlliance(
      state,
      'AAA',
      'CCC',
      AllianceType.military,
      'Второй союз',
    );

    expect(result.ok, isFalse);
    expect(result.message, contains('военный союз'));
  });

  test('приглашение добавляет страну в союз', () {
    var joined = false;
    for (var seed = 0; seed < 30 && !joined; seed += 1) {
      final state = _world(
        relations: {
          relationKey('AAA', 'BBB'): 95,
          relationKey('BBB', 'CCC'): 95,
          relationKey('AAA', 'CCC'): 95,
        },
        alliances: [
          _military(['AAA', 'BBB']),
        ],
      ).copyWith(seed: seed);
      final result = inviteToAlliance(state, 'AL-1', 'AAA', 'CCC');
      if (result.ok && result.accepted) {
        joined = true;
        expect(result.state.alliances.first.members, contains('CCC'));
      }
    }

    expect(joined, isTrue);
  });

  test('игрок принимает приглашение в союз', () {
    final state = _world(
      relations: {
        relationKey('AAA', 'BBB'): 95,
        relationKey('AAA', 'CCC'): 95,
        relationKey('BBB', 'CCC'): 95,
      },
      alliances: [
        _military(['BBB', 'CCC']),
      ],
    );

    final invited = inviteToAlliance(state, 'AL-1', 'BBB', 'AAA');
    expect(invited.ok, isTrue);
    final request = invited.state.alliances.first.requests.first;

    final accepted = acceptAllianceInvite(invited.state, 'AL-1', request.id);

    expect(accepted.ok, isTrue);
    expect(accepted.state.alliances.first.members, contains('AAA'));
  });

  test('заявка требует голоса игрока-участника', () {
    final state = _world(
      relations: {
        relationKey('AAA', 'BBB'): 95,
        relationKey('BBB', 'CCC'): 95,
        relationKey('AAA', 'CCC'): 95,
        relationKey('BBB', 'DDD'): 95,
        relationKey('AAA', 'DDD'): 95,
      },
      alliances: [
        _military(['AAA', 'BBB']),
      ],
    );

    final applied = applyToAlliance(state, 'AL-1', 'DDD');
    final alliance = applied.state.alliances.first;
    final request = alliance.requests.first;

    expect(request.votes['BBB'], isTrue);
    expect(request.votes.containsKey('AAA'), isFalse);

    final voted = voteAllianceRequest(
      applied.state,
      'AL-1',
      request.id,
      'AAA',
      true,
    );

    expect(voted.ok, isTrue);
    expect(voted.state.alliances.first.members, contains('DDD'));
  });

  test('выход из союза из двух стран распускает его', () {
    final state = _world(
      relations: {relationKey('AAA', 'BBB'): 95},
      alliances: [
        _military(['AAA', 'BBB']),
      ],
    );

    final result = leaveAlliance(state, 'AL-1', 'AAA');

    expect(result.ok, isTrue);
    expect(result.state.alliances, isEmpty);
  });

  test('старый военный договор мигрирует в союз', () {
    final state = _world(relations: {relationKey('AAA', 'BBB'): 80}).copyWith(
      treaties: [
        Treaty.between(TreatyType.militaryAlliance, 'AAA', 'BBB', startDay: 0),
      ],
    );
    final json = SaveCodec.encode(state);
    json['schemaVersion'] = 11;
    json.remove('alliances');
    json.remove('newspaperReadDay');

    final decoded = SaveCodec.decode(json);

    expect(decoded.schemaVersion, currentSaveSchemaVersion);
    expect(decoded.alliances, hasLength(1));
    expect(decoded.alliances.first.type, AllianceType.military);
    expect(decoded.alliances.first.members, containsAll(['AAA', 'BBB']));
    expect(decoded.treaties, isEmpty);
  });

  test('союзы сохраняются и читаются', () {
    final state = seededWorld();
    final decoded = SaveCodec.decode(SaveCodec.encode(state));

    expect(decoded.alliances, hasLength(state.alliances.length));
    expect(decoded.alliances.first.name, state.alliances.first.name);
    expect(decoded.newspaperReadDay, -1);
  });
}
