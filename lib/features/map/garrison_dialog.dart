import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

enum GarrisonMode {
  replenish('Пополнить гарнизон'),
  withdraw('Забрать из гарнизона');

  const GarrisonMode(this.label);

  final String label;
}

Future<void> showGarrisonDialog(
  BuildContext context, {
  required GameController controller,
  required String regionId,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _GarrisonDialog(
      controller: controller,
      regionId: regionId,
    ),
  );
}

class _GarrisonDialog extends StatefulWidget {
  const _GarrisonDialog({required this.controller, required this.regionId});

  final GameController controller;
  final String regionId;

  @override
  State<_GarrisonDialog> createState() => _GarrisonDialogState();
}

class _GarrisonDialogState extends State<_GarrisonDialog> {
  GarrisonMode _mode = GarrisonMode.replenish;
  double _amount = 0;

  @override
  Widget build(BuildContext context) {
    final region = widget.controller.state.regions[widget.regionId];
    if (region == null) {
      return const AlertDialog(content: Text('Регион не найден'));
    }
    final reserve = widget.controller.armyReserve;
    final movement = widget.controller.armyMovementRemaining;
    final maxAmount = (_mode == GarrisonMode.replenish
            ? math.min(reserve, movement)
            : math.min(region.troops, movement))
        .toDouble();
    final safeAmount =
        _amount.clamp(0.0, math.max(0.0, maxAmount)).toDouble();
    final after = _mode == GarrisonMode.replenish
        ? region.troops + safeAmount
        : region.troops - safeAmount;

    return AlertDialog(
      title: const Text('Гарнизон'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              region.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SegmentedButton<GarrisonMode>(
              segments: [
                for (final mode in GarrisonMode.values)
                  ButtonSegment(value: mode, label: Text(mode.label)),
              ],
              selected: {_mode},
              onSelectionChanged: (values) {
                setState(() {
                  _mode = values.first;
                  _amount = 0;
                });
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _Info(label: 'Сейчас', value: '${_num(region.troops)} тыс.'),
                _Info(label: 'Резерв', value: '${_num(reserve)} тыс.'),
                _Info(label: 'Лимит перемещения', value: '${_num(movement)} тыс.'),
                _Info(label: 'После', value: '${_num(after)} тыс.'),
              ],
            ),
            const SizedBox(height: 8),
            if (maxAmount <= 0)
              Text(
                _mode == GarrisonMode.replenish
                    ? 'Нет доступного резерва или лимита перемещения.'
                    : 'В гарнизоне нет войск для вывода.',
                style: const TextStyle(color: Color(0xFFFFB4A9), fontSize: 12),
              )
            else ...[
              Slider(
                value: safeAmount,
                min: 0,
                max: maxAmount,
                divisions: 20,
                label: '${_num(safeAmount)} тыс.',
                onChanged: (value) => setState(() => _amount = value),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final share in const [0.25, 0.5, 1.0])
                    OutlinedButton(
                      onPressed: () =>
                          setState(() => _amount = maxAmount * share),
                      child: Text(share == 1 ? 'Все' : '${(share * 100).round()}%'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: safeAmount <= 0
              ? null
              : () {
                  final target = _mode == GarrisonMode.replenish
                      ? region.troops + safeAmount
                      : region.troops - safeAmount;
                  final message = widget.controller.setRegionTroops(
                    widget.regionId,
                    target,
                  );
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(message)));
                },
          child: const Text('Применить'),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value});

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
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 10,
          ),
        ),
        Text(value, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

String _num(double value) => formatNumber(value, digits: 1);
