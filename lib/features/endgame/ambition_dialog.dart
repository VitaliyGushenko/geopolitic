import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';

Future<sim.NationalAmbition?> showAmbitionDialog(BuildContext context) {
  return showDialog<sim.NationalAmbition>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Национальная цель'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Выбери, что должно стать главным итогом пятилетки. '
              'Цель не меняет правила, но задаёт смысл партии.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 14),
            for (final ambition in sim.NationalAmbition.values) ...[
              _AmbitionCard(
                ambition: ambition,
                onPressed: () => Navigator.of(context).pop(ambition),
              ),
              if (ambition != sim.NationalAmbition.values.last)
                const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    ),
  );
}

class _AmbitionCard extends StatelessWidget {
  const _AmbitionCard({required this.ambition, required this.onPressed});

  final sim.NationalAmbition ambition;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.text.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ambition.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              ambition.description,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.6),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
