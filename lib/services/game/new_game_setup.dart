import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import 'world_factory.dart';

/// Параметры новой партии, выбранные на экране «Новая игра».
///
/// Хранятся отдельно от `MapScreen`, чтобы поток «старт → сложность →
/// доп. параметры → выбор страны» не смешивался с параметрами уже идущей
/// партии и старыми тестами карты.
class NewGameSetup {
  const NewGameSetup({
    this.difficulty = sim.AiDifficulty.normal,
    this.scenario = WorldScenario.standard,
    this.challenge = sim.GameChallenge.none,
    this.horizonDays = 1825,
    this.seed,
  });

  final sim.AiDifficulty difficulty;
  final WorldScenario scenario;
  final sim.GameChallenge challenge;
  final int horizonDays;
  final int? seed;
}
