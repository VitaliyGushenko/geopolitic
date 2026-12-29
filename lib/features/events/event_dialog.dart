import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/feedback_service.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

bool _eventDialogShowing = false;

Future<void> showPendingEventDialog(
  BuildContext context,
  GameController controller,
) async {
  if (_eventDialogShowing) return;
  final pending = controller.pendingEvent;
  final event = controller.pendingEventDefinition;
  if (pending == null || event == null) return;
  final chain = pending.chainId == null
      ? null
      : sim.chainById(pending.chainId!);

  _eventDialogShowing = true;
  FeedbackService.event();
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _EventDialog(
        controller: controller,
        event: event,
        targetCountryId: pending.targetCountryId,
        chain: chain,
        stageIndex: pending.stageIndex,
      ),
    );
  } finally {
    _eventDialogShowing = false;
  }
}

class _EventDialog extends StatelessWidget {
  const _EventDialog({
    required this.controller,
    required this.event,
    required this.targetCountryId,
    this.chain,
    this.stageIndex,
  });

  final GameController controller;
  final sim.GameEvent event;
  final String targetCountryId;
  final sim.EventChain? chain;
  final int? stageIndex;

  @override
  Widget build(BuildContext context) {
    final target = targetCountryId.isEmpty
        ? null
        : controller.state.countries[targetCountryId];

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            _eventIcon(event.type),
            size: 22,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(event.title)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (chain != null) ...[
              Text(
                'Цепочка: ${chain!.title}'
                '${stageIndex == null ? '' : ' · этап ${stageIndex! + 1}'}',
                style: TextStyle(
                  color: AppColors.warning,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(event.body, style: const TextStyle(height: 1.4)),
            if (target != null) ...[
              const SizedBox(height: 8),
              Text(
                'Связанная страна: ${target.name}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
            ],
            const SizedBox(height: 16),
            for (var index = 0; index < event.choices.length; index += 1) ...[
              _ChoiceCard(
                choice: event.choices[index],
                country: controller.country,
                onPressed: () {
                  controller.resolveEvent(index);
                  Navigator.of(context).pop();
                },
              ),
              if (index < event.choices.length - 1) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.choice,
    required this.country,
    required this.onPressed,
  });

  final sim.EventChoice choice;
  final sim.CountryState country;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final effects = _effectSummary(choice.effects, country);
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.text.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              choice.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              choice.description,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 12,
                height: 1.35,
              ),
            ),
            if (effects.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                effects,
                style: TextStyle(color: AppColors.warning, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

IconData _eventIcon(String type) {
  return switch (type) {
    'economy' => Icons.trending_up,
    'politics' => Icons.account_balance,
    'disaster' => Icons.warning_amber,
    'tech' => Icons.memory,
    'diplomacy' => Icons.handshake_outlined,
    'military' => Icons.military_tech_outlined,
    'security' => Icons.shield_outlined,
    _ => Icons.event,
  };
}

String _effectSummary(sim.EventEffects effects, sim.CountryState country) {
  final parts = <String>[];
  final treasuryDelta = sim.eventTreasuryDelta(country, effects);
  if (treasuryDelta.abs() >= 0.0000001) {
    parts.add(
      'казна ${treasuryDelta > 0 ? '+' : ''}${formatMoney(treasuryDelta)}',
    );
  }
  final gdpDelta = sim.eventGdpDeltaShare(effects);
  if (gdpDelta != 0) {
    final pct = (gdpDelta * 100).toStringAsFixed(2);
    parts.add('ВВП ${gdpDelta > 0 ? '+' : ''}$pct%');
  }
  if (effects.debtShare != 0) {
    parts.add('долг ${(effects.debtShare * 100).toStringAsFixed(1)}% ВВП');
  }
  if (effects.stability != 0) {
    parts.add(
      'стабильность ${effects.stability > 0 ? '+' : ''}'
      '${effects.stability.toStringAsFixed(0)}',
    );
  }
  if (effects.legitimacy != 0) {
    parts.add(
      'легитимность ${effects.legitimacy > 0 ? '+' : ''}'
      '${effects.legitimacy.toStringAsFixed(0)}',
    );
  }
  if (effects.corruption != 0) {
    parts.add(
      'коррупция ${effects.corruption > 0 ? '+' : ''}'
      '${effects.corruption.toStringAsFixed(0)}',
    );
  }
  if (effects.eliteSupport != 0) {
    parts.add(
      'элиты ${effects.eliteSupport > 0 ? '+' : ''}'
      '${effects.eliteSupport.toStringAsFixed(0)}',
    );
  }
  if (effects.infrastructure != 0) {
    parts.add(
      'инфраструктура ${effects.infrastructure > 0 ? '+' : ''}'
      '${effects.infrastructure.toStringAsFixed(0)}',
    );
  }
  void addShare(String label, double value) {
    if (value == 0) return;
    parts.add(
      '$label ${value > 0 ? '+' : ''}${(value * 100).toStringAsFixed(1)} п.п.',
    );
  }

  addShare('налог', effects.taxRate);
  addShare('военные расходы', effects.militaryShare);
  addShare('соцрасходы', effects.socialShare);
  addShare('разведка', effects.intelShare);
  addShare('инфраструктура (бюджет)', effects.infraShare);
  if (effects.armyShare != 0) {
    parts.add(
      'армия ${effects.armyShare > 0 ? '+' : ''}'
      '${(effects.armyShare * 100).toStringAsFixed(0)}%',
    );
  }
  if (effects.influence != 0) {
    parts.add(
      'влияние ${effects.influence > 0 ? '+' : ''}${effects.influence}',
    );
  }
  if (effects.relationDelta != 0) {
    parts.add(
      'отношения ${effects.relationDelta > 0 ? '+' : ''}'
      '${effects.relationDelta}',
    );
  }
  return parts.join(' · ');
}
