import 'package:material_ui/material_ui.dart';

/// Маленький флаг страны из локального набора low-res изображений.
class CountryFlag extends StatelessWidget {
  const CountryFlag({
    super.key,
    required this.countryId,
    this.width = 32,
    this.height = 20,
    this.borderRadius = 5,
  });

  final String countryId;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        color: const Color(0xFF223052),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 0.5),
        child: Image.asset(
          'assets/flags/$countryId.png',
          width: width,
          height: height,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
          errorBuilder: (context, error, stackTrace) => Center(
            child: Text(
              countryId,
              style: TextStyle(
                color: Colors.white70,
                fontSize: height * 0.42,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
