import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Сводка разведывательных операций и активных эффектов.
class IntelOverviewSheet extends StatelessWidget {
  const IntelOverviewSheet({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.78,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final state = controller.state;
              final playerId = state.playerCountryId;
              final reveals = state.intelReveals
                  .where(
                    (reveal) =>
                        reveal.actorId == playerId &&
                        reveal.isActiveOn(state.day),
                  )
                  .toList(growable: false);
              final caused = controller.activeIntelEffects
                  .where(
                    (effect) =>
                        effect.type != sim.IntelEffectType.counterintelligence,
                  )
                  .toList(growable: false);
              final against = sim
                  .activeIntelEffectsAgainst(state, playerId)
                  .where(
                    (effect) =>
                        effect.type != sim.IntelEffectType.counterintelligence,
                  )
                  .toList(growable: false);
              final counter = state.intelEffects.where(
                (effect) =>
                    effect.type == sim.IntelEffectType.counterintelligence &&
                    effect.targetId == playerId &&
                    effect.isActiveOn(state.day),
              );
              final missions = controller.recentIntelMissions;

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.text.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Разведка',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'Бюджет: ${(state.player.intelShare * 100).toStringAsFixed(1)}% ВВП',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (counter.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Контрразведка активна до дня '
                        '${counter.first.expiresDay + 1}.',
                        style: const TextStyle(
                          color: Color(0xFF1E8E5A),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        final outcome = controller.runCounterintelligence();
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text(outcome.message)),
                          );
                      },
                      icon: const Icon(Icons.security, size: 17),
                      label: Text(
                        'Контрразведка · '
                        '${(state.player.gdp * 0.0004).toStringAsFixed(2)} млрд',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionTitle('Разведданные'),
                  const SizedBox(height: 8),
                  if (reveals.isEmpty)
                    const _EmptyRow('Актуальных разведданных нет.')
                  else
                    for (final reveal in reveals) ...[
                      _IntelRow(
                        icon: Icons.radar,
                        title:
                            state.countries[reveal.targetId]?.name ??
                            reveal.targetId,
                        subtitle: _expiry(reveal.expiresDay),
                        color: const Color(0xFF1E8E5A),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                  _SectionTitle('Ваши операции'),
                  const SizedBox(height: 8),
                  if (caused.isEmpty)
                    const _EmptyRow('Активных диверсий нет.')
                  else
                    for (final effect in caused) ...[
                      _IntelRow(
                        icon: switch (effect.type) {
                          sim.IntelEffectType.sabotage => Icons.bolt,
                          sim.IntelEffectType.destabilization =>
                            Icons.crisis_alert,
                          sim.IntelEffectType.counterintelligence =>
                            Icons.security,
                        },
                        title:
                            '${state.countries[effect.targetId]?.name ?? effect.targetId} · ${effect.type.label}',
                        subtitle: _expiry(effect.expiresDay),
                        color: const Color(0xFFB26A00),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                  _SectionTitle('Операции против вас'),
                  const SizedBox(height: 8),
                  if (against.isEmpty)
                    const _EmptyRow('Враждебных операций не обнаружено.')
                  else
                    for (final effect in against) ...[
                      _IntelRow(
                        icon: Icons.report_gmailerrorred,
                        title:
                            '${state.countries[effect.actorId]?.name ?? effect.actorId} · ${effect.type.label}',
                        subtitle: _expiry(effect.expiresDay),
                        color: const Color(0xFFC0392B),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                  _SectionTitle('Последние операции'),
                  const SizedBox(height: 8),
                  if (missions.isEmpty)
                    const _EmptyRow('Операций ещё не было.')
                  else
                    for (final mission in missions) ...[
                      _IntelRow(
                        icon: mission.success
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        title:
                            '${mission.type.label} · ${state.countries[mission.targetId]?.name ?? mission.targetId}',
                        subtitle:
                            'День ${mission.day + 1} · '
                            '${mission.success ? 'успех' : 'провал и утечка'}',
                        color: mission.success
                            ? const Color(0xFF1E8E5A)
                            : const Color(0xFFC0392B),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _IntelRow extends StatelessWidget {
  const _IntelRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.45),
          fontSize: 12,
        ),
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

String _expiry(int day) {
  final date = sim.WorldState.startDate.add(Duration(days: day));
  return 'до ${date.day}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
