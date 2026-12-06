import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';

/// Разделы командного центра. Один и тот же набор используется на карте
/// и на экране экономики, чтобы ключевое действие всегда было в одном месте.
enum GameSection {
  map('Карта', Icons.public),
  economy('Экономика', Icons.account_balance_outlined),
  diplomacy('Дипломатия', Icons.handshake_outlined),
  war('Война', Icons.military_tech_outlined),
  intel('Разведка', Icons.radar),
  world('Мир', Icons.travel_explore);

  const GameSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Нижняя навигация командного центра.
class CommandCenterBar extends StatelessWidget {
  const CommandCenterBar({
    super.key,
    required this.active,
    required this.onSelect,
    this.trailing,
    this.compact = false,
  });

  final GameSection active;
  final ValueChanged<GameSection> onSelect;
  final Widget? trailing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final section in GameSection.values)
            Expanded(
              child: _NavItem(
                section: section,
                selected: section == active,
                compact: compact,
                onTap: () => onSelect(section),
              ),
            ),
          if (trailing != null) ...[const SizedBox(width: 4), trailing!],
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
    required this.compact,
  });

  final GameSection section;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? const Color(0xFF3D5AFE)
        : AppColors.text.withValues(alpha: 0.7);
    return Semantics(
      button: true,
      selected: selected,
      label: section.label,
      child: Material(
        color: selected
            ? const Color(0x339DB8FF)
            : AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.symmetric(
              horizontal: 2,
              vertical: compact ? 4 : 6,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(section.icon, size: compact ? 17 : 19, color: color),
                const SizedBox(height: 2),
                Text(
                  section.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: compact ? 9 : 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Кнопка входящих с счётчиком важных сообщений.
class InboxButton extends StatelessWidget {
  const InboxButton({super.key, required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count > 0 ? 'Входящие: $count требуют решения' : 'Входящие',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton.filledTonal(
            onPressed: onPressed,
            icon: const Icon(Icons.inbox_outlined),
            tooltip: 'Входящие',
          ),
          if (count > 0)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B6B),
                  borderRadius: BorderRadius.circular(999),
                ),
                constraints: const BoxConstraints(minWidth: 15),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
