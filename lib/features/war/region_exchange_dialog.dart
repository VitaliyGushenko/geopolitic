import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import 'territory_trade_map.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showRegionExchangeDialog(
  BuildContext context,
  GameController controller,
  sim.War war,
) async {
  final regions = controller.exchangeableRegions(war.id);
  final own = controller.exchangeableOwnRegions(war.id);
  if (regions.isEmpty && own.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Нет доступных регионов для торга')),
    );
    return;
  }

  final selection = await showTerritoryTradeMap(
    context,
    controller: controller,
    warId: war.id,
  );
  if (selection == null || !context.mounted) return;
  if (selection.demand.isEmpty && selection.give.isEmpty) return;
  final outcome = controller.proposePeaceExchange(
    war.id,
    demandRegionIds: selection.demand,
    giveRegionIds: selection.give,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(outcome.message)));
}

Future<List<String>?> pickRegionsForExchange(
  BuildContext context,
  List<sim.RegionState> regions, {
  String title = 'Обмен регионами',
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (context) => _RegionExchangeDialog(regions: regions, title: title),
  );
}

class _RegionExchangeDialog extends StatefulWidget {
  const _RegionExchangeDialog({
    required this.regions,
    this.title = 'Обмен регионами',
  });

  final List<sim.RegionState> regions;
  final String title;

  @override
  State<_RegionExchangeDialog> createState() => _RegionExchangeDialogState();
}

class RegionExchangeSelection {
  const RegionExchangeSelection({required this.demand, required this.give});

  final List<String> demand;
  final List<String> give;
}

Future<RegionExchangeSelection?> pickRegionExchange(
  BuildContext context, {
  required List<sim.RegionState> demandRegions,
  required List<sim.RegionState> giveRegions,
}) {
  return showDialog<RegionExchangeSelection>(
    context: context,
    builder: (context) => _BilateralExchangeDialog(
      demandRegions: demandRegions,
      giveRegions: giveRegions,
    ),
  );
}

class _BilateralExchangeDialog extends StatefulWidget {
  const _BilateralExchangeDialog({
    required this.demandRegions,
    required this.giveRegions,
  });

  final List<sim.RegionState> demandRegions;
  final List<sim.RegionState> giveRegions;

  @override
  State<_BilateralExchangeDialog> createState() =>
      _BilateralExchangeDialogState();
}

class _BilateralExchangeDialogState extends State<_BilateralExchangeDialog> {
  final Set<String> _demand = {};
  final Set<String> _give = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Обмен регионами'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Выберите, что получить от противника и что уступить ему. '
              'Чем выгоднее обмен для противника, тем выше шанс согласия.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 11,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ExchangeColumn(
                      title: 'Получить',
                      regions: widget.demandRegions,
                      selected: _demand,
                      onToggle: (id, value) => setState(() {
                        if (value) {
                          _demand.add(id);
                        } else {
                          _demand.remove(id);
                        }
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ExchangeColumn(
                      title: 'Уступить',
                      regions: widget.giveRegions,
                      selected: _give,
                      onToggle: (id, value) => setState(() {
                        if (value) {
                          _give.add(id);
                        } else {
                          _give.remove(id);
                        }
                      }),
                    ),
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
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _demand.isEmpty && _give.isEmpty
              ? null
              : () => Navigator.of(context).pop(
                  RegionExchangeSelection(
                    demand: _demand.toList(growable: false),
                    give: _give.toList(growable: false),
                  ),
                ),
          child: Text('Предложить (${_demand.length} / ${_give.length})'),
        ),
      ],
    );
  }
}

class _ExchangeColumn extends StatelessWidget {
  const _ExchangeColumn({
    required this.title,
    required this.regions,
    required this.selected,
    required this.onToggle,
  });

  final String title;
  final List<sim.RegionState> regions;
  final Set<String> selected;
  final void Function(String id, bool value) onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: regions.isEmpty
              ? Text(
                  'Нет доступных регионов',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.4),
                    fontSize: 11,
                  ),
                )
              : ListView.builder(
                  itemCount: regions.length,
                  itemBuilder: (context, index) {
                    final region = regions[index];
                    return CheckboxListTile(
                      value: selected.contains(region.id),
                      onChanged: (value) => onToggle(region.id, value == true),
                      title: Text(
                        region.name,
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(
                        '${region.gdp.toStringAsFixed(1)} млрд',
                        style: const TextStyle(fontSize: 11),
                      ),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _RegionExchangeDialogState extends State<_RegionExchangeDialog> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Выберите занятые регионы противника, которые должны отойти '
              'вам по мирному договору.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 11,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: widget.regions.length,
                itemBuilder: (context, index) {
                  final region = widget.regions[index];
                  final checked = _selected.contains(region.id);
                  return CheckboxListTile(
                    value: checked,
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _selected.add(region.id);
                      } else {
                        _selected.remove(region.id);
                      }
                    }),
                    title: Text(region.name),
                    subtitle: Text(
                      '${region.gdp.toStringAsFixed(1)} млрд · '
                      'недовольство ${region.unrest.toStringAsFixed(0)}%',
                    ),
                    dense: true,
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.of(context).pop(_selected.toList()),
          child: Text('Потребовать (${_selected.length})'),
        ),
      ],
    );
  }
}
