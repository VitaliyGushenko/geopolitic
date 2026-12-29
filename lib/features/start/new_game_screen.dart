import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/new_game_setup.dart';
import '../../services/game/seed_code.dart';
import '../../services/game/world_factory.dart';
import '../../services/localization/app_strings.dart';
import '../common/app_colors.dart';
import '../map/map_screen.dart';
import 'difficulty_ui.dart';
import 'game_setup_labels.dart';

/// Экран новой игры: сначала осознанный выбор сложности, затем
/// сворачиваемые дополнительные параметры и переход к выбору страны.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key, this.initialSeed});

  final String? initialSeed;

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  sim.AiDifficulty? _difficulty;
  WorldScenario _scenario = WorldScenario.standard;
  sim.GameChallenge _challenge = sim.GameChallenge.none;
  int _horizonDays = 1825;
  bool _advancedOpen = false;
  late final TextEditingController _seedController;

  @override
  void initState() {
    super.initState();
    _seedController = TextEditingController(text: widget.initialSeed ?? '');
  }

  @override
  void dispose() {
    _seedController.dispose();
    super.dispose();
  }

  bool get _horizonLocked =>
      _challenge == sim.GameChallenge.shortShift ||
      _challenge == sim.GameChallenge.marathon;

  Future<void> _chooseCountry() async {
    final difficulty = _difficulty;
    if (difficulty == null) return;
    final setup = NewGameSetup(
      difficulty: difficulty,
      scenario: _scenario,
      challenge: _challenge,
      horizonDays: _horizonDays,
      seed: SeedCode.decode(_seedController.text),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapScreen(newGame: setup),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 48,
        title: Text(
          AppStrings.newGameTitle,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                children: [
                  Text(
                    AppStrings.chooseDifficulty,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppStrings.difficultyHint,
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final difficulty in sim.AiDifficulty.values) ...[
                        if (difficulty != sim.AiDifficulty.values.first)
                          const SizedBox(width: 8),
                        Expanded(
                          child: _buildDifficultyCard(difficulty),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildAdvanced(),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildDifficultyCard(sim.AiDifficulty difficulty) {
    final selected = _difficulty == difficulty;
    return Semantics(
      button: true,
      selected: selected,
      label: '${difficultyLabel(difficulty)}. ${difficultyDescription(difficulty)}',
      child: Material(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.10)
            : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _difficulty = difficulty),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        difficultyLabel(difficulty),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.check_circle,
                        size: 18,
                        color: AppColors.primary,
                      ),
                  ],
                ),
                Text(
                  difficultyTag(difficulty),
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  difficultyDescription(difficulty),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.78),
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.difficultyEconomy,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final line in difficultyEconomyLines(difficulty))
                  Text(
                    '• $line',
                    style: const TextStyle(fontSize: 11, height: 1.3),
                  ),
                const SizedBox(height: 4),
                Text(
                  AppStrings.difficultyAi,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final line in difficultyAiLines(difficulty))
                  Text(
                    '• $line',
                    style: const TextStyle(fontSize: 11, height: 1.3),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdvanced() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _advancedOpen = !_advancedOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.tune, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${AppStrings.advanced} · ${scenarioLabel(_scenario)}'
                      '${_challenge == sim.GameChallenge.none ? '' : ' · ${challengeLabel(_challenge)}'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _advancedOpen ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_advancedOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<WorldScenario>(
                    key: ValueKey('scenario-${_scenario.name}'),
                    initialValue: _scenario,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: AppStrings.scenarioLabel,
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                    items: [
                      for (final scenario in WorldScenario.values)
                        DropdownMenuItem(
                          value: scenario,
                          child: Text(scenarioLabel(scenario)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _scenario = value);
                    },
                  ),
                  const SizedBox(height: 3),
                  Text(
                    scenarioDescription(_scenario),
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.68),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<sim.GameChallenge>(
                    key: ValueKey('challenge-${_challenge.code}'),
                    initialValue: _challenge,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: AppStrings.challengeLabel,
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                    items: [
                      for (final challenge in sim.GameChallenge.values)
                        DropdownMenuItem(
                          value: challenge,
                          child: Text(challengeLabel(challenge)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _challenge = value;
                        _horizonDays = value.horizonDays;
                      });
                    },
                  ),
                  const SizedBox(height: 3),
                  Text(
                    challengeDescription(_challenge),
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.68),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: ValueKey('horizon-$_horizonDays'),
                    initialValue: _horizonDays,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: AppStrings.horizonLabel,
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                    items: [
                      for (final days in const [365, 1825, 3650])
                        DropdownMenuItem(
                          value: days,
                          child: Text(horizonLabel(days)),
                        ),
                    ],
                    onChanged: _horizonLocked
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _horizonDays = value);
                            }
                          },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _seedController,
                    decoration: InputDecoration(
                      labelText: AppStrings.seedLabel,
                      hintText: AppStrings.seedHint,
                      helperText: AppStrings.seedHelper,
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: Text(AppStrings.back),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: _difficulty == null ? null : _chooseCountry,
                icon: const Icon(Icons.public, size: 18),
                label: Text(AppStrings.chooseCountry),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
