import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 1000,
  double army = 100,
  AiProfile profile = AiProfile.defender,
}) {
  return CountryState(
    id: id,
    name: id,
    continent: 'Europe',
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

WorldState _world({
  Map<String, int> relations = const {},
  List<Alliance> alliances = const [],
}) {
  final war = War.start(attackerId: 'BBB', defenderId: 'CCC', startDay: 0);
  return WorldState(
    seed: 42,
    day: 10,
    playerCountryId: 'AAA',
    countries: {
      'AAA': _country('AAA'),
      'BBB': _country('BBB'),
      'CCC': _country('CCC'),
      'DDD': _country('DDD'),
    },
    regions: const {},
    news: const [],
    config: EconomyConfig.defaults,
    influence: 10,
    wars: [war],
    relations: relations,
    alliances: alliances,
  );
}

void main() {
  test('игрок вступает в идущую войну лично', () {
    final state = _world();
    final war = state.wars.first;

    final result = joinWar(
      state,
      war.id,
      WarSide.defender,
      playerInitiated: true,
    );

    expect(result.ok, isTrue);
    expect(result.accepted, isTrue);
    expect(result.state.wars.first.defenderAllies, contains('AAA'));
    expect(result.state.influence, 9);
    expect(result.state.news.first.importance, NewsImportance.breaking);
  });

  test('нельзя вступить дважды или против своего союзника', () {
    final state = _world(
      alliances: [
        const Alliance(
          id: 'AL-1',
          name: 'Тестовый союз',
          type: AllianceType.military,
          members: ['AAA', 'BBB'],
          founderId: 'AAA',
          createdDay: 0,
        ),
      ],
    );
    final war = state.wars.first;

    final againstAlly = joinWar(
      state,
      war.id,
      WarSide.defender,
      playerInitiated: true,
    );
    expect(againstAlly.ok, isFalse);
    expect(againstAlly.message, contains('союзник'));
  });

  test('военный союз вступает в войну после голосования', () {
    final state = _world(
      relations: {
        relationKey('AAA', 'DDD'): 90,
        relationKey('CCC', 'DDD'): 90,
        relationKey('BBB', 'DDD'): -60,
      },
      alliances: [
        const Alliance(
          id: 'AL-1',
          name: 'Тестовый союз',
          type: AllianceType.military,
          members: ['AAA', 'DDD'],
          founderId: 'AAA',
          createdDay: 0,
        ),
      ],
    );
    final war = state.wars.first;

    final request = requestAllianceWarJoin(state, war.id, WarSide.defender);
    expect(request.ok, isTrue);
    expect(request.state.influence, 9);
    final pending = request.state.alliances.first.requests.first;
    expect(pending.kind, AllianceRequestKind.warJoin);
    expect(pending.votes['AAA'], isTrue);

    final afterVote = advanceAllianceWarJoins(request.state);
    final updatedWar = afterVote.wars.first;

    expect(updatedWar.defenderAllies, containsAll(['AAA', 'DDD']));
    expect(afterVote.alliances.first.requests, isEmpty);
  });

  test('голосование можно отклонить', () {
    final state = _world(
      relations: {relationKey('AAA', 'DDD'): 90, relationKey('CCC', 'DDD'): 90},
      alliances: [
        const Alliance(
          id: 'AL-1',
          name: 'Тестовый союз',
          type: AllianceType.military,
          members: ['AAA', 'DDD'],
          founderId: 'AAA',
          createdDay: 0,
        ),
      ],
    );
    final request = requestAllianceWarJoin(
      state,
      state.wars.first.id,
      WarSide.defender,
    );
    final pending = request.state.alliances.first.requests.first;

    final rejected = voteAllianceWarJoin(
      request.state,
      'AL-1',
      pending.id,
      'DDD',
      false,
    );

    expect(rejected.state.wars.first.defenderAllies, isEmpty);
    expect(rejected.state.alliances.first.requests, isEmpty);
  });
}
