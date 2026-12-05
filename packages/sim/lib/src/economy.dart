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
    this.armyRecruited = 0,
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
  final double armyRecruited;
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
  final mobilizationSpending =
      country.gdp * country.mobilization.spendingShare / 365;
  final revenue =
      country.gdp * country.taxRate / 365 * stabilityFactor + extraRevenue;
  final spending =
      country.gdp * country.totalSpendingShare / 365 +
      mobilizationSpending +
      extraSpending;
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
      growthBonus -
      country.mobilization.growthPenalty;
  final growthAnnual = rawGrowth.clamp(config.minGrowth, config.maxGrowth);
  final gdp = math.max(0.1, country.gdp * (1 + growthAnnual / 365));

  var stability = country.stability;
  if (country.socialShare < 0.08) stability -= 0.05;
  if (country.taxRate > 0.35) stability -= 0.02;
  if (debtRatio > config.maxDebtRatioForPenalty) stability -= 0.03;
  if (rawBalance < 0 && treasury <= 0) stability -= 0.02;
  if (country.mobilization == MobilizationLevel.partial) stability -= 0.005;
  if (country.mobilization == MobilizationLevel.full) stability -= 0.01;
  if (growthAnnual > 0.02) stability += 0.01;
  if (stability > 80) stability -= 0.01;
  stability += stabilityBonus;
  stability = stability.clamp(0.0, 100.0);

  final infrastructure =
      (country.infrastructure + (country.infraShare - 0.02) * 0.5).clamp(
        0.0,
        100.0,
      );

  var manpower = (country.manpower + country.population * 0.000002).clamp(
    0.0,
    country.population * 0.02,
  );

  // Часть военного бюджета идёт на восстановление потерь и набор армии.
  final militaryDaily = country.gdp * country.militaryShare / 365;
  final recruitBudget = militaryDaily * 0.20;
  final costPerThousand = math.max(0.0005, country.gdp * 0.00002);
  final maxByManpower = manpower * 1000;
  final maxByArmy = math.max(0.0, country.population * 20 - country.army);
  final armyRecruited = math.max(
    0.0,
    math.min(
      math.min(recruitBudget / costPerThousand, maxByManpower),
      maxByArmy,
    ),
  );
  manpower = math.max(0.0, manpower - armyRecruited / 1000);

  final tech = (country.tech + techBonus).clamp(1.0, 10.0);

  final updated = country.copyWith(
    gdp: gdp,
    debt: debt,
    treasury: treasury,
    stability: stability,
    infrastructure: infrastructure,
    tech: tech,
    manpower: manpower,
    army: country.army + armyRecruited,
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
    armyRecruited: armyRecruited,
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

class ArmyRecruitPlan {
  const ArmyRecruitPlan({
    required this.maxThousands,
    required this.costPerThousand,
    required this.manpowerThousands,
    required this.treasuryLimit,
  });

  final double maxThousands;
  final double costPerThousand;
  final double manpowerThousands;
  final double treasuryLimit;

  double get totalCost => maxThousands * costPerThousand;
}

ArmyRecruitPlan armyRecruitPlan(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) {
    return const ArmyRecruitPlan(
      maxThousands: 0,
      costPerThousand: 0,
      manpowerThousands: 0,
      treasuryLimit: 0,
    );
  }
  final costPerThousand = math.max(0.0005, country.gdp * 0.00002);
  final manpowerThousands = country.manpower * 1000;
  final armyLimit = math.max(0.0, country.population * 20 - country.army);
  final treasuryLimit = country.treasury / costPerThousand;
  final maxThousands = math.max(
    0.0,
    math.min(math.min(manpowerThousands, armyLimit), treasuryLimit),
  );
  return ArmyRecruitPlan(
    maxThousands: maxThousands,
    costPerThousand: costPerThousand,
    manpowerThousands: manpowerThousands,
    treasuryLimit: treasuryLimit,
  );
}

class ArmyRecruitOutcome {
  const ArmyRecruitOutcome({
    required this.state,
    required this.recruited,
    required this.cost,
    required this.message,
  });

  final WorldState state;
  final double recruited;
  final double cost;
  final String message;
}

WorldState recruitArmy(WorldState state, String countryId, double thousands) {
  final country = state.countries[countryId];
  if (country == null) return state;
  final plan = armyRecruitPlan(state, countryId);
  final actual = thousands.clamp(0.0, plan.maxThousands);
  if (actual <= 0) return state;
  final cost = actual * plan.costPerThousand;
  final updated = country.copyWith(
    army: country.army + actual,
    manpower: math.max(0.0, country.manpower - actual / 1000),
    treasury: math.max(0.0, country.treasury - cost),
  );
  return state.copyWith(countries: {...state.countries, countryId: updated});
}

WorldState recruitArmyWithNews(
  WorldState state,
  String countryId,
  double thousands,
) {
  final before = state.countries[countryId]?.army ?? 0;
  final next = recruitArmy(state, countryId, thousands);
  final after = next.countries[countryId]?.army ?? 0;
  if (after <= before) return next;
  final recruited = after - before;
  return next.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Пополнение армии',
        body: 'В армию призвано ${recruited.toStringAsFixed(1)} тыс. солдат.',
        type: 'military',
        importance: NewsImportance.normal,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
}
