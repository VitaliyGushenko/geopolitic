import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart';
import 'package:test/test.dart';

CountryState difficultyCountry({String id = 'AAA', double gdp = 1000}) {
  return CountryState(
    id: id,
    name: id,
    population: 50,
    gdp: gdp,
    taxRate: 0.28,
    militaryShare: 0.02,
    socialShare: 0.12,
    intelShare: 0.005,
    infraShare: 0.03,
    debt: gdp * 0.5,
    treasury: gdp * 0.1,
    stability: 60,
    infrastructure: 50,
    tech: 5,
    manpower: 0.5,
    army: 100,
    corruption: 20,
    aiProfile: AiProfile.aggressor,
  );
}

RegionState difficultyRegion(String id, {String country = 'AAA'}) {
  return RegionState(
    id: id,
    name: id,
    countryId: country,
    ownerId: country,
    neighbors: const [],
    troops: 50,
    population: 50,
    gdp: 1000,
    unrest: 0,
    fortification: 0,
  );
}

WorldState difficultyWorld(AiDifficulty difficulty, {int day = 0}) {
  return WorldState(
    seed: 4242,
    day: day,
    playerCountryId: 'AAA',
    countries: {
      'AAA': difficultyCountry(),
      'BBB': difficultyCountry(id: 'BBB', gdp: 700),
    },
    regions: {
      'AAA-1': difficultyRegion('AAA-1'),
      'BBB-1': difficultyRegion('BBB-1', country: 'BBB'),
    },
    news: const [],
    config: EconomyConfig.defaults,
    aiDifficulty: difficulty,
    influence: 5,
  );
}

