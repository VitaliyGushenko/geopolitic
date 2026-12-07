import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';

/// Перевооружение армии: игрок меняет доли родов войск за казну.
Future<void> showArmyCompositionDialog(
  BuildContext context, {
  required GameController controller,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _ArmyCompositionDialog(controller: controller),
  );
}

class _ArmyCompositionDialog extends StatefulWidget {
  const _ArmyCompositionDialog({required this.controller});

  final GameController controller;

  @override
  State<_ArmyCompositionDialog> createState() => _ArmyCompositionDialogState();
}

class _ArmyCompositionDialogState extends State<_ArmyCompositionDialog> {
  static const _branches = [
    ('infantry', 'Пехота'),
    ('armor', 'Броня'),
    ('artillery', 'Артиллерия'),
    ('air', 'Авиация'),
    ('navy', 'Флот'),
  ];

  late Map<String, double> _values;
  String _message = '';

  @override
  void initState() {
    super.initState();
    final current = widget.controller.country.armyComposition;
    final total = current.values.fold<double>(0, (sum, value) => sum + value);
    _values = {
      for (final (code, _) in _branches)
        code: total <= 0 ? 0.2 : (current[code] ?? 0) / total,
    };
  }

  double get _cost {
    final current = widget.controller.country.armyComposition;
    var delta = 0.0;
    for (final (code, _) in _branches) {
      delta += ((_values[code] ?? 0) - (current[code] ?? 0)).abs();
    }
    return widget.controller.country.gdp * 0.0015 * delta;
  }

  void _apply() {
    final result = widget.controller.setArmyComposition(_values);
    setState(() => _message = result);
    if (result.startsWith('Состав армии обновлён')) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final country = widget.controller.country;
    return AlertDialog(
      title: const Text('Состав армии'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Доли родов войск влияют на наступление и оборону. '
              'Перевооружение стоит ${_cost.toStringAsFixed(2)} млрд из '
              '${country.treasury.toStringAsFixed(2)} млрд.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            for (final (code, label) in _branches)
              Row(
                children: [
                  SizedBox(width: 96, child: Text(label)),
                  Expanded(
                    child: Slider(
                      value: _values[code] ?? 0,
                      min: 0,
                      max: 0.8,
                      divisions: 40,
                      label: '${((_values[code] ?? 0) * 100).round()}%',
                      onChanged: (value) {
                        setState(() {
                          _values[code] = value;
                          final total = _values.values.fold<double>(
                            0,
                            (sum, item) => sum + item,
                          );
                          if (total > 0) {
                            for (final (key, _) in _branches) {
                              _values[key] = (_values[key] ?? 0) / total;
                            }
                          }
                        });
                      },
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${((_values[code] ?? 0) * 100).round()}%',
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            if (_message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _message,
                style: TextStyle(
                  color: _message.startsWith('Состав армии обновлён')
                      ? AppColors.positive
                      : AppColors.danger,
                  fontSize: 12,
                ),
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
          onPressed: _apply,
          child: Text('Применить · ${_cost.toStringAsFixed(1)}'),
        ),
      ],
    );
  }
}
