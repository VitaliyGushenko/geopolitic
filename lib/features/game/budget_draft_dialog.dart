import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showBudgetDraftDialog(
  BuildContext context,
  GameController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => _BudgetDraftDialog(controller: controller),
  );
}

class _BudgetDraftDialog extends StatefulWidget {
  const _BudgetDraftDialog({required this.controller});

  final GameController controller;

  @override
  State<_BudgetDraftDialog> createState() => _BudgetDraftDialogState();
}

class _BudgetDraftDialogState extends State<_BudgetDraftDialog> {
  late double _tax;
  late double _military;
  late double _social;
  late double _intel;
  late double _infra;
  late double _research;

  @override
  void initState() {
    super.initState();
    final country = widget.controller.country;
    _tax = country.taxRate;
    _military = country.militaryShare;
    _social = country.socialShare;
    _intel = country.intelShare;
    _infra = country.infraShare;
    _research = country.researchShare;
  }

  sim.CountryState get _draft => widget.controller.country.copyWith(
    taxRate: _tax,
    militaryShare: _military,
    socialShare: _social,
    intelShare: _intel,
    infraShare: _infra,
    researchShare: _research,
  );

  @override
  Widget build(BuildContext context) {
    final impact = widget.controller.budgetImpactOf(_draft);
    final reactions = widget.controller.factionReactionOf(_draft);
    final angry = reactions.where((reaction) => reaction.delta < -4).toList();
    return AlertDialog(
      title: const Text('Черновик бюджета'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Изменения не применяются, пока вы не нажмёте «Применить».',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 10),
              _Slider(
                label: 'Налоги',
                value: _tax,
                min: 0.15,
                max: 0.45,
                divisions: 30,
                format: _pct,
                onChanged: (value) => setState(() => _tax = value),
              ),
              _Slider(
                label: 'Армия',
                value: _military,
                min: 0.01,
                max: 0.10,
                divisions: 18,
                format: _pct,
                onChanged: (value) => setState(() => _military = value),
              ),
              _Slider(
                label: 'Социальная сфера',
                value: _social,
                min: 0.05,
                max: 0.25,
                divisions: 40,
                format: _pct,
                onChanged: (value) => setState(() => _social = value),
              ),
              _Slider(
                label: 'Разведка',
                value: _intel,
                min: 0.002,
                max: 0.02,
                divisions: 18,
                format: _pct,
                onChanged: (value) => setState(() => _intel = value),
              ),
              _Slider(
                label: 'Инфраструктура',
                value: _infra,
                min: 0.01,
                max: 0.08,
                divisions: 14,
                format: _pct,
                onChanged: (value) => setState(() => _infra = value),
              ),
              _Slider(
                label: 'Наука',
                value: _research,
                min: 0.002,
                max: 0.03,
                divisions: 28,
                format: _pct,
                onChanged: (value) => setState(() => _research = value),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Δ доходы ${_signedMoney(impact.revenueDelta)} · '
                  'Δ расходы ${_signedMoney(impact.spendingDelta)} · '
                  'Δ баланс ${_signedMoney(impact.balanceDelta)}\n'
                  'Δ рост ВВП ${(impact.growthDelta * 100).toStringAsFixed(1)} п.п. в год',
                  style: const TextStyle(fontSize: 12, height: 1.4),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Реакция фракций',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final reaction in reactions)
                    Text(
                      '${reaction.name}: '
                      '${reaction.delta > 0 ? '+' : ''}'
                      '${reaction.delta.toStringAsFixed(1)}',
                      style: TextStyle(
                        color: reaction.delta < -4
                            ? AppColors.danger
                            : reaction.delta > 4
                            ? AppColors.positive
                            : AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              if (angry.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Резкое недовольство элит: '
                  '${angry.map((r) => r.name).join(', ')}. '
                  'Это повышает риск кризиса и переворота.',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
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
          onPressed: () {
            widget.controller.setTaxRate(_tax);
            widget.controller.setMilitaryShare(_military);
            widget.controller.setSocialShare(_social);
            widget.controller.setIntelShare(_intel);
            widget.controller.setInfraShare(_infra);
            widget.controller.setResearchShare(_research);
            Navigator.of(context).pop();
          },
          child: const Text('Применить'),
        ),
      ],
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.format,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double value) format;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 130,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: format(value),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 54,
          child: Text(
            format(value),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

String _pct(double value) => '${(value * 100).toStringAsFixed(1)}%';

String _signedMoney(double value) {
  if (value.abs() < 0.000001) return '0';
  return '${value > 0 ? '+' : ''}${formatMoney(value)}';
}
