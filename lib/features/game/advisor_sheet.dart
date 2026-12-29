import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';

/// Полный список рекомендаций советника с приоритетами и переходом
/// в нужный раздел игры.
Future<void> showAdvisorSheet(
  BuildContext context, {
  required GameController controller,
  required ValueChanged<AdvisorHint> onAction,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AdvisorSheet(controller: controller, onAction: onAction),
  );
}

class _AdvisorSheet extends StatelessWidget {
  const _AdvisorSheet({required this.controller, required this.onAction});

  final GameController controller;
  final ValueChanged<AdvisorHint> onAction;

  @override
  Widget build(BuildContext context) {
    final hints = controller.advisorHints;
    final critical = hints
        .where((hint) => hint.severity == AdvisorSeverity.critical)
        .length;
    final warnings = hints
        .where((hint) => hint.severity == AdvisorSeverity.warning)
        .length;
    final state = controller.state;

    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.text.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.tips_and_updates_outlined,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Советник',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${_signedDay(state.day + 1)}-й день · '
                                '${controller.country.name}',
                                style: TextStyle(
                                  color: AppColors.text.withValues(alpha: 0.72),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                          tooltip: 'Закрыть',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (critical > 0 || warnings > 0)
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (critical > 0)
                            _CountChip(
                              label: 'Критично: $critical',
                              color: AppColors.danger,
                            ),
                          if (warnings > 0)
                            _CountChip(
                              label: 'Внимание: $warnings',
                              color: AppColors.warning,
                            ),
                        ],
                      ),
                    if (hints.isEmpty)
                      const _EmptyAdvisorCard()
                    else ...[
                      const SizedBox(height: 4),
                      _AdvisorHintList(
                        hints: hints,
                        onAction: (hint) {
                          Navigator.of(context).pop();
                          onAction(hint);
                        },
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Советник обновляется каждый день и учитывает казну, '
                      'бюджет, долг, санкции, торговлю, снабжение, '
                      'стабильность, армию и политику. Это рекомендации, '
                      'а не готовые решения: у каждой стратегии есть цена.',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _signedDay(int day) => day.toString();
}

class _AdvisorHintList extends StatefulWidget {
  const _AdvisorHintList({required this.hints, required this.onAction});

  final List<AdvisorHint> hints;
  final ValueChanged<AdvisorHint> onAction;

  @override
  State<_AdvisorHintList> createState() => _AdvisorHintListState();
}

class _AdvisorHintListState extends State<_AdvisorHintList> {
  bool _showAll = false;
  static const int _collapsedCount = 3;

  @override
  Widget build(BuildContext context) {
    final hints = widget.hints;
    final visible = _showAll || hints.length <= _collapsedCount
        ? hints
        : hints.take(_collapsedCount).toList(growable: false);
    final hidden = hints.length - visible.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final hint in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AdvisorHintCard(
              hint: hint,
              onAction: () => widget.onAction(hint),
            ),
          ),
        if (hidden > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showAll = true),
              icon: const Icon(Icons.expand_more, size: 18),
              label: Text('Ещё $hidden'),
            ),
          ),
      ],
    );
  }
}

class _AdvisorHintCard extends StatelessWidget {
  const _AdvisorHintCard({required this.hint, required this.onAction});

  final AdvisorHint hint;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final color = _severityColor(hint.severity);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  _severityIcon(hint.severity),
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hint.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (hint.metric.isNotEmpty)
                      Text(
                        hint.metric,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  hint.severity.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hint.body,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (hint.details.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final detail in hint.details)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  detail.startsWith('•') ? detail : '• $detail',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward, size: 15),
              label: Text(hint.actionLabel),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _severityColor(AdvisorSeverity severity) => switch (severity) {
    AdvisorSeverity.critical => AppColors.danger,
    AdvisorSeverity.warning => AppColors.warning,
    AdvisorSeverity.advice => AppColors.primary,
    AdvisorSeverity.positive => AppColors.positive,
  };

  IconData _severityIcon(AdvisorSeverity severity) => switch (severity) {
    AdvisorSeverity.critical => Icons.error_outline,
    AdvisorSeverity.warning => Icons.warning_amber_outlined,
    AdvisorSeverity.advice => Icons.lightbulb_outline,
    AdvisorSeverity.positive => Icons.check_circle_outline,
  };
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyAdvisorCard extends StatelessWidget {
  const _EmptyAdvisorCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.positive.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: AppColors.positive, size: 22),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Критичных сигналов нет. Экономика и политика '
              'не требуют срочного вмешательства.',
              style: TextStyle(fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
