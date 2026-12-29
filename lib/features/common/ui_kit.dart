import 'package:material_ui/material_ui.dart';

import '../../services/settings/app_settings.dart';
import 'app_colors.dart';

/// Единые отступы интерфейса. Держим их короткими: экран игры должен
/// помещать максимум информации без длинных пустых промежутков.
class UiSpacing {
  const UiSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

/// Описание вкладки для [SegmentedTabs].
class UiTab {
  const UiTab(this.label, {this.icon});

  final String label;
  final IconData? icon;
}

/// Компактные вкладки в одном стиле для шторок и панелей.
///
/// Горизонтальный вариант — для верхней строки, вертикальный — для боковой
/// навигации. В отличие от Material TabBar не растягивает контент и не
/// оставляет больших полей.
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.vertical = false,
    this.dense = false,
  });

  final List<UiTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool vertical;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < tabs.length; index++) ...[
            _tab(index, vertical: true),
            if (index != tabs.length - 1) const SizedBox(height: 3),
          ],
        ],
      );
    }
    return Container(
      padding: EdgeInsets.all(dense ? 2 : 3),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < tabs.length; index++)
            Expanded(child: _tab(index, vertical: false)),
        ],
      ),
    );
  }

  Widget _tab(int index, {required bool vertical}) {
    final tab = tabs[index];
    final selected = index == selectedIndex;
    final color = selected
        ? AppColors.primary
        : AppColors.text.withValues(alpha: 0.65);
    final content = vertical
        ? Row(
            children: [
              if (tab.icon != null) ...[
                Icon(tab.icon, size: 16, color: color),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          )
        : tab.icon == null
        ? Text(
            tab.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: dense ? 11 : 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(tab.icon, size: 16, color: color),
              const SizedBox(height: 2),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          );

    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: InkWell(
        onTap: () => onSelected(index),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: AppSettings.instance.reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: vertical ? 10 : 4,
            vertical: vertical ? 8 : (dense ? 5 : 6),
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// Единый компактный заголовок секции.
class UiSectionTitle extends StatelessWidget {
  const UiSectionTitle(
    this.text, {
    super.key,
    this.icon,
    this.trailing,
    this.overflow,
  });

  final String text;
  final IconData? icon;
  final Widget? trailing;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: AppColors.text.withValues(alpha: 0.45)),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: overflow ?? TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.65),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.35,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Компактная карточка-блок без больших внутренних отступов.
class UiCard extends StatelessWidget {
  const UiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.margin = EdgeInsets.zero,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
      ),
      child: child,
    );
    if (onTap == null) {
      return Padding(padding: margin, child: content);
    }
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: content,
        ),
      ),
    );
  }
}

/// Компактный показатель: подпись сверху, значение снизу.
class UiMetric extends StatelessWidget {
  const UiMetric({
    super.key,
    required this.label,
    required this.value,
    this.danger = false,
    this.accent = false,
    this.width = 116,
    this.tip,
  });

  final String label;
  final String value;
  final bool danger;
  final bool accent;
  final double width;

  /// Пояснение к показателю — показывается по нажатию на «?».
  final String? tip;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? AppColors.danger
        : accent
        ? AppColors.primary
        : AppColors.text;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.74),
                    fontSize: 12,
                  ),
                ),
              ),
              if (tip != null)
                Tooltip(
                  message: tip!,
                  triggerMode: TooltipTriggerMode.tap,
                  showDuration: const Duration(seconds: 5),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: Icon(
                      Icons.help_outline,
                      size: 12,
                      color: AppColors.text.withValues(alpha: 0.72),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Сетка показателей с переносом по ширине.
class UiMetricGrid extends StatelessWidget {
  const UiMetricGrid({
    super.key,
    required this.metrics,
    this.spacing = 10,
    this.runSpacing = 8,
  });

  final List<Widget> metrics;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: spacing, runSpacing: runSpacing, children: metrics);
  }
}

/// Единая заглушка для пустых списков.
class UiEmptyState extends StatelessWidget {
  const UiEmptyState({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String body;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: AppColors.text.withValues(alpha: 0.35)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.65),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                if (action != null) ...[const SizedBox(height: 8), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Открывает полноэкранную страницу вместо модальной шторки.
///
/// Содержимое заменяет текущий экран, а не рисуется поверх него: карта и
/// игровая шапка полностью скрыты, ширина не ограничивается шириной
/// мобильной шторки.
Future<T?> showFullScreenPage<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool useRootNavigator = true,
}) {
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    MaterialPageRoute<T>(
      builder: (context) =>
          Scaffold(backgroundColor: AppColors.surface, body: builder(context)),
    ),
  );
}

/// Полоска-ручка в верхней части нижней шторки.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key, this.margin = const EdgeInsets.only(top: 8)});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Center(
        child: Container(
          width: 42,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.text.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}

/// Заголовок шторки с кнопкой закрытия.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.65),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
        if (onClose != null)
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close),
            tooltip: 'Закрыть',
          ),
      ],
    );
  }
}

/// Раскладывает карточки в колонки по доступной ширине.
class UiResponsiveGrid extends StatelessWidget {
  const UiResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 260,
    this.spacing = 10,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite || available <= 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }
        if (children.isEmpty) return const SizedBox.shrink();
        final maxColumns = (available + spacing) ~/ (minItemWidth + spacing);
        final columns = maxColumns.clamp(1, children.length);
        final itemWidth = ((available - spacing * (columns - 1)) / columns)
            .toDouble();
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
