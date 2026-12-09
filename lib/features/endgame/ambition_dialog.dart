import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';
import 'package:geopolitica/services/game/country_archetype.dart';

Future<sim.NationalAmbition?> showAmbitionDialog(
  BuildContext context, {
  CountryArchetype? archetype,
}) {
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
            if (archetype != null) ...[
              _ArchetypeCard(archetype: archetype),
              const SizedBox(height: 14),
            ],
            const Text(
              'Выбери, что должно стать главным итогом партии. '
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

class _ArchetypeCard extends StatelessWidget {
  const _ArchetypeCard({required this.archetype});

  final CountryArchetype archetype;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.travel_explore, color: AppColors.primary, size: 18),
              const SizedBox(width: 6),
              Text(
                archetype.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            archetype.goal,
            style: const TextStyle(fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 6),
          Text(
            '+ ${archetype.bonus}',
            style: const TextStyle(
              color: Color(0xFF1E8E5A),
              fontSize: 11,
              height: 1.3,
            ),
          ),
          Text(
            '− ${archetype.risk}',
            style: const TextStyle(
              color: Color(0xFFC0392B),
              fontSize: 11,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          for (final advice in archetype.advice)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '• $advice',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ),
        ],
      ),
    );
  }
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
