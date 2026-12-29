import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import '../../services/game/game_controller.dart';
import 'country_flag.dart';
import 'format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Короткая текстовая сводка мира для TalkBack.
String gameOverviewAnnouncement(GameController controller) {
  final state = controller.state;
  final country = controller.country;
  final goal = controller.ambitionProgress;
  final wars = state.wars.where((war) => war.involves(country.id)).length;
  final date = state.date;
  return '${country.name}. ${date.day}.${date.month}.${date.year}, '
      'день ${state.day + 1} из ${state.horizonDays}. '
      'Казна ${formatMoney(country.treasury)}. '
      'Стабильность ${country.stability.round()} из 100. '
      'Влияние ${state.influence} из ${controller.maxInfluence}. '
      'Войн с участием страны: $wars. '
      'Цель «${goal.title}» выполнена на ${goal.percent.round()} процентов.';
}

void announceGameOverview(BuildContext context, GameController controller) {
  SemanticsService.sendAnnouncement(
    View.of(context),
    gameOverviewAnnouncement(controller),
    Directionality.of(context),
  );
}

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
      ],
    );
  }
}

class GameStatChip extends StatelessWidget {
  const GameStatChip({
    super.key,
    required this.label,
    required this.value,
    this.compact = false,
  });

  final String label;
  final String value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 4 : 5,
        ),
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
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: compact ? 12 : 13,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              value,
              style: TextStyle(
                fontSize: compact ? 13 : 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Пункт меню «Ещё» в игровой шапке.
class GameTopBarItem {
  const GameTopBarItem({
    required this.label,
    required this.icon,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;
}

/// Единая игровая шапка для карты и экрана страны.
///
/// Оставляет в первом ряду только возврат и меню «Ещё», а ключевые
/// показатели выносит во второй ряд. Так интерфейс не превращается в
/// «лес иконок» и остаётся читаемым на телефоне в ландшафте.
/// Компактная карточка советника на карте.
class GameAdvisorCard extends StatelessWidget {
  const GameAdvisorCard({
    super.key,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    required this.onDismiss,
    this.onOpenAll,
    this.accentColor,
    this.checklist,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback onDismiss;

  /// Открыть полный список рекомендаций советника.
  final VoidCallback? onOpenAll;

  /// Цвет приоритета: критично, внимание или обычный совет.
  final Color? accentColor;
  final String? checklist;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.primary;
    return Semantics(
      container: true,
      label: 'Советник: $title. $body',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.tips_and_updates_outlined, color: accent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onOpenAll != null)
                        IconButton(
                          onPressed: onOpenAll,
                          icon: const Icon(
                            Icons.format_list_bulleted,
                            size: 16,
                          ),
                          tooltip: 'Все советы',
                          constraints: const BoxConstraints.tightFor(
                            width: 44,
                            height: 44,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      IconButton(
                        onPressed: onDismiss,
                        icon: const Icon(Icons.close, size: 16),
                        tooltip: 'Скрыть совет на сегодня',
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                  Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: TextButton.icon(
                          onPressed: onAction,
                          icon: const Icon(Icons.arrow_forward, size: 15),
                          label: Text(
                            actionLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                      if (checklist != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            checklist!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GameTopBar extends StatelessWidget {
  const GameTopBar({
    super.key,
    required this.controller,
    required this.onBack,
    this.subtitle,
    this.menuItems = const [],
    this.onOpenGoal,
    this.compact = false,
  });

  final GameController controller;
  final VoidCallback onBack;
  final String? subtitle;
  final List<GameTopBarItem> menuItems;
  final VoidCallback? onOpenGoal;

  /// Компактная шапка для карты: меньше высоты и полупрозрачный фон.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final country = controller.country;
    final dateLabel = subtitle ?? 'День ${controller.state.day + 1}';
    final goal = controller.ambitionProgress;
    if (compact) {
      return _buildCompact(context, dateLabel);
    }
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.surface,
            AppColors.surface.withValues(alpha: 0.96),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Назад',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                  CountryFlag(countryId: country.id, width: 32, height: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          country.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          dateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.72),
                            fontSize: 12,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (menuItems.isNotEmpty) _buildMenu(),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  GameStatChip(
                    label: 'Казна',
                    value: formatMoney(country.treasury),
                    compact: true,
                  ),
                  GameStatChip(
                    label: 'Стабильность',
                    value: country.stability.toStringAsFixed(0),
                    compact: true,
                  ),
                  GameStatChip(
                    label: 'Влияние',
                    value:
                        '${controller.state.influence}/${controller.maxInfluence}',
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Semantics(
                button: true,
                label:
                    'Цель: ${goal.title}. '
                    'Выполнено ${goal.percent.round()} процентов. '
                    'Открыть подробности.',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onOpenGoal,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.flag_outlined,
                                size: 14,
                                color: goal.complete
                                    ? AppColors.positive
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Цель: ${goal.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.text.withValues(
                                      alpha: 0.7,
                                    ),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${goal.percent.round()}%',
                                style: TextStyle(
                                  color: goal.complete
                                      ? AppColors.positive
                                      : AppColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (goal.percent / 100).clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: AppColors.border,
                              color: goal.complete
                                  ? AppColors.positive
                                  : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context, String dateLabel) {
    final country = controller.country;
    final goal = controller.ambitionProgress;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.surfaceAlt.withValues(alpha: 0.92),
            AppColors.surfaceAlt.withValues(alpha: 0.84),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: AppColors.text.withValues(alpha: 0.10),
            width: 0.8,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 6, 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Назад',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                  CountryFlag(countryId: country.id, width: 30, height: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          country.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                          ),
                        ),
                        Text(
                          '$dateLabel · ${formatMoney(country.treasury)} · '
                          'стаб. ${country.stability.toStringAsFixed(0)} · '
                          'влияние ${controller.state.influence}/${controller.maxInfluence}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.74),
                            fontSize: 12,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Цель: ${goal.title}',
                    child: Semantics(
                      button: true,
                      label:
                          'Цель: ${goal.title}. '
                          'Выполнено ${goal.percent.round()} процентов.',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onOpenGoal,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (goal.complete
                                          ? AppColors.positive
                                          : AppColors.primary)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.flag_outlined,
                                  size: 13,
                                  color: goal.complete
                                      ? AppColors.positive
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${goal.percent.round()}%',
                                  style: TextStyle(
                                    color: goal.complete
                                        ? AppColors.positive
                                        : AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (menuItems.isNotEmpty) _buildMenu(),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (goal.percent / 100).clamp(0.0, 1.0),
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  color: goal.complete ? AppColors.positive : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenu() {
    return PopupMenuButton<int>(
      tooltip: 'Ещё',
      padding: EdgeInsets.zero,
      onSelected: (index) => menuItems[index].onSelected(),
      itemBuilder: (context) => [
        for (var index = 0; index < menuItems.length; index++)
          PopupMenuItem<int>(
            value: index,
            child: Row(
              children: [
                Icon(
                  menuItems[index].icon,
                  size: 20,
                  color: AppColors.text.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    menuItems[index].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.more_vert),
          if (controller.hasUnsavedChanges)
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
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
    final enabled = onPressed != null;
    if (label == null) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: IconButton.filledTonal(
          onPressed: onPressed,
          icon: Icon(icon),
          tooltip: tooltip,
        ),
      );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label!),
      ),
    );
  }
}
