import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/app_settings.dart';
import '../../services/settings/feedback_service.dart';

import 'package:geopolitica/features/common/app_colors.dart';

bool _gameEndDialogShowing = false;

enum GameEndChoice { sandbox, newGame, replayWorld }

/// Возвращает выбор игрока после финала.
Future<GameEndChoice> showGameEndDialog(
  BuildContext context,
  GameController controller, {
  List<String> newAchievements = const [],
  String? nextChallenge,
  bool allowReplay = false,
}) async {
  if (_gameEndDialogShowing) return GameEndChoice.sandbox;
  final end = controller.gameEnd;
  if (end == null) return GameEndChoice.sandbox;

  _gameEndDialogShowing = true;
  if (controller.ambitionResult.success) {
    FeedbackService.victory();
  } else {
    FeedbackService.defeat();
  }
  try {
    final result = await showDialog<GameEndChoice>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _GameEndDialog(
        controller: controller,
        end: end,
        newAchievements: newAchievements,
        nextChallenge: nextChallenge,
        allowReplay: allowReplay,
      ),
    );
    return result ?? GameEndChoice.sandbox;
  } finally {
    _gameEndDialogShowing = false;
  }
}

class _GameEndDialog extends StatelessWidget {
  const _GameEndDialog({
    required this.controller,
    required this.end,
    this.newAchievements = const [],
    this.nextChallenge,
    this.allowReplay = false,
  });

  final GameController controller;
  final sim.GameEnd end;
  final List<String> newAchievements;
  final String? nextChallenge;
  final bool allowReplay;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final player = state.player;
    final regions = state.regions.values
        .where((region) => region.ownerId == player.id)
        .length;
    final allies = sim
        .activeTreatiesOf(state, player.id)
        .where((treaty) => treaty.type == sim.TreatyType.militaryAlliance)
        .length;
    final wars = state.wars.where((war) => war.involves(player.id)).length;
    final ambition = controller.ambitionResult;
    final reasonLabel = end.reason == sim.GameEndReason.timeLimit
        ? 'Смена завершена · ${state.horizonDays} дней'
        : end.reason.label;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.emoji_events_outlined, color: Color(0xFFB26A00)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(end.title.isEmpty ? 'Итоги партии' : end.title),
                Text(
                  reasonLabel,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: TweenAnimationBuilder<double>(
        tween: Tween(begin: AppSettings.instance.reduceMotion ? 1 : 0, end: 1),
        duration: AppSettings.instance.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.97 + 0.03 * value, child: child),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _BigStat(
                        label: 'Место в мире',
                        value: '#${end.rank} из ${end.totalCountries}',
                      ),
                    ),
                    Expanded(
                      child: _BigStat(
                        label: 'Индекс влияния',
                        value: end.score.toStringAsFixed(1),
                      ),
                    ),
                    Expanded(
                      child: _BigStat(
                        label: 'Дней у власти',
                        value: '${end.day}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (state.challenge != sim.GameChallenge.none ||
                    state.horizonDays != 1825)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      [
                        if (state.challenge != sim.GameChallenge.none)
                          'Испытание: ${state.challenge.label}',
                        'Длина: ${state.horizonDays} дн.',
                      ].join(' · '),
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.6),
                        fontSize: 11,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ambition.success
                        ? const Color(0x159FE3B0)
                        : const Color(0x15FFB4A9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ambition.success
                          ? const Color(0x559FE3B0)
                          : const Color(0x55FFB4A9),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        ambition.success
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                        color: ambition.success
                            ? const Color(0xFF1E8E5A)
                            : const Color(0xFFC0392B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Цель: ${ambition.title} — '
                              '${ambition.success ? 'достигнута' : 'не достигнута'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ambition.detail,
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.55),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (newAchievements.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const _SectionTitle('Новые достижения'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final title in newAchievements)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x159FE3B0),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0x559FE3B0)),
                          ),
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (nextChallenge != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.text.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.flag_circle_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Следующий вызов: $nextChallenge',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _SectionTitle('Из чего сложился результат'),
                const SizedBox(height: 8),
                _BreakdownRow(
                  label: 'Экономика · 30%',
                  value: end.economyScore,
                ),
                _BreakdownRow(
                  label: 'Военная мощь · 25%',
                  value: end.militaryScore,
                ),
                _BreakdownRow(label: 'Технологии · 20%', value: end.techScore),
                _BreakdownRow(label: 'Союзы · 15%', value: end.allianceScore),
                _BreakdownRow(
                  label: 'Стабильность · 10%',
                  value: end.stabilityScore,
                ),
                if (end.penalty > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Штрафы: −${end.penalty.toStringAsFixed(1)}',
                    style: const TextStyle(
                      color: Color(0xFFC0392B),
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _SectionTitle('Страна на финише'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 22,
                  runSpacing: 8,
                  children: [
                    _Metric(label: 'ВВП', value: '${_num(player.gdp)} млрд'),
                    _Metric(
                      label: 'ВВП на душу',
                      value: '${_num(player.gdpPerCapita, 0)} \$',
                    ),
                    _Metric(
                      label: 'Армия',
                      value: '${_num(player.army, 0)} тыс.',
                    ),
                    _Metric(
                      label: 'Технологии',
                      value: player.tech.toStringAsFixed(1),
                    ),
                    _Metric(
                      label: 'Стабильность',
                      value: player.stability.toStringAsFixed(0),
                    ),
                    _Metric(label: 'Регионы', value: '$regions'),
                    _Metric(label: 'Военные союзники', value: '$allies'),
                    _Metric(label: 'Войны', value: '$wars'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(GameEndChoice.sandbox),
          child: const Text('Продолжить в sandbox'),
        ),
        if (allowReplay)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(GameEndChoice.replayWorld),
            child: const Text('Повторить мир'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(GameEndChoice.newGame),
          child: const Text('Новая партия'),
        ),
      ],
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.5),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final color = value >= 66
        ? const Color(0xFF1E8E5A)
        : value >= 33
        ? const Color(0xFFB26A00)
        : const Color(0xFFC0392B);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.6),
                fontSize: 11,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (value / 100).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: AppColors.text.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              value.toStringAsFixed(0),
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.text.withValues(alpha: 0.65),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

String _num(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  final parts = text.split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return parts.length > 1 ? '$integer,${parts[1]}' : integer;
}
