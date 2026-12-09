import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/localization/app_strings.dart';
import '../../services/settings/feedback_service.dart';
import 'news_details_dialog.dart';

Future<void> showNewspaperDialog(
  BuildContext context,
  GameController controller, {
  ValueChanged<String>? onOpenCountry,
  ValueChanged<String>? onOpenWar,
}) async {
  final issue = controller.newspaperIssue;
  if (issue == null) return;
  FeedbackService.newspaper();
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _NewspaperDialog(
      issue: issue,
      controller: controller,
      onOpenCountry: onOpenCountry,
      onOpenWar: onOpenWar,
    ),
  );
  controller.markNewspaperRead();
}

class _NewspaperDialog extends StatelessWidget {
  const _NewspaperDialog({
    required this.issue,
    required this.controller,
    this.onOpenCountry,
    this.onOpenWar,
  });

  final sim.NewspaperIssue issue;
  final GameController controller;
  final ValueChanged<String>? onOpenCountry;
  final ValueChanged<String>? onOpenWar;

  void _open(BuildContext context, sim.NewsItem item) {
    showNewsDetails(
      context,
      controller: controller,
      item: item,
      onOpenCountry: onOpenCountry,
      onOpenWar: onOpenWar,
    );
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF211D18);
    const muted = Color(0xFF6B6257);
    const paper = Color(0xFFF3EBDD);
    final date = sim.WorldState.startDate.add(Duration(days: issue.day));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 640),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 30,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            'МИРОВЫЕ ВЕСТИ',
                            style: TextStyle(
                              color: ink,
                              fontFamily: 'serif',
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          '${_formatDate(date)} · № ${issue.day + 1}',
                          style: TextStyle(
                            color: muted,
                            fontFamily: 'serif',
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(height: 2, color: ink),
                    const SizedBox(height: 2),
                    Container(height: 0.7, color: ink),
                    const SizedBox(height: 12),
                    if (issue.importance == sim.NewsImportance.breaking)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ink,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: const Text(
                          'СПЕЦИАЛЬНЫЙ ВЫПУСК',
                          style: TextStyle(
                            color: paper,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    InkWell(
                      onTap: () => _open(context, issue.main),
                      borderRadius: BorderRadius.circular(4),
                      child: Text(
                        issue.headline,
                        style: TextStyle(
                          color: ink,
                          fontFamily: 'serif',
                          fontSize: 30,
                          height: 1.05,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            issue.lead,
                            style: TextStyle(
                              color: ink,
                              fontFamily: 'serif',
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        _NewsIllustration(type: issue.type),
                      ],
                    ),
                    if (issue.secondary.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        height: 0.8,
                        color: muted.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final items = issue.secondary
                              .map(
                                (item) => _SecondaryStory(
                                  item: item,
                                  onTap: () => _open(context, item),
                                ),
                              )
                              .toList(growable: false);
                          if (constraints.maxWidth >= 560) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < items.length; i += 1) ...[
                                  if (i > 0) const SizedBox(width: 16),
                                  Expanded(child: items[i]),
                                ],
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final item in items) ...[
                                item,
                                const SizedBox(height: 10),
                              ],
                            ],
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(height: 0.8, color: muted.withValues(alpha: 0.5)),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.newspaperAnalytics,
                      style: TextStyle(
                        color: muted,
                        fontFamily: 'serif',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      issue.analytics,
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.85),
                        fontFamily: 'serif',
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      decoration: BoxDecoration(
                        color: ink.withValues(alpha: 0.05),
                        border: Border.all(color: muted.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.newspaperRumors,
                            style: TextStyle(
                              color: muted,
                              fontFamily: 'serif',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            issue.rumor,
                            style: TextStyle(
                              color: ink.withValues(alpha: 0.75),
                              fontFamily: 'serif',
                              fontSize: 12,
                              height: 1.35,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Продолжение — в ленте новостей.',
                      style: TextStyle(
                        color: muted,
                        fontFamily: 'serif',
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: ink),
                tooltip: 'Закрыть',
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsIllustration extends StatelessWidget {
  const _NewsIllustration({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF211D18);
    final icon = switch (type) {
      'war' => Icons.military_tech_outlined,
      'diplomacy' => Icons.handshake_outlined,
      'economy' => Icons.trending_up,
      'disaster' => Icons.warning_amber_outlined,
      'tech' => Icons.memory_outlined,
      'politics' => Icons.account_balance_outlined,
      'alliance' => Icons.diversity_3,
      _ => Icons.public,
    };
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        border: Border.all(color: ink, width: 0.8),
        color: const Color(0xFFE7DCCB),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 54, color: ink),
          const SizedBox(height: 8),
          Text(
            'ФОТО',
            style: TextStyle(
              color: ink.withValues(alpha: 0.55),
              fontSize: 11,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SecondaryStory extends StatelessWidget {
  const _SecondaryStory({required this.item, this.onTap});

  final sim.NewsItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF211D18);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: TextStyle(
              color: ink,
              fontFamily: 'serif',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.body,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ink.withValues(alpha: 0.78),
              fontFamily: 'serif',
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

const List<String> _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

String _formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';
