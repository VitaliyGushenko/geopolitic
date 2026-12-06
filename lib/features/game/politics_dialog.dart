import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

Future<void> showPoliticsDialog(
  BuildContext context,
  GameController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) => _PoliticsDialog(controller: controller),
  );
}

class _PoliticsDialog extends StatelessWidget {
  const _PoliticsDialog({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final country = controller.country;
        final election = controller.daysToElection;
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.account_balance, color: Color(0xFF9DB8FF)),
              SizedBox(width: 10),
              Text('Внутренняя политика'),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${country.government.label} · ${country.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      _Metric(
                        label: 'Легитимность',
                        value: country.legitimacy.toStringAsFixed(0),
                        color: const Color(0xFF9FE3B0),
                      ),
                      _Metric(
                        label: 'Элиты',
                        value: country.eliteSupport.toStringAsFixed(0),
                        color: country.eliteSupport < 25
                            ? const Color(0xFFFFB4A9)
                            : const Color(0xFFFFD166),
                      ),
                      _Metric(
                        label: 'Коррупция',
                        value: country.corruption.toStringAsFixed(0),
                        color: country.corruption > 50
                            ? const Color(0xFFFFB4A9)
                            : const Color(0xFF9DB8FF),
                      ),
                      _Metric(
                        label: 'Стабильность',
                        value: country.stability.toStringAsFixed(0),
                        color: const Color(0xFF9DB8FF),
                      ),
                      _Metric(
                        label: 'Реваншизм',
                        value: country.revanchism.toStringAsFixed(0),
                        color: country.revanchism > 50
                            ? const Color(0xFFFFB4A9)
                            : Colors.white70,
                      ),
                      _Metric(
                        label: 'Выборы',
                        value: election == null ? 'нет' : 'через $election дн.',
                        color: election != null && election <= 30
                            ? const Color(0xFFFFD166)
                            : Colors.white70,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _politicalHint(country),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final action in sim.PoliticalAction.values) ...[
                    _ActionCard(
                      controller: controller,
                      action: action,
                      amount: controller.politicalActionCost(action),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        );
      },
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.controller,
    required this.action,
    required this.amount,
  });

  final GameController controller;
  final sim.PoliticalAction action;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final affordable = controller.country.treasury >= amount;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(_iconFor(action), size: 20, color: const Color(0xFF9DB8FF)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _descriptionFor(action),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 10,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: affordable
                ? () {
                    final outcome = controller.performPoliticalAction(action);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(outcome.message)));
                  }
                : null,
            child: Text(formatMoney(amount)),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 105,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

String _politicalHint(sim.CountryState country) {
  if (country.eliteSupport < 20 && country.legitimacy < 35) {
    return 'Элиты и общество на грани. Возможен переворот: срочно '
        'нужны деньги на элиты или антикоррупционная кампания.';
  }
  if (country.corruption > 60) {
    return 'Коррупция разъедает бюджет и доверие. Антикоррупционная '
        'кампания ударит по элитам, но оздоровит экономику.';
  }
  if (country.government == sim.GovernmentType.democracy) {
    return 'Демократия: выборы каждые 365 дней. Поддержка элит и '
        'легитимность определяют, сохранит ли власть большинство.';
  }
  if (country.government == sim.GovernmentType.authoritarian) {
    return 'Авторитарный режим: выборов нет, но низкая поддержка элит '
        'повышает риск силового переворота.';
  }
  return 'Гибридный режим: власть держится на балансе элит, общества '
      'и силовых структур.';
}

IconData _iconFor(sim.PoliticalAction action) {
  return switch (action) {
    sim.PoliticalAction.antiCorruption => Icons.gavel,
    sim.PoliticalAction.elitePatronage => Icons.handshake_outlined,
    sim.PoliticalAction.publicCampaign => Icons.campaign_outlined,
  };
}

String _descriptionFor(sim.PoliticalAction action) {
  return switch (action) {
    sim.PoliticalAction.antiCorruption =>
      'Коррупция −8, элиты −3, легитимность +2',
    sim.PoliticalAction.elitePatronage =>
      'Элиты +8, коррупция +4, легитимность −1',
    sim.PoliticalAction.publicCampaign =>
      'Легитимность +5, элиты −1, коррупция −1',
  };
}
