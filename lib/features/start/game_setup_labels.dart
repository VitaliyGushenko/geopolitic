import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import '../../services/game/world_factory.dart';
import '../../services/localization/app_strings.dart';
import 'difficulty_ui.dart';

String scenarioLabel(WorldScenario scenario) => switch (scenario) {
  WorldScenario.standard => AppStrings.text('Стандарт', 'Standard'),
  WorldScenario.regionalCrisis => AppStrings.text(
    'Региональный кризис',
    'Regional crisis',
  ),
  WorldScenario.blocConfrontation => AppStrings.text(
    'Противостояние блоков',
    'Bloc confrontation',
  ),
  WorldScenario.peaceful => AppStrings.text(
    'Мирное развитие',
    'Peaceful development',
  ),
};

String scenarioDescription(WorldScenario scenario) => switch (scenario) {
  WorldScenario.standard => AppStrings.text(
    'Обычный мир без модификаторов.',
    'A normal world with no modifiers.',
  ),
  WorldScenario.regionalCrisis => AppStrings.text(
    'Мир нестабильнее: больше недовольства, армий и напряжённости.',
    'A less stable world: more unrest, larger armies and higher tension.',
  ),
  WorldScenario.blocConfrontation => AppStrings.text(
    'Блоки враждебнее, военные расходы выше, разведка активнее.',
    'Blocs are more hostile, military spending is higher, intel is more active.',
  ),
  WorldScenario.peaceful => AppStrings.text(
    'Стабильность выше, армии меньше, отношения теплее.',
    'Higher stability, smaller armies, warmer relations.',
  ),
};

String challengeLabel(sim.GameChallenge challenge) => switch (challenge) {
  sim.GameChallenge.none => AppStrings.text('Без испытания', 'No challenge'),
  sim.GameChallenge.smallPower => AppStrings.text(
    'Малая держава',
    'Small power',
  ),
  sim.GameChallenge.debtLoop => AppStrings.text(
    'Долговая петля',
    'Debt loop',
  ),
  sim.GameChallenge.isolation => AppStrings.text('Изоляция', 'Isolation'),
  sim.GameChallenge.pacifist => AppStrings.text('Пацифист', 'Pacifist'),
  sim.GameChallenge.armsRace => AppStrings.text(
    'Гонка вооружений',
    'Arms race',
  ),
  sim.GameChallenge.underSanctions => AppStrings.text(
    'Под санкциями',
    'Under sanctions',
  ),
  sim.GameChallenge.shortShift => AppStrings.text(
    'Короткая смена',
    'Short shift',
  ),
  sim.GameChallenge.marathon => AppStrings.text('Марафон', 'Marathon'),
};

String challengeDescription(sim.GameChallenge challenge) => switch (challenge) {
  sim.GameChallenge.none => AppStrings.text(
    'Стандартные правила партии.',
    'Standard game rules.',
  ),
  sim.GameChallenge.smallPower => AppStrings.text(
    'Доступны только страны с ВВП меньше 100 млрд.',
    'Only countries with GDP below 100 bn are available.',
  ),
  sim.GameChallenge.debtLoop => AppStrings.text(
    'Старт с долгом 120% ВВП: придётся выбираться из ямы.',
    'Start with debt at 120% of GDP: you have to climb out of the hole.',
  ),
  sim.GameChallenge.isolation => AppStrings.text(
    'Крупные державы относятся к тебе хуже, союзов на старте нет.',
    'Great powers dislike you more, and you start without alliances.',
  ),
  sim.GameChallenge.pacifist => AppStrings.text(
    'Нельзя объявлять войны: только защита и дипломатия.',
    'You cannot declare wars: only defence and diplomacy.',
  ),
  sim.GameChallenge.armsRace => AppStrings.text(
    'Армии и военные расходы выше, напряжение в мире растёт.',
    'Larger armies and military spending, rising global tension.',
  ),
  sim.GameChallenge.underSanctions => AppStrings.text(
    'Старт под санкциями крупных экономик.',
    'You start under sanctions from major economies.',
  ),
  sim.GameChallenge.shortShift => AppStrings.text(
    'Партия длится один год: 365 дней.',
    'The game lasts one year: 365 days.',
  ),
  sim.GameChallenge.marathon => AppStrings.text(
    'Партия длится десять лет: 3650 дней.',
    'The game lasts ten years: 3650 days.',
  ),
};

String horizonLabel(int days) => switch (days) {
  365 => AppStrings.text('1 год — 365 дней', '1 year — 365 days'),
  3650 => AppStrings.text('10 лет — 3650 дней', '10 years — 3650 days'),
  _ => AppStrings.text('5 лет — 1825 дней', '5 years — 1825 days'),
};

String difficultyCodeLabel(String code) {
  final difficulty = sim.AiDifficulty.fromCode(code);
  return difficulty == null ? '' : difficultyLabel(difficulty);
}

String scenarioCodeLabel(String code) {
  for (final scenario in WorldScenario.values) {
    if (scenario.name == code) return scenarioLabel(scenario);
  }
  return '';
}

String challengeCodeLabel(String code) {
  final challenge = sim.GameChallenge.fromCode(code);
  if (challenge == null || challenge == sim.GameChallenge.none) return '';
  return challengeLabel(challenge);
}

String setupSummary({
  required String difficulty,
  required String scenario,
  required String challenge,
}) {
  final parts = <String>[
    if (difficulty.isNotEmpty) difficulty,
    if (scenario.isNotEmpty) scenario,
    if (challenge.isNotEmpty) challenge,
  ];
  return parts.join(' · ');
}