void main() {
  test('правила сложности заданы монотонно', () {
    final easy = difficultyRulesFor(AiDifficulty.easy);
    final normal = difficultyRulesFor(AiDifficulty.normal);
    final hard = difficultyRulesFor(AiDifficulty.hard);

    expect(easy.taxMultiplier, greaterThan(normal.taxMultiplier));
    expect(normal.taxMultiplier, greaterThan(hard.taxMultiplier));
    expect(easy.spendingMultiplier, lessThan(normal.spendingMultiplier));
    expect(normal.spendingMultiplier, lessThan(hard.spendingMultiplier));
    expect(easy.interestRateDelta, lessThan(normal.interestRateDelta));
    expect(normal.interestRateDelta, lessThan(hard.interestRateDelta));

    expect(easy.aiEstimateNoise, greaterThan(normal.aiEstimateNoise));
    expect(normal.aiEstimateNoise, greaterThan(hard.aiEstimateNoise));
    expect(easy.aiPlanReviewScale, greaterThan(normal.aiPlanReviewScale));
    expect(normal.aiPlanReviewScale, greaterThan(hard.aiPlanReviewScale));
    expect(easy.aiBudgetSkill, lessThan(normal.aiBudgetSkill));
    expect(normal.aiBudgetSkill, lessThan(hard.aiBudgetSkill));
    expect(easy.aiIntelActivity, lessThan(normal.aiIntelActivity));
    expect(normal.aiIntelActivity, lessThan(hard.aiIntelActivity));
  });

  test('экономика игрока зависит от сложности', () {
    final country = difficultyCountry();
    final easy = difficultyRulesFor(AiDifficulty.easy);
    final normal = difficultyRulesFor(AiDifficulty.normal);
    final hard = difficultyRulesFor(AiDifficulty.hard);

    CountryDayResult run(DifficultyRules rules) => applyCountryDay(
      country,
      EconomyConfig.defaults,
      day: 1,
      taxMultiplier: rules.taxMultiplier,
      spendingMultiplier: rules.spendingMultiplier,
      interestRateDelta: rules.interestRateDelta,
    );

    final easyResult = run(easy);
    final normalResult = run(normal);
    final hardResult = run(hard);

    expect(easyResult.summary.revenue, greaterThan(normalResult.summary.revenue));
    expect(normalResult.summary.revenue, greaterThan(hardResult.summary.revenue));
    expect(easyResult.summary.spending, lessThan(normalResult.summary.spending));
    expect(normalResult.summary.spending, lessThan(hardResult.summary.spending));
    expect(easyResult.summary.interest, lessThan(normalResult.summary.interest));
    expect(normalResult.summary.interest, lessThan(hardResult.summary.interest));

    final revenueSum = hardResult.summary.revenueLines.fold<double>(
      0,
      (sum, line) => sum + line.amount,
    );
    final spendingSum = hardResult.summary.spendingLines.fold<double>(
      0,
      (sum, line) => sum + line.amount,
    );
    expect(revenueSum, closeTo(hardResult.summary.revenue, 1e-6));
    expect(
      spendingSum,
      closeTo(
        hardResult.summary.spending + hardResult.summary.interest,
        1e-6,
      ),
    );
  });

  test('прогноз предпросмотра совпадает с расчётом дня на всех сложностях', () {
    final country = difficultyCountry();
    for (final difficulty in AiDifficulty.values) {
      final rules = difficultyRulesFor(difficulty);
      final day = applyCountryDay(
        country,
        EconomyConfig.defaults,
        day: 1,
        taxMultiplier: rules.taxMultiplier,
        spendingMultiplier: rules.spendingMultiplier,
        interestRateDelta: rules.interestRateDelta,
      );
      final preview = previewCountryDay(
        country,
        EconomyConfig.defaults,
        day: 1,
        taxMultiplier: rules.taxMultiplier,
        spendingMultiplier: rules.spendingMultiplier,
        interestRateDelta: rules.interestRateDelta,
      );
      expect(preview.balance, closeTo(day.summary.balance, 1e-9));
      expect(preview.revenue, closeTo(day.summary.revenue, 1e-9));
      expect(preview.spending, closeTo(day.summary.spending, 1e-9));
      expect(preview.interest, closeTo(day.summary.interest, 1e-9));
    }
  });

  test('advanceDay применяет экономику сложности к налогам игрока', () {
    double taxLine(AiDifficulty difficulty) {
      final result = advanceDay(difficultyWorld(difficulty));
      final summary = result.summary;
      expect(summary, isNotNull);
      return summary!.revenueLines
          .firstWhere((line) => line.code == 'taxes')
          .amount;
    }

    final easyTax = taxLine(AiDifficulty.easy);
    final normalTax = taxLine(AiDifficulty.normal);
    final hardTax = taxLine(AiDifficulty.hard);
    expect(easyTax, greaterThan(normalTax));
    expect(normalTax, greaterThan(hardTax));
  });

  test('сложность меняет период пересмотра национального плана ИИ', () {
    int reviewDelay(AiDifficulty difficulty) {
      final state = difficultyWorld(difficulty);
      final next = refreshAiPlan(state, 'BBB', picture: borderPicture(state));
      final plan = next.countries['BBB']!.aiPlan;
      expect(plan, isNotNull);
      return plan!.reviewDay - plan.createdDay;
    }

    final easy = reviewDelay(AiDifficulty.easy);
    final normal = reviewDelay(AiDifficulty.normal);
    final hard = reviewDelay(AiDifficulty.hard);
    expect(easy, greaterThan(normal));
    expect(normal, greaterThan(hard));
  });

  test('сложность меняет шум оценок чужих армий у ИИ', () {
    double meanError(AiDifficulty difficulty) {
      var sum = 0.0;
      for (var day = 0; day < 120; day += 1) {
        final estimate = aiArmyEstimate(
          difficultyWorld(difficulty, day: day),
          'BBB',
          'AAA',
          100,
        );
        sum += (estimate - 100).abs();
      }
      return sum / 120;
    }

    final easy = meanError(AiDifficulty.easy);
    final hard = meanError(AiDifficulty.hard);
    expect(easy, greaterThan(hard));
    expect(easy, lessThan(50));
    expect(math.max(easy, hard).isFinite, isTrue);
  });
}
