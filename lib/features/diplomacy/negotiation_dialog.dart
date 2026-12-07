import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';

/// Мини-конструктор сделки: договор + пакет помощи.
///
/// Игрок видит, из чего собрана сделка, шанс и причины решения страны,
/// а не просто нажимает одну кнопку.
Future<sim.DiplomacyOutcome?> showNegotiationDialog(
  BuildContext context, {
  required GameController controller,
  required String countryId,
}) {
  return showDialog<sim.DiplomacyOutcome>(
    context: context,
    builder: (context) =>
        _NegotiationDialog(controller: controller, countryId: countryId),
  );
}

class _NegotiationDialog extends StatefulWidget {
  const _NegotiationDialog({required this.controller, required this.countryId});

  final GameController controller;
  final String countryId;

  @override
  State<_NegotiationDialog> createState() => _NegotiationDialogState();
}

class _NegotiationDialogState extends State<_NegotiationDialog> {
  sim.TreatyType _type = sim.TreatyType.tradeAgreement;
  bool _includingAid = true;
  bool _liftSanctions = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final country = controller.state.countries[widget.countryId];
    final name = country?.name ?? widget.countryId;
    final chance = controller.treatyChance(widget.countryId, _type);
    final decision = controller.treatyDecisionWith(widget.countryId, _type);
    final canAfford =
        controller.country.treasury >= controller.country.gdp * 0.0005;
    return AlertDialog(
      title: Row(
        children: [
          CountryFlag(countryId: widget.countryId, width: 28, height: 18),
          const SizedBox(width: 10),
          Expanded(child: Text('Сделка с $name')),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Пункты сделки',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final type in sim.TreatyType.values)
                    ChoiceChip(
                      label: Text(type.label),
                      selected: _type == type,
                      onSelected: (_) => setState(() => _type = type),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _includingAid,
                onChanged: (value) => setState(() => _includingAid = value),
                title: const Text('Пакет помощи'),
                subtitle: const Text(
                  'Небольшая помощь из казны повышает отношения и шанс сделки.',
                ),
              ),
              if (controller.hasSanctionsOn(widget.countryId))
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _liftSanctions,
                  onChanged: (value) =>
                      setState(() => _liftSanctions = value),
                  title: const Text('Снять санкции'),
                  subtitle: const Text(
                    'Включить отмену ваших санкций в пакетное предложение.',
                  ),
                ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Шанс: $chance% · порог ${decision.threshold} · '
                      'оценка ${decision.score}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final factor in decision.factors.take(5))
                      Text(
                        '${factor.weight >= 0 ? '+' : ''}${factor.weight} · '
                        '${factor.label}',
                        style: TextStyle(
                          color: factor.weight >= 0
                              ? const Color(0xFF1E8E5A)
                              : const Color(0xFFC0392B),
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ),
              if (controller.influence < _type.influenceCost)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Не хватает влияния: нужно ${_type.influenceCost}.',
                    style: const TextStyle(
                      color: Color(0xFFC0392B),
                      fontSize: 11,
                    ),
                  ),
                ),
              if (_includingAid && !canAfford)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'В казне мало средств для пакета помощи.',
                    style: TextStyle(color: Color(0xFFC0392B), fontSize: 11),
                  ),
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
          onPressed: controller.influence < _type.influenceCost
              ? null
              : () {
                  final outcome = _includingAid || _liftSanctions
                      ? controller.proposeTreatyPackage(
                          widget.countryId,
                          _type,
                          liftSanctions: _liftSanctions,
                        )
                      : controller.proposeTreaty(widget.countryId, _type);
                  Navigator.of(context).pop(outcome);
                },
          child: Text(_includingAid ? 'Предложить пакет' : 'Предложить'),
        ),
      ],
    );
  }
}
