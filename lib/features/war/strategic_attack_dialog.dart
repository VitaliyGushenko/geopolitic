import 'dart:math' as math;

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
  String? _fatalError;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    try {
      final targets = _targets;
      if (targets.isNotEmpty) {
        _targetId = targets.first.region.id;
        _troops = _defaultTroops(targets.first);
      }
    } catch (error) {
      _fatalError = _describeError(error);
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

  bool _chanceKnown(sim.RegionState region) {
    final defenderId = region.controllerId.isEmpty
        ? region.ownerId
        : region.controllerId;
    return defenderId == controller.state.playerCountryId ||
        controller.isIntelRevealed(defenderId);
  }

  double _defaultTroops(sim.StrategicTarget target) {
    final estimate = controller.strategicAttackEstimate(
      widget.war.id,
      target.region.id,
      controller.armyReserve,
      mode: widget.mode,
    );
    final max = estimate.maxTroops;
    if (!max.isFinite || max <= 0) return 0;
    // Морская высадка — это десантная операция, а не переброска патруля.
    // По умолчанию предлагаем весь доступный резерв: игрок может уменьшить.
    if (widget.mode == sim.StrategicAttackMode.naval) return max;
    final suggested = controller.country.army * 0.15;
    if (!suggested.isFinite) return 0;
    // Если резерв меньше 1 тыс., нижняя граница 1.0 окажется выше верхней
    // и clamp бросит ArgumentError. Для малого резерва берём весь резерв.
    final lower = math.min(1.0, max);
    return suggested.clamp(lower, max).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (_fatalError != null) return _errorDialog(_fatalError!);
    try {
      return _buildDialog(context);
    } catch (error) {
      return _errorDialog(_describeError(error));
    }
  }

  Widget _buildDialog(BuildContext context) {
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
    final rawMax = estimate?.maxTroops ?? 0.0;
    final maxTroops = rawMax.isFinite ? math.max(0.0, rawMax) : 0.0;
    final safeTroops = _troops.isFinite ? _troops : 0.0;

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
              const Text(
                'Цель',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: math.min(176, targets.length * 58).toDouble(),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: targets.length,
                  itemBuilder: (context, index) {
                    final target = targets[index];
                    final active = target.region.id == _targetId;
                    final country =
                        controller.state.countries[target.region.controllerId];
                    return ListTile(
                      dense: true,
                      selected: active,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        active
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 18,
                      ),
                      title: Text(
                        target.region.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(
                        '${country?.name ?? target.region.controllerId} · '
                        'гарнизон ${_num(target.region.troops)} тыс.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => setState(() {
                        _targetId = target.region.id;
                        _troops = _defaultTroops(target);
                      }),
                    );
                  },
                ),
              ),
              if (selected != null && estimate != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Резерв: ${_num(controller.armyReserve)} тыс. · '
                  'гарнизон цели: ${_num(selected.region.troops)} тыс.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Войск: ${_num(safeTroops)} из ${_num(maxTroops)} тыс.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: safeTroops.clamp(0, maxTroops).toDouble(),
                  min: 0,
                  max: maxTroops <= 0 ? 1 : maxTroops,
                  divisions: maxTroops <= 1 ? null : 20,
                  label: '${_num(safeTroops)} тыс.',
                  onChanged: maxTroops <= 0
                      ? null
                      : (value) => setState(() => _troops = value),
                ),
                Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Text(
                      _chanceKnown(selected.region)
                          ? 'Шанс: ${estimate.winChance}%'
                          : 'Шанс: скрыт — проведите разведку',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Стоимость: ${_num(estimate.cost, digits: 2)} млрд',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      'Потери: ~${_num(estimate.attackerLossEstimate)} / '
                      '~${_num(estimate.defenderLossEstimate)} тыс.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (widget.mode == sim.StrategicAttackMode.naval)
                      Text(
                        'В пути: ${estimate.travelDays} дн.',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
                if (estimate.winChance < 50) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Низкий шанс: для десанта нужно значительное '
                    'превосходство и больше войск.',
                    style: TextStyle(color: AppColors.danger, fontSize: 11),
                  ),
                ],
                if (estimate.reason != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    estimate.reason!,
                    style: TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  widget.mode == sim.StrategicAttackMode.naval
                      ? 'Морская высадка не требует общей границы. При успехе '
                            'регион становится плацдармом для дальнейших атак. '
                            'По умолчанию выбран весь доступный резерв.'
                      : 'Экспедиция использует территорию военного союзника '
                            'как плацдарм и не требует вашей общей границы.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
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
          onPressed: estimate?.canAttack == true && selected != null
              ? () => Navigator.of(context).pop(
                  controller.strategicAttack(
                    widget.war.id,
                    selected.region.id,
                    safeTroops,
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

  Widget _errorDialog(String message) {
    return AlertDialog(
      title: const Text('Ошибка высадки'),
      content: SingleChildScrollView(
        child: Text(
          message,
          style: const TextStyle(fontSize: 12, height: 1.35),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }

  String _describeError(Object error) => error.toString();

  String _num(double? value, {int digits = 1}) {
    if (value == null || !value.isFinite) return '—';
    return value.toStringAsFixed(digits);
  }
}
