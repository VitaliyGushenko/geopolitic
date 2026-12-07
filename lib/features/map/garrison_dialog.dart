import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

enum GarrisonMode {
  replenish('Пополнить'),
  withdraw('Забрать');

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
    builder: (context) =>
        _GarrisonDialog(controller: controller, regionId: regionId),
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
    final staging = widget.controller.stagingRegionId;
    final isStaging = staging == widget.regionId;
    final marchDays = staging.isEmpty || isStaging
        ? 0
        : widget.controller.marchDaysBetween(
            _mode == GarrisonMode.replenish ? staging : widget.regionId,
            _mode == GarrisonMode.replenish ? widget.regionId : staging,
          );
    final maxAmount =
        (_mode == GarrisonMode.replenish
                ? math.min(reserve, movement)
                : math.min(region.troops, movement))
            .toDouble();
    final safeAmount = _amount.clamp(0.0, math.max(0.0, maxAmount)).toDouble();
    final after = _mode == GarrisonMode.replenish
        ? region.troops + safeAmount
        : region.troops - safeAmount;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      title: Row(
        children: [
          const Expanded(child: Text('Гарнизон')),
          Text(
            region.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<GarrisonMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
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
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Info(
                    label: 'Сейчас',
                    value: '${_num(region.troops)} тыс.',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Info(label: 'Резерв', value: '${_num(reserve)} тыс.'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Info(label: 'Лимит', value: '${_num(movement)} тыс.'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Info(
                    label: isStaging ? 'После' : 'После прибытия',
                    value: '${_num(after)} тыс.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (staging.isEmpty)
              const Text(
                'Нет своего региона для сбора резерва.',
                style: TextStyle(color: Color(0xFFC0392B), fontSize: 12),
              )
            else if (isStaging)
              Text(
                'Резерв находится здесь — изменение мгновенное.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              )
            else
              Text(
                _mode == GarrisonMode.replenish
                    ? 'Колонна пойдёт из '
                          '${widget.controller.regionName(staging)} · '
                          '$marchDays дн.'
                    : 'Колонна вернётся в резерв через '
                          '${widget.controller.regionName(staging)} · '
                          '$marchDays дн.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
            if (maxAmount <= 0)
              Text(
                _mode == GarrisonMode.replenish
                    ? 'Нет доступного резерва или лимита перемещения.'
                    : 'В гарнизоне нет войск для вывода.',
                style: const TextStyle(color: Color(0xFFC0392B), fontSize: 12),
              )
            else ...[
              SizedBox(
                height: 36,
                child: Slider(
                  value: safeAmount,
                  min: 0,
                  max: maxAmount,
                  divisions: 20,
                  label: '${_num(safeAmount)} тыс.',
                  onChanged: (value) => setState(() => _amount = value),
                ),
              ),
              Row(
                children: [
                  for (final share in const [0.25, 0.5, 1.0]) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            setState(() => _amount = maxAmount * share),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text('${(share * 100).round()}%'),
                      ),
                    ),
                    if (share != 1.0) const SizedBox(width: 8),
                  ],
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
          child: Text(isStaging ? 'Применить' : 'Отправить'),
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.45),
            fontSize: 10,
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

String _num(double value) => formatNumber(value, digits: 1);
