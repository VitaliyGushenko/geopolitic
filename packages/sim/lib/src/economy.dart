import 'dart:math' as math;

import 'models.dart';

class DaySummary {
  const DaySummary({
    required this.day,
    required this.countryId,
    required this.revenue,
    required this.spending,
    required this.interest,
    required this.balance,
    required this.gdp,
    required this.growthAnnual,
    required this.stability,
    required this.debt,
    required this.treasury,
    required this.debtRatio,
    required this.gdpPerCapita,
  });

  final int day;
  final String countryId;
  final double revenue;
  final double spending;
  final double interest;
  final double balance;
  final double gdp;
  final double growthAnnual;
  final double stability;
  final double debt;
  final double treasury;
  final double debtRatio;
  final double gdpPerCapita;
}

class CountryDayResult {
  const CountryDayResult({required this.country, required this.summary});

  final CountryState country;
  final DaySummary summary;
}

CountryDayResult applyCountryDay(
  CountryState country,
  EconomyConfig config, {
  required int day,
  double growthBonus = 0,
  double techBonus = 0,
  double stabilityBonus = 0,
  double extraRevenue = 0,
  double extraSpending = 0,
}) {
  final stabilityFactor = 0.7 + 0.3 * (country.stability / 100);
  final revenue =
      country.gdp * country.taxRate / 365 * stabilityFactor + extraRevenue;
  final spending =
      country.gdp * country.totalSpendingShare / 365 + extraSpending;
  final interest = country.debt * config.interestRate / 365;
  final rawBalance = revenue - spending - interest;

  var debt = country.debt;
  var treasury = country.treasury;

  if (rawBalance >= 0) {
    // Половина профицита идёт на долг, половина остаётся в казне.
    // Иначе любое случайное событие снова обнуляет резерв.
    final repay = math.min(rawBalance * 0.5, debt);
    debt -= repay;
    treasury += rawBalance - repay;
  } else {
    final deficit = -rawBalance;
    final fromTreasury = math.min(deficit, treasury);
    treasury -= fromTreasury;
    debt += deficit - fromTreasury;
  }

  final debtRatio = country.gdp > 0 ? debt / country.gdp : 0.0;

  final rawGrowth =
      config.baseGrowth +
      config.infraGrowthFactor * (country.infraShare - 0.02) +
      0.2 * ((country.stability - 50) / 100) -
      (debtRatio > config.maxDebtRatioForPenalty ? 0.01 : 0.0) +
      growthBonus;
  final growthAnnual = rawGrowth.clamp(config.minGrowth, config.maxGrowth);
  final gdp = math.max(0.1, country.gdp * (1 + growthAnnual / 365));

  var stability = country.stability;
  if (country.socialShare < 0.08) stability -= 0.05;
  if (country.taxRate > 0.35) stability -= 0.02;
  if (debtRatio > config.maxDebtRatioForPenalty) stability -= 0.03;
  if (rawBalance < 0 && treasury <= 0) stability -= 0.02;
  if (growthAnnual > 0.02) stability += 0.01;
  if (stability > 80) stability -= 0.01;
  stability += stabilityBonus;
  stability = stability.clamp(0.0, 100.0);

  final infrastructure =
      (country.infrastructure + (country.infraShare - 0.02) * 0.5).clamp(
        0.0,
        100.0,
      );

  final manpower = (country.manpower + country.population * 0.000002).clamp(
    0.0,
    country.population * 0.02,
  );

  final tech = (country.tech + techBonus).clamp(1.0, 10.0);

  final updated = country.copyWith(
    gdp: gdp,
    debt: debt,
    treasury: treasury,
    stability: stability,
    infrastructure: infrastructure,
    tech: tech,
    manpower: manpower,
    armyMovementUsed: 0,
  );

  final summary = DaySummary(
    day: day,
    countryId: country.id,
    revenue: revenue,
    spending: spending,
    interest: interest,
    balance: rawBalance,
    gdp: gdp,
    growthAnnual: growthAnnual,
    stability: stability,
    debt: debt,
    treasury: treasury,
    debtRatio: updated.debtRatio,
    gdpPerCapita: updated.gdpPerCapita,
  );

  return CountryDayResult(country: updated, summary: summary);
}

DaySummary previewCountryDay(
  CountryState country,
  EconomyConfig config, {
  int day = 0,
  double growthBonus = 0,
  double techBonus = 0,
  double stabilityBonus = 0,
  double extraRevenue = 0,
  double extraSpending = 0,
}) {
  return applyCountryDay(
    country,
    config,
    day: day,
    growthBonus: growthBonus,
    techBonus: techBonus,
    stabilityBonus: stabilityBonus,
    extraRevenue: extraRevenue,
    extraSpending: extraSpending,
  ).summary;
}
