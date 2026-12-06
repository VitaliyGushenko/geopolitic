import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState _country(
  String id, {
  double gdp = 500,
  double army = 100,
  double treasury = 50,
  String capitalRegionId = '',
}) {
  return CountryState(
    id: id,
    name: id,
    population: 30,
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
    manpower: 1,
    army: army,
    capitalRegionId: capitalRegionId,
  );
}

RegionState _region(
  String id, {
  required String country,
  List<String> neighbors = const [],
  double troops = 10,
  double gdp = 100,
  bool capital = false,
  bool port = false,
  TerrainType terrain = TerrainType.plains,
  double unrest = 0,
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
    unrest: unrest,
    fortification: 0,
    isCapital: capital,
    isPort: port,
    terrain: terrain,
  );
}

WorldState _world({
  required Map<String, CountryState> countries,
  required Map<String, RegionState> regions,
  String player = 'AAA',
  int day = 0,
  List<War> wars = const [],
  List<NewsItem> news = const [],
}) {
  return WorldState(
    seed: 42,
    day: day,
    playerCountryId: player,
    countries: countries,
    regions: regions,
    news: news,
    config: EconomyConfig.defaults,
    wars: wars,
  );
}

void main() {
  test('столица и порт сохраняются в регионе', () {
    final region = _region(
      'AAA-1',
      country: 'AAA',
      capital: true,
      port: true,
      terrain: TerrainType.mountains,
    );
    final decoded = RegionState.fromJson(region.toJson());
    expect(decoded.isCapital, isTrue);
    expect(decoded.isPort, isTrue);
    expect(decoded.terrain, TerrainType.mountains);
    expect(decoded.terrain.defenseBonus, greaterThan(0));
  });

  test('институт союза сохраняется в сейве', () {
    final state = _world(
      countries: {'AAA': _country('AAA')},
      regions: {'AAA-1': _region('AAA-1', country: 'AAA')},
    ).copyWith(
      alliances: const [
        Alliance(
          id: 'AL-1',
          name: 'НАТО',
          type: AllianceType.military,
          members: ['AAA'],
          founderId: 'AAA',
          createdDay: 0,
          institution: 'nato',
        ),
      ],
    );
    final decoded = SaveCodec.decode(SaveCodec.encode(state));
    expect(decoded.alliances.single.institution, 'nato');
    expect(institutionLabel('nato'), 'НАТО');
  });

  test('оккупация столицы даёт военный бонус', () {
    final state = _world(
      countries: {
        'AAA': _country('AAA', army: 200, capitalRegionId: 'AAA-1'),
        'BBB': _country('BBB', army: 100, capitalRegionId: 'BBB-1'),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', capital: true),
        'BBB-1': _region(
          'BBB-1',
          country: 'BBB',
          capital: true,
          neighbors: ['AAA-1'],
        ),
        'BBB-2': _region('BBB-2', country: 'BBB', gdp: 200),
      },
      wars: [War.start(attackerId: 'AAA', defenderId: 'BBB', startDay: 0)],
    );
    final before = warScoreFor(state, state.wars.first, 'AAA');
    final occupied = state.copyWith(
      regions: {
        ...state.regions,
        'BBB-1': state.regions['BBB-1']!.copyWith(occupierId: 'AAA'),
      },
    );
    final after = warScoreFor(occupied, occupied.wars.first, 'AAA');
    expect(after, greaterThan(before));
  });

  test('сепаратизм становится причиной кризиса при высоком недовольстве', () {
    final state = _world(
      countries: {'AAA': _country('AAA')},
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA', unrest: 85),
      },
    );
    expect(
      politicalCrisisCauseFor(state, state.countries['AAA']!),
      PoliticalCrisisCause.separatism,
    );
  });

  test('важное событие попадает в долгую хронику', () {
    final state = _world(
      day: 0,
      countries: {'AAA': _country('AAA')},
      regions: {'AAA-1': _region('AAA-1', country: 'AAA')},
      news: const [
        NewsItem(
          day: 1,
          title: 'Крупное событие',
          body: 'Тест',
          type: 'world',
          importance: NewsImportance.major,
        ),
      ],
    );
    final next = advanceDay(state).state;
    expect(
      next.chronicle.any((item) => item.title == 'Крупное событие'),
      isTrue,
    );
  });

  test('пакетное предложение отправляет помощь и предлагает договор', () {
    var state = _world(
      countries: {
        'AAA': _country('AAA', treasury: 100),
        'BBB': _country('BBB', treasury: 10),
      },
      regions: {
        'AAA-1': _region('AAA-1', country: 'AAA'),
        'BBB-1': _region('BBB-1', country: 'BBB'),
      },
    ).copyWith(
      relations: {relationKey('AAA', 'BBB'): 50},
      influence: 10,
    );
    final result = proposeTreatyPackage(
      state,
      'BBB',
      TreatyType.tradeAgreement,
    );
    expect(result.ok, isTrue);
    expect(result.state.countries['BBB']!.treasury, greaterThan(10));
    expect(
      result.state.countries['AAA']!.treasury,
      lessThan(state.countries['AAA']!.treasury),
    );
  });
}
