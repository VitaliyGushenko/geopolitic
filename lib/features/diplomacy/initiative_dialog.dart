import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import 'negotiation_sheet.dart';

Future<void> showInitiativeDialog(
  BuildContext context, {
  required GameController controller,
  required String initiativeId,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _InitiativeDialog(controller: controller, initiativeId: initiativeId),
  );
}

class _InitiativeDialog extends StatefulWidget {
  const _InitiativeDialog({
    required this.controller,
    required this.initiativeId,
  });

  final GameController controller;
  final String initiativeId;

  @override
  State<_InitiativeDialog> createState() => _InitiativeDialogState();
}

class _InitiativeDialogState extends State<_InitiativeDialog> {
  String? _message;

  GameController get controller => widget.controller;

  sim.AiInitiative? get initiative {
    for (final item in controller.state.initiatives) {
      if (item.id == widget.initiativeId) return item;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final item = initiative;
    if (item == null || !item.isOpen) {
      return AlertDialog(
        title: const Text('Инициатива закрыта'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      );
    }
    final from = controller.state.countries[item.fromId];
    final player = controller.state.player;
    final relation = sim.relationWithMemory(
      controller.state,
      item.fromId,
      item.toId,
      sim.relationBetween(controller.state, item.fromId, item.toId),
    );
    final armyRatio = (from?.army ?? 0) / math.max(1, player.army);
    return AlertDialog(
      title: Row(
        children: [
          CountryFlag(countryId: item.fromId, width: 32, height: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(item.title, style: const TextStyle(fontSize: 17)),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${item.kind.label} · до дня ${item.deadlineDay}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _contextChip(
                    'Отношения: ${relation >= 0 ? '+' : ''}$relation',
                    relation >= 0 ? AppColors.positive : AppColors.danger,
                  ),
                  _contextChip(
                    'Военный баланс: ${_powerLabel(armyRatio)}',
                    AppColors.text.withValues(alpha: 0.55),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(item.body, style: const TextStyle(fontSize: 13)),
              if (item.deal != null && item.deal!.items.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Условия',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final dealItem in item.deal!.items)
                  Text(
                    '• ${_conditionLabel(dealItem, player)}',
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
              if (_message != null) ...[
                const SizedBox(height: 10),
                Text(
                  _message!,
                  style: TextStyle(color: AppColors.danger, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Позже'),
        ),
        OutlinedButton(
          onPressed: () => _respond(sim.InitiativeResponse.counter),
          child: const Text('Торговаться'),
        ),
        TextButton(
          onPressed: () => _respond(sim.InitiativeResponse.refuse),
          child: const Text('Отказать'),
        ),
        FilledButton(
          onPressed: () => _respond(sim.InitiativeResponse.accept),
          child: const Text('Принять'),
        ),
      ],
    );
  }

  Widget _contextChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _powerLabel(double ratio) {
    if (ratio >= 1.15) {
      return 'сильнее вас в ${ratio.toStringAsFixed(1)}×';
    }
    if (ratio <= 0.01) return 'у вас подавляющий перевес';
    if (ratio <= 0.87) {
      return 'вы сильнее в ${(1 / ratio).toStringAsFixed(1)}×';
    }
    return 'примерно равны';
  }

  String _conditionLabel(sim.DealItem item, sim.CountryState player) {
    final targetName = controller.state.countries[item.toId]?.name ?? item.toId;
    switch (item.type) {
      case sim.DealItemType.cash:
      case sim.DealItemType.reparations:
        final share = player.gdp > 0 ? item.amount / player.gdp * 100 : 0.0;
        final shareText = share < 0.1 ? '<0.1' : share.toStringAsFixed(1);
        return '${item.type.label}: ${item.amount.toStringAsFixed(1)} млрд '
            '($shareText% вашего ВВП)';
      case sim.DealItemType.demilitarization:
        return 'Демилитаризация: $targetName';
      case sim.DealItemType.sanctionLift:
        return 'Снятие санкций: $targetName';
      default:
        return item.type.label;
    }
  }

  void _respond(sim.InitiativeResponse response) {
    final outcome = controller.respondToInitiative(
      widget.initiativeId,
      response,
    );
    if (outcome.negotiation != null) {
      Navigator.of(context).pop();
      showNegotiationSheet(
        context,
        controller: controller,
        sessionId: outcome.negotiation!.id,
      );
      return;
    }
    if (outcome.ok) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _message = outcome.message);
  }
}

Future<void> showCoalitionDialog(
  BuildContext context, {
  required GameController controller,
  required String coalitionId,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      sim.Coalition? coalition;
      for (final item in controller.state.coalitions) {
        if (item.id == coalitionId) coalition = item;
      }
      if (coalition == null) {
        return AlertDialog(
          title: const Text('Коалиция распалась'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        );
      }
      final target =
          controller.state.countries[coalition.targetId]?.name ??
          coalition.targetId;
      return AlertDialog(
        title: Text(coalition.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Цель: сдерживание $target. Участников: '
                '${coalition.members.length}.',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              for (final member in coalition.members)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      CountryFlag(countryId: member, width: 22, height: 14),
                      const SizedBox(width: 6),
                      Text(
                        controller.state.countries[member]?.name ?? member,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      );
    },
  );
}
