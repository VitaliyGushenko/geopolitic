import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';

/// Подробности новости с переходом к связанной стране или войне.
Future<void> showNewsDetails(
  BuildContext context, {
  required GameController controller,
  required sim.NewsItem item,
  ValueChanged<String>? onOpenCountry,
  ValueChanged<String>? onOpenWar,
}) {
  final link = controller.newsLinkFor(item);
  final countryId = link?.countryId;
  final warId = link?.warId;
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.article_outlined, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(item.title)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'День ${item.day + 1} · ${item.type}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.body,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.8),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (item.cause.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Причина: ${item.cause}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.55),
                    fontSize: 12,
                  ),
                ),
              ],
              if (link != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        link.warId == null
                            ? Icons.flag_outlined
                            : Icons.military_tech_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          link.label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (countryId != null && onOpenCountry != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onOpenCountry(countryId);
            },
            icon: const Icon(Icons.flag_outlined, size: 17),
            label: const Text('Открыть страну'),
          ),
        if (warId != null && onOpenWar != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onOpenWar(warId);
            },
            icon: const Icon(Icons.military_tech_outlined, size: 17),
            label: const Text('Открыть войну'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}
