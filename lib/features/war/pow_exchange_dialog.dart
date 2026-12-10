import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showPowExchangeDialog(
  BuildContext context,
  GameController controller,
  sim.War war,
) async {
  final ourPows = controller.powsHeldByEnemy(war.id);
  final theirPows = controller.powsHeldByPlayer(war.id);
  if (ourPows <= 0.001 && theirPows <= 0.001) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Пленных для обмена нет')));
    return;
  }

  final selection = await showDialog<(double, double)>(
    context: context,
    builder: (context) => _PowExchangeDialog(
      ourPows: ourPows,
      theirPows: theirPows,
      chanceFor: (take, give) => sim.powExchangeChance(
        controller.state,
        war,
        takeFromEnemy: take,
        giveToEnemy: give,
      ),
    ),
  );
  if (selection == null || !context.mounted) return;

  final outcome = controller.proposePowExchange(
    war.id,
    takeFromEnemy: selection.$1,
    giveToEnemy: selection.$2,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(outcome.message)));
}

Future<void> showPeacetimePowExchangeDialog(
  BuildContext context,
  GameController controller,
  String otherId,
) async {
  final country = controller.state.countries[otherId];
  if (country == null) return;
  final ourPows = controller.powsHeldByCountry(otherId);
  final theirPows = controller.powsHeldByPlayerFrom(otherId);
  if (ourPows <= 0.001 && theirPows <= 0.001) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Пленных для обмена нет')));
    return;
  }

  final selection = await showDialog<(double, double)>(
    context: context,
    builder: (context) => _PowExchangeDialog(
      ourPows: ourPows,
      theirPows: theirPows,
      counterpartLabel: country.name,
      chanceFor: (take, give) => controller.peacetimePowExchangeChanceFor(
        otherId,
        takeFromOther: take,
        giveToOther: give,
      ),
    ),
  );
  if (selection == null || !context.mounted) return;

  final outcome = controller.proposePeacetimePowExchange(
    otherId,
    takeFromOther: selection.$1,
    giveToOther: selection.$2,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(outcome.message)));
}

class _PowExchangeDialog extends StatefulWidget {
  const _PowExchangeDialog({
    required this.ourPows,
    required this.theirPows,
    required this.chanceFor,
    this.counterpartLabel = 'противник',
  });

  final double ourPows;
  final double theirPows;
  final int Function(double take, double give) chanceFor;
  final String counterpartLabel;

  @override
  State<_PowExchangeDialog> createState() => _PowExchangeDialogState();
}

class _PowExchangeDialogState extends State<_PowExchangeDialog> {
  late double _take = math.min(widget.ourPows, widget.theirPows);
  late double _give = math.min(widget.ourPows, widget.theirPows);

  @override
  Widget build(BuildContext context) {
    final chance = widget.chanceFor(_take, _give);
    return AlertDialog(
      title: const Text('Обмен пленными'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Наши у них: ${_num(widget.ourPows)} тыс.\n'
                'Их у нас: ${_num(widget.theirPows)} тыс.',
                style: const TextStyle(height: 1.35),
              ),
              const SizedBox(height: 12),
              _slider(
                label: 'Вернуть наших',
                value: _take,
                max: widget.ourPows,
                onChanged: (value) => setState(() => _take = value),
              ),
              _slider(
                label: 'Отдать их',
                value: _give,
                max: widget.theirPows,
                onChanged: (value) => setState(() => _give = value),
              ),
              const SizedBox(height: 4),
              Text(
                'Шанс согласия: $chance%',
                style: TextStyle(
                  color: chance >= 50
                      ? const Color(0xFF1E8E5A)
                      : const Color(0xFFC0392B),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.counterpartLabel} ценит своих пленных выше: '
                'чтобы получить больше своих, придётся отдать больше чужих.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.5),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    onPressed: _setOneToOne,
                    child: const Text('1:1'),
                  ),
                  OutlinedButton(
                    onPressed: _setAllForAll,
                    child: const Text('Все на всех'),
                  ),
                  OutlinedButton(
                    onPressed: _setOnlyOurs,
                    child: const Text('Только наших'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _take <= 0.001 && _give <= 0.001
              ? null
              : () => Navigator.of(context).pop((_take, _give)),
          child: const Text('Предложить обмен'),
        ),
      ],
    );
  }

  void _setOneToOne() {
    final amount = math.min(widget.ourPows, widget.theirPows);
    setState(() {
      _take = amount;
      _give = amount;
    });
  }

  void _setAllForAll() {
    setState(() {
      _take = widget.ourPows;
      _give = widget.theirPows;
    });
  }

  void _setOnlyOurs() {
    final amount = math.min(widget.ourPows, widget.theirPows);
    setState(() {
      _take = amount;
      _give = 0;
    });
  }

  Widget _slider({
    required String label,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    final safeMax = math.max(max, 0.1);
    final safeValue = value.clamp(0.0, safeMax);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
            Text(
              '${_num(safeValue)} / ${_num(max)} тыс.',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        Slider(
          value: safeValue,
          min: 0,
          max: safeMax,
          onChanged: max <= 0.001 ? null : onChanged,
        ),
      ],
    );
  }
}

String _num(double value) => value.toStringAsFixed(1).replaceAll('.', ',');
