import 'models.dart';

/// Числовые правила сложности.
///
/// Сложность не выдаёт ИИ бесплатные деньги, ресурсы или технологии:
/// экономические множители применяются к стране игрока, а параметры ИИ
/// меняют качество его решений (точность оценок, частоту пересмотра плана,
/// активность дипломатии и разведки, шум оценки войны).
class DifficultyRules {
  const DifficultyRules._(
    this.difficulty, {
    required this.taxMultiplier,
    required this.spendingMultiplier,
    required this.interestRateDelta,
    required this.aiEstimateNoise,
    required this.aiPlanReviewScale,
    required this.aiBudgetSkill,
    required this.aiDiplomacyReach,
    required this.aiIntelActivity,
    required this.aiWarNoise,
    required this.aiWarSkipChance,
  });

  final AiDifficulty difficulty;

  /// Множитель собранных налогов игрока.
  final double taxMultiplier;

  /// Множитель основных расходов бюджета игрока (армия, социалка, разведка,
  /// инфраструктура, наука, содержание армии).
  final double spendingMultiplier;

  /// Надбавка к базовой ставке по долгу (в долях, например 0.01 = 1 п.п.).
  final double interestRateDelta;

  /// Множитель неопределённости оценок ИИ чужих армий, ВВП, технологий
  /// и стабильности. Больше — хуже оценки, меньше — точнее.
  final double aiEstimateNoise;

  /// Множитель периода пересмотра национального плана ИИ.
  final double aiPlanReviewScale;

  /// Качество работы «кабинета» ИИ: ниже 1 — часть обновлений бюджета
  /// пропускается, выше 1 — ИИ точнее подстраивает приоритеты.
  final double aiBudgetSkill;

  /// Активность дипломатии ИИ: ниже 1 — реже действует и рассматривает
  /// меньше партнёров, выше 1 — работает без пропусков.
  final double aiDiplomacyReach;

  /// Активность разведки и контрразведки ИИ.
  final double aiIntelActivity;

  /// Шум в оценке полезности войны ИИ.
  final double aiWarNoise;

  /// Вероятность, что ИИ пропустит удобный момент для объявления войны.
  final double aiWarSkipChance;

  /// Существующие параметры сложности из [AiDifficulty].
  double get aggression => difficulty.aggression;
  double get preparationScale => difficulty.preparationScale;
  double get peaceFlexibility => difficulty.peaceFlexibility;

  /// Человекочитаемые эффекты для карточки сложности в интерфейсе.
  /// Текст собирается UI из этих чисел, чтобы не расходиться с кодом.
  Map<String, double> get economyNumbers => {
    'taxMultiplier': taxMultiplier,
    'spendingMultiplier': spendingMultiplier,
    'interestRateDelta': interestRateDelta,
  };

  Map<String, double> get aiNumbers => {
    'aiEstimateNoise': aiEstimateNoise,
    'aiPlanReviewScale': aiPlanReviewScale,
    'aiBudgetSkill': aiBudgetSkill,
    'aiDiplomacyReach': aiDiplomacyReach,
    'aiIntelActivity': aiIntelActivity,
    'aiWarNoise': aiWarNoise,
    'aiWarSkipChance': aiWarSkipChance,
    'aggression': aggression,
    'preparationScale': preparationScale,
    'peaceFlexibility': peaceFlexibility,
  };
}

/// Функциональная форма правил сложности — удобна при импорте пакета
/// с префиксом (`sim.difficultyRulesFor(...)`).
DifficultyRules difficultyRulesFor(AiDifficulty difficulty) => difficulty.rules;

extension AiDifficultyRules on AiDifficulty {
  DifficultyRules get rules => switch (this) {
    AiDifficulty.easy => const DifficultyRules._(
      AiDifficulty.easy,
      taxMultiplier: 1.05,
      spendingMultiplier: 0.95,
      interestRateDelta: -0.01,
      aiEstimateNoise: 1.25,
      aiPlanReviewScale: 1.5,
      aiBudgetSkill: 0.75,
      aiDiplomacyReach: 0.75,
      aiIntelActivity: 0.75,
      aiWarNoise: 1.3,
      aiWarSkipChance: 0.2,
    ),
    AiDifficulty.normal => const DifficultyRules._(
      AiDifficulty.normal,
      taxMultiplier: 1.0,
      spendingMultiplier: 1.0,
      interestRateDelta: 0.0,
      aiEstimateNoise: 1.0,
      aiPlanReviewScale: 1.0,
      aiBudgetSkill: 1.0,
      aiDiplomacyReach: 1.0,
      aiIntelActivity: 1.0,
      aiWarNoise: 1.0,
      aiWarSkipChance: 0.0,
    ),
    AiDifficulty.hard => const DifficultyRules._(
      AiDifficulty.hard,
      taxMultiplier: 0.95,
      spendingMultiplier: 1.05,
      interestRateDelta: 0.01,
      aiEstimateNoise: 0.70,
      aiPlanReviewScale: 0.75,
      aiBudgetSkill: 1.15,
      aiDiplomacyReach: 1.2,
      aiIntelActivity: 1.25,
      aiWarNoise: 0.7,
      aiWarSkipChance: 0.0,
    ),
  };
}
