import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/feedback_service.dart';
import '../common/country_flag.dart';
import '../diplomacy/negotiation_sheet.dart';
import 'territory_trade_map.dart';

import 'package:geopolitica/features/common/app_colors.dart';

bool _peaceDialogShowing = false;

/// Показывает предложение мира и возвращает текст результата.
Future<String?> showPendingPeaceDialog(
  BuildContext context,
  GameController controller,
) async {
  if (_peaceDialogShowing) return null;
  final pending = controller.pendingPeace;
  if (pending == null) return null;
  final war = controller.warById(pending.warId);
  if (war == null) {
    controller.rejectPeaceOffer();
    return null;
  }

  // Обычное мирное предложение ИИ открываем в том же интерфейсе, что и
  // переговоры игрока. Старый диалог остаётся только для обмена пленными.
  if (pending.offer != sim.PeaceOffer.prisonerExchange) {
    final session = controller.convertPendingPeaceToNegotiation();
    if (session != null) {
      if (!context.mounted) return null;
      await showNegotiationSheet(
        context,
        controller: controller,
        sessionId: session.id,
      );
      return null;
    }
  }

  _peaceDialogShowing = true;
  FeedbackService.peace();
  try {
    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final state = controller.state;
        final from = state.countries[pending.fromCountryId];
        final mediator = pending.mediatorId.isEmpty
            ? null
            : state.countries[pending.mediatorId];
        final score = controller.warScore(pending.warId);
        final playerId = state.playerCountryId;
        final toPlayer = pending.cededToId == playerId;
        final regionNames = pending.cededRegionIds
            .map((id) => state.regions[id]?.name ?? id)
            .toList(growable: false);

        final title = pending.offer == sim.PeaceOffer.prisonerExchange
            ? 'Обмен пленными'
            : switch (pending.kind) {
                sim.PeaceProposalKind.aiOffer => 'Предложение мира',
                sim.PeaceProposalKind.ceasefireCounter =>
                  'Условие прекращения огня',
                sim.PeaceProposalKind.mediatorPlan => 'Мирный план посредника',
              };
        final description = pending.text.isNotEmpty
            ? pending.text
            : '${from?.name ?? pending.fromCountryId} '
                  '${pending.offer == sim.PeaceOffer.capitulate ? 'готова капитулировать' : 'предлагает белый мир'}.';

        return AlertDialog(
          title: Text(title),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CountryFlag(
                        countryId: pending.fromCountryId,
                        width: 28,
                        height: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          from?.name ?? pending.fromCountryId,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (mediator != null) ...[
                        const Icon(Icons.handshake_outlined, size: 16),
                        const SizedBox(width: 4),
                        Text('посредник: ${mediator.name}'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(description, style: const TextStyle(height: 1.4)),
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: 'Раунд переговоров',
                    value: '${pending.round} / ${pending.maxRounds}',
                  ),
                  _InfoRow(
                    label: 'Военный счёт',
                    value: score > 0 ? '+$score' : '$score',
                  ),
                  _InfoRow(label: 'Предложение', value: pending.offer.label),
                  if (pending.offer == sim.PeaceOffer.prisonerExchange) ...[
                    _InfoRow(
                      label: 'Вернут наших',
                      value: '${pending.powFromEnemy.toStringAsFixed(1)} тыс.',
                    ),
                    _InfoRow(
                      label: 'Отдадим их',
                      value: '${pending.powFromUs.toStringAsFixed(1)} тыс.',
                    ),
                  ],
                  if (pending.hasTerritories)
                    _InfoRow(
                      label: toPlayer ? 'К вам отходят' : 'От вас отходят',
                      value: regionNames.join(', '),
                    ),
                  if (pending.sweetener.isNotEmpty)
                    _InfoRow(
                      label: 'Бонус посредника',
                      value: _sweetenerLabel(pending.sweetener),
                    ),
                  if (pending.offer == sim.PeaceOffer.capitulate)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Противник выплатит репарации.',
                        style: TextStyle(fontSize: 11, height: 1.35),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            if (pending.offer != sim.PeaceOffer.prisonerExchange)
              TextButton(
                onPressed: pending.round >= pending.maxRounds
                    ? null
                    : () => _counterPeace(context, controller, pending, score),
                child: const Text('Торговаться'),
              ),
            TextButton(
              onPressed: () {
                controller.rejectPeaceOffer();
                Navigator.of(context).pop(
                  pending.offer == sim.PeaceOffer.prisonerExchange
                      ? 'Вы отклонили обмен пленными.'
                      : 'Вы отклонили предложение мира.',
                );
              },
              child: Text(
                pending.kind == sim.PeaceProposalKind.aiOffer &&
                        pending.offer != sim.PeaceOffer.prisonerExchange
                    ? 'Продолжить войну'
                    : 'Отклонить',
              ),
            ),
            FilledButton(
              onPressed: () {
                final outcome = controller.acceptPeaceOffer();
                Navigator.of(context).pop(outcome.message);
              },
              child: Text(
                pending.offer == sim.PeaceOffer.prisonerExchange
                    ? 'Обменять'
                    : switch (pending.kind) {
                        sim.PeaceProposalKind.aiOffer => 'Принять мир',
                        sim.PeaceProposalKind.ceasefireCounter =>
                          'Принять условия',
                        sim.PeaceProposalKind.mediatorPlan => 'Принять план',
                      },
              ),
            ),
          ],
        );
      },
    );
  } finally {
    _peaceDialogShowing = false;
  }
}

Future<void> _counterPeace(
  BuildContext context,
  GameController controller,
  sim.PendingPeace pending,
  int score,
) async {
  final war = controller.warById(pending.warId);
  if (war == null) return;
  final playerIsAttacker = war.isAttackerSide(controller.state.playerCountryId);
  final options = <sim.PeaceOffer>[
    sim.PeaceOffer.whitePeace,
    if (score > 0) sim.PeaceOffer.reparations,
    if (playerIsAttacker &&
        score >= 50 &&
        controller.annexableRegions(pending.warId).isNotEmpty)
      sim.PeaceOffer.annexOccupied,
    if (score > 0 &&
        (controller.exchangeableRegions(pending.warId).isNotEmpty ||
            controller.exchangeableOwnRegions(pending.warId).isNotEmpty))
      sim.PeaceOffer.regionExchange,
    if (playerIsAttacker && score > 20) sim.PeaceOffer.demilitarization,
    if (playerIsAttacker && score >= 55) sim.PeaceOffer.regimeChange,
    if (score <= 0) sim.PeaceOffer.capitulate,
  ];
  final offer = await showDialog<sim.PeaceOffer>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Контрпредложение'),
      children: [
        for (final option in options)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(option),
            child: Text(option.label),
          ),
      ],
    ),
  );
  if (offer == null || !context.mounted) return;
  List<String>? regionIds;
  List<String>? giveRegionIds;
  if (offer == sim.PeaceOffer.regionExchange) {
    final selection = await showTerritoryTradeMap(
      context,
      controller: controller,
      warId: pending.warId,
    );
    if (selection == null || !context.mounted) return;
    regionIds = selection.demand;
    giveRegionIds = selection.give;
    if (regionIds.isEmpty && giveRegionIds.isEmpty) return;
  }
  final outcome = controller.counterPeaceOffer(
    offer,
    regionIds: regionIds,
    giveRegionIds: giveRegionIds,
  );
  Navigator.of(context).pop(outcome.message);
}

String _sweetenerLabel(String sweetener) {
  return switch (sweetener) {
    'trade' => 'Торговое соглашение',
    'sanctions' => 'Снятие санкций',
    _ => 'Экономическая помощь',
  };
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
