import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import 'format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Единый набор ключевых показателей страны для карты и экрана экономики.
class GameStatChips extends StatelessWidget {
  const GameStatChips({
    super.key,
    required this.controller,
    this.includeInfluence = true,
  });

  final GameController controller;
  final bool includeInfluence;

  @override
  Widget build(BuildContext context) {
    final country = controller.country;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        GameStatChip(label: 'ВВП', value: formatMoney(country.gdp)),
        GameStatChip(label: 'Казна', value: formatMoney(country.treasury)),
        GameStatChip(
          label: 'Стабильность',
          value: country.stability.toStringAsFixed(0),
        ),
        GameStatChip(
          label: 'Армия / резерв',
          value:
              '${formatNumber(country.army, digits: 0)} / '
              '${formatNumber(controller.armyReserve, digits: 0)}',
        ),
        if (includeInfluence)
          GameStatChip(
            label: 'Влияние',
            value: '${controller.state.influence}/${controller.maxInfluence}',
          ),
        if (controller.hasUnsavedChanges)
          const GameStatChip(label: 'Сохранение', value: 'не сохранено'),
      ],
    );
  }
}

class GameStatChip extends StatelessWidget {
  const GameStatChip({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.text.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.62),
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Единая кнопка действия с обязательной подписью-подсказкой.
class GameActionButton extends StatelessWidget {
  const GameActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.label,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (label == null) {
      return IconButton.filledTonal(
        onPressed: onPressed,
        icon: Icon(icon),
        tooltip: tooltip,
      );
    }
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label!),
    );
  }
}
