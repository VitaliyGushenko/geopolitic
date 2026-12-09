import 'package:material_ui/material_ui.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Лёгкая монограмма лидера вместо тяжёлого портрета.
class LeaderMonogram extends StatelessWidget {
  const LeaderMonogram({
    super.key,
    required this.name,
    this.size = 42,
    this.showBorder = true,
  });

  final String name;
  final double size;
  final bool showBorder;

  String get _initials {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final seed = name.runes.fold<int>(0, (sum, rune) => sum + rune);
    final hue = (seed * 37) % 360;
    final color = HSLColor.fromAHSL(1, hue.toDouble(), 0.42, 0.42).toColor();
    return Semantics(
      image: true,
      label: name.isEmpty ? 'Лидер неизвестен' : 'Лидер: $name',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, color.withValues(alpha: 0.65)],
          ),
          border: showBorder
              ? Border.all(color: AppColors.text.withValues(alpha: 0.18))
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          _initials,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.38,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}
