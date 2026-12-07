import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

import 'package:geopolitica/features/common/app_colors.dart';

class StrategicAttackDialog extends StatefulWidget {
  const StrategicAttackDialog({
    super.key,
    required this.controller,
    required this.war,
    required this.mode,
  });

  final GameController controller;
  final sim.War war;
  final sim.StrategicAttackMode mode;

  @override
  State<StrategicAttackDialog> createState() => _StrategicAttackDialogState();
}

class _StrategicAttackDialogState extends State<StrategicAttackDialog> {
  String? _targetId;
  double _troops = 0;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final targets = _targets;
    if (targets.isNotEmpty) {
      _targetId = targets.first.region.id;
      _troops = _defaultTroops(targets.first);
    }
  }

  List<sim.StrategicTarget> get _targets =>
      controller.strategicTargets(widget.war.id, widget.mode);

  sim.StrategicTarget? _targetById(String? id) {
    if (id == null) return null;
    for (final target in _targets) {
      if (target.region.id == id) return target;
    }
    return null;
  }

  double _defaultTroops(sim.StrategicTarget target) {
    final estimate = controller.strategicAttackEstimate(
      widget.war.id,
      target.region.id,
      controller.armyReserve,
      mode: widget.mode,
    );
    final max = estimate.maxTroops;
    if (max <= 0) return 0;
    final suggested = controller.country.army * 0.15;
    return suggested.clamp(1.0, max);
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final selected = _targetById(_targetId);
    final estimate = selected == null
        ? null
        : controller.strategicAttackEstimate(
            widget.war.id,
            selected.region.id,
            _troops,
            mode: widget.mode,
          );
    final maxTroops = estimate?.maxTroops ?? 0;

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      title: Text(widget.mode.label),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (targets.isEmpty)
              const Text('Нет доступных целей.')
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _targetId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Цель',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final target in targets)
                    DropdownMenuItem(
                      value: target.region.id,
                      child: Text(
                        '${target.region.name} · '
                        '${controller.state.countries[target.region.controllerId]?.name ?? target.region.controllerId}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  final target = _targetById(value);
                  if (target == null) return;
                  setState(() {
                    _targetId = value;
                    _troops = _defaultTroops(target);
                  });
                },
              ),
              if (selected != null && estimate != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Резерв: ${controller.armyReserve.toStringAsFixed(1)} тыс. · '
                  'гарнизон цели: ${selected.region.troops.toStringAsFixed(1)} тыс.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.55),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Войск: ${_troops.toStringAsFixed(1)} из '
                  '${maxTroops.toStringAsFixed(1)} тыс.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: _troops.clamp(0, maxTroops),
                  min: 0,
                  max: maxTroops <= 0 ? 1 : maxTroops,
                  divisions: maxTroops <= 1 ? null : 20,
                  label: '${_troops.toStringAsFixed(1)} тыс.',
                  onChanged: maxTroops <= 0
                      ? null
                      : (value) => setState(() => _troops = value),
                ),
                Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Шанс: ${estimate.winChance}%',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Стоимость: ${estimate.cost.toStringAsFixed(2)} млрд',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Потери: ~${estimate.attackerLossEstimate.toStringAsFixed(1)} / '
                      '~${estimate.defenderLossEstimate.toStringAsFixed(1)} тыс.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (widget.mode == sim.StrategicAttackMode.naval)
                      Text(
                        'В пути: ${estimate.travelDays} дн.',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
                if (estimate.reason != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    estimate.reason!,
                    style: const TextStyle(
                      color: Color(0xFFC0392B),
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  widget.mode == sim.StrategicAttackMode.naval
                      ? 'Морская высадка не требует общей границы. При успехе '
                            'регион становится плацдармом для дальнейших атак.'
                      : 'Экспедиция использует территорию военного союзника '
                            'как плацдарм и не требует вашей общей границы.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.4),
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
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
          onPressed: estimate?.canAttack == true
              ? () => Navigator.of(context).pop(
                  controller.strategicAttack(
                    widget.war.id,
                    selected!.region.id,
                    _troops,
                    mode: widget.mode,
                  ),
                )
              : null,
          child: Text(
            widget.mode == sim.StrategicAttackMode.naval
                ? 'Отправить конвой'
                : 'Начать операцию',
          ),
        ),
      ],
    );
  }
}
