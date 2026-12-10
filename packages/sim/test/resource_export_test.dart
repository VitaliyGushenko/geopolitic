import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState resourceCountry(
  String id, {
  required double gdp,
  required String name,
  String continent = 'Test',
}) {
  return CountryState(
    id: id,
    name: name,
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
    manpower: 0.2,
  );
}

WorldState resourceWorld({
  List<Treaty> treaties = const [],
  List<Sanction> sanctions = const [],
}) {
  return WorldState(
    seed: 7,
    day: 10,
    playerCountryId: 'RUS',
    countries: {
      'RUS': resourceCountry('RUS', gdp: 1700, name: 'Россия'),
      'CHN': resourceCountry('CHN', gdp: 14000, name: 'Китай'),
      'XYZ': resourceCountry('XYZ', gdp: 100, name: 'Тестландия'),
    },
    regions: const {},
    news: const [],
    config: EconomyConfig.defaults,
    treaties: treaties,
    sanctions: sanctions,
  );
}

Treaty tradeWithChina() =>
    Treaty.between(TreatyType.tradeAgreement, 'RUS', 'CHN', startDay: 0);

void main() {
  test('экспортёр ресурсов получает базовый доход', () {
    final state = resourceWorld();
    final income = resourceExportIncome(state, 'RUS');
    final breakdown = resourceExportBreakdown(state, 'RUS');

    expect(income, greaterThan(0));
    expect(breakdown.total, closeTo(income, 1e-9));
    expect(
      breakdown.streams.map((stream) => stream.kind),
      containsAll([
        ResourceKind.energy,
        ResourceKind.food,
        ResourceKind.metals,
      ]),
    );
    expect(income, greaterThan(resourceExportIncome(state, 'XYZ')));
  });

  test('торговый партнёр повышает доход от экспорта', () {
    final base = resourceWorld();
    final withPartner = resourceWorld(treaties: [tradeWithChina()]);

    expect(
      resourceExportIncome(withPartner, 'RUS'),
      greaterThan(resourceExportIncome(base, 'RUS')),
    );
    expect(
      resourceExportBreakdown(
        withPartner,
        'RUS',
      ).streams.every((stream) => stream.partners > 0),
      isTrue,
    );
  });

  test('санкции обрывают экспорт партнёру', () {
    final withPartner = resourceWorld(treaties: [tradeWithChina()]);
    final sanctioned = resourceWorld(
      treaties: [tradeWithChina()],
      sanctions: const [
        Sanction(
          senderId: 'CHN',
          targetId: 'RUS',
          startDay: 0,
          expiresDay: 365,
          severity: 1,
        ),
      ],
    );

    expect(
      resourceExportIncome(sanctioned, 'RUS'),
      lessThan(resourceExportIncome(withPartner, 'RUS')),
    );
  });

  test('экспорт ресурсов попадает отдельной строкой бюджета', () {
    final country = resourceCountry('RUS', gdp: 1700, name: 'Россия');
    final income = 0.05;
    final result = applyCountryDay(
      country,
      EconomyConfig.defaults,
      day: 1,
      extraRevenue: income,
      resourceRevenue: income,
    );

    final line = result.summary.revenueLines.firstWhere(
      (line) => line.code == 'resources',
    );
    expect(line.amount, closeTo(income, 1e-9));
    expect(result.summary.revenue, greaterThan(income));
    expect(
      result.summary.revenueLines.fold<double>(
        0,
        (sum, line) => sum + line.amount,
      ),
      closeTo(result.summary.revenue, 1e-9),
    );
  });
}
