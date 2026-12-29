import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import '../../services/localization/app_strings.dart';

String difficultyLabel(sim.AiDifficulty difficulty) => switch (difficulty) {
  sim.AiDifficulty.easy => AppStrings.text('Лёгкая', 'Easy'),
  sim.AiDifficulty.normal => AppStrings.text('Обычная', 'Normal'),
  sim.AiDifficulty.hard => AppStrings.text('Сложная', 'Hard'),
};

String difficultyDescription(sim.AiDifficulty difficulty) =>
    switch (difficulty) {
      sim.AiDifficulty.easy => AppStrings.text(
        'Экономика мягче, ИИ осторожнее и чаще ошибается. Хороший старт для знакомства с игрой.',
        'Softer economy, the AI is cautious and makes more mistakes. A good start for learning the game.',
      ),
      sim.AiDifficulty.normal => AppStrings.text(
        'Честный баланс: базовая экономика и ИИ, который действует по общему плану.',
        'Fair balance: base economy and an AI that follows a consistent plan.',
      ),
      sim.AiDifficulty.hard => AppStrings.text(
        'Экономика жёстче, ИИ точнее оценивает, планирует и координируется. Для опытных игроков.',
        'Tougher economy; the AI estimates, plans and coordinates better. For experienced players.',
      ),
    };

String difficultyTag(sim.AiDifficulty difficulty) => switch (difficulty) {
  sim.AiDifficulty.easy => AppStrings.text('для новичков', 'for beginners'),
  sim.AiDifficulty.normal => AppStrings.text(
    'рекомендуется',
    'recommended',
  ),
  sim.AiDifficulty.hard => AppStrings.text('для опытных', 'for veterans'),
};

String _signedPercent(double multiplier) {
  final value = ((multiplier - 1) * 100).round();
  if (value > 0) return '+$value%';
  return '$value%';
}

String _signedPp(double delta) {
  final value = (delta * 100).round();
  if (value > 0) return '+$value п.п.';
  if (value < 0) return '$value п.п.';
  return AppStrings.text('базовая', 'base');
}

String _multiplier(double value) {
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// Экономические эффекты сложности для карточки выбора и расшифровки экономики.
List<String> difficultyEconomyLines(sim.AiDifficulty difficulty) {
  final rules = sim.difficultyRulesFor(difficulty);
  return [
    AppStrings.text(
      'Сбор налогов: ${_signedPercent(rules.taxMultiplier)}',
      'Tax collection: ${_signedPercent(rules.taxMultiplier)}',
    ),
    AppStrings.text(
      'Расходы бюджета: ${_signedPercent(rules.spendingMultiplier)}',
      'Budget spending: ${_signedPercent(rules.spendingMultiplier)}',
    ),
    AppStrings.text(
      'Ставка по долгу: ${_signedPp(rules.interestRateDelta)}',
      'Debt rate: ${_signedPp(rules.interestRateDelta)}',
    ),
  ];
}

/// Эффекты сложности для «ума» ИИ. ИИ не получает бесплатных ресурсов.
List<String> difficultyAiLines(sim.AiDifficulty difficulty) {
  final rules = sim.difficultyRulesFor(difficulty);
  return [
    AppStrings.text(
      'Оценки и разведка ИИ: ×${_multiplier(rules.aiEstimateNoise)} / '
          '×${_multiplier(rules.aiIntelActivity)}',
      'AI estimates & intel: ×${_multiplier(rules.aiEstimateNoise)} / '
          '×${_multiplier(rules.aiIntelActivity)}',
    ),
    AppStrings.text(
      'План и бюджет ИИ: ×${_multiplier(rules.aiPlanReviewScale)} / '
          '×${_multiplier(rules.aiBudgetSkill)}',
      'AI plan & budget: ×${_multiplier(rules.aiPlanReviewScale)} / '
          '×${_multiplier(rules.aiBudgetSkill)}',
    ),
    AppStrings.text(
      'Агрессия и подготовка: ×${_multiplier(rules.aggression)} / '
          '×${_multiplier(rules.preparationScale)}',
      'Aggression & preparation: ×${_multiplier(rules.aggression)} / '
          '×${_multiplier(rules.preparationScale)}',
    ),
    AppStrings.text(
      'Гибкость мира: ×${_multiplier(rules.peaceFlexibility)}',
      'Peace flexibility: ×${_multiplier(rules.peaceFlexibility)}',
    ),
  ];
}
