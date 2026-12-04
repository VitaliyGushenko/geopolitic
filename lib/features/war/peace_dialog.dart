import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

bool _peaceDialogShowing = false;

Future<void> showPendingPeaceDialog(
  BuildContext context,
  GameController controller,
) async {
  if (_peaceDialogShowing) return;
  final pending = controller.pendingPeace;
  if (pending == null) return;
  final war = controller.warById(pending.warId);
  if (war == null) {
    controller.rejectPeaceOffer();
    return;
  }

  _peaceDialogShowing = true;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final from = controller.state.countries[pending.fromCountryId];
        final score = controller.warScore(pending.warId);
        final capitulation = pending.offer == sim.PeaceOffer.capitulate;
        return AlertDialog(
          title: const Text('Предложение мира'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${from?.name ?? pending.fromCountryId} '
                '${capitulation ? 'готова капитулировать' : 'предлагает белый мир'}.',
                style: const TextStyle(height: 1.4),
              ),
              const SizedBox(height: 12),
              _InfoRow(
                label: 'Военный счёт',
                value: score > 0 ? '+$score' : '$score',
              ),
              _InfoRow(
                label: 'Предложение',
                value: capitulation ? 'Капитуляция и репарации' : 'Белый мир',
              ),
              if (capitulation)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Противник выплатит репарации, но сохранит свои регионы.',
                    style: TextStyle(fontSize: 11, height: 1.35),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                controller.rejectPeaceOffer();
                Navigator.of(context).pop();
              },
              child: const Text('Продолжить войну'),
            ),
            FilledButton(
              onPressed: () {
                controller.acceptPeaceOffer();
                Navigator.of(context).pop();
              },
              child: Text(capitulation ? 'Принять капитуляцию' : 'Принять мир'),
            ),
          ],
        );
      },
    );
  } finally {
    _peaceDialogShowing = false;
  }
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
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 12,
              ),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
