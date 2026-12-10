import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';
import 'economy_breakdown_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Короткая сводка после хода: что изменилось дома и в мире.
Future<void> showDaySummary(
  BuildContext context, {
  required GameController controller,
  required sim.WorldState before,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) =>
        _DaySummarySheet(controller: controller, before: before),
  );
}

class _DaySummarySheet extends StatelessWidget {
  const _DaySummarySheet({required this.controller, required this.before});

  final GameController controller;
  final sim.WorldState before;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final player = state.player;
    final previous = before.countries[state.playerCountryId];
    final summary = controller.lastSummary;
    final major = state.news
        .where(
          (item) =>
              item.day >= state.day &&
              item.importance.weight >= sim.NewsImportance.major.weight,
        )
        .take(4)
        .toList(growable: false);
    final decisions = controller.recentAiDecisions.take(2).toList();
    final treasuryDelta = summary == null
        ? null
        : (summary.hasReconciliation
              ? summary.treasuryChange
              : summary.balance);
    final postTotal = summary == null
        ? 0.0
        : summary.postDayLines.fold<double>(
            0,
            (sum, line) => sum + line.amount,
          );

    return FractionallySizedBox(
      heightFactor: 0.62,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                        const Expanded(
                          child: Text(
                            'Итоги дня',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${formatNumber(state.day + 1, digits: 0)}-й день',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _Delta(
                          label: 'Казна',
                          value: treasuryDelta == null
                              ? formatMoney(player.treasury)
                              : '${treasuryDelta >= 0 ? '+' : ''}'
                                    '${formatMoney(treasuryDelta)}',
                          positive: treasuryDelta == null || treasuryDelta >= 0,
                        ),
                        _Delta(
                          label: 'ВВП',
                          value: previous == null
                              ? formatMoney(player.gdp)
                              : _percent(player.gdp, previous.gdp),
                          positive:
                              previous == null || player.gdp >= previous.gdp,
                        ),
                        _Delta(
                          label: 'Стабильность',
                          value: previous == null
                              ? player.stability.toStringAsFixed(0)
                              : _signed(player.stability - previous.stability),
                          positive:
                              previous == null ||
                              player.stability >= previous.stability,
                        ),
                        _Delta(
                          label: 'Армия',
                          value: previous == null
                              ? formatNumber(player.army, digits: 0)
                              : _signed(player.army - previous.army),
                          positive:
                              previous == null || player.army >= previous.army,
                        ),
                        _Delta(
                          label: 'Влияние',
                          value:
                              '${state.influence}/${sim.WorldState.maxInfluence}',
                          positive: true,
                        ),
                      ],
                    ),
                    if (summary != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.text.withValues(alpha: 0.07),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.receipt_long_outlined,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Операционный баланс: '
                                    '${_signedMoney(summary.balance)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => showEconomyBreakdown(
                                    context,
                                    controller: controller,
                                  ),
                                  child: const Text('Расшифровка'),
                                ),
                              ],
                            ),
                            Text(
                              'Доходы ${formatMoney(summary.revenue)} · '
                              'расходы ${formatMoney(summary.totalSpending)}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.55),
                                fontSize: 11,
                              ),
                            ),
                            if (summary.hasReconciliation &&
                                summary.debtRepaid > 0)
                              Text(
                                'Из профицита на погашение долга: '
                                '${formatMoney(summary.debtRepaid)}',
                                style: TextStyle(
                                  color: AppColors.text.withValues(alpha: 0.5),
                                  fontSize: 11,
                                ),
                              ),
                            if (summary.hasReconciliation &&
                                postTotal.abs() >= 0.0000001)
                              Text(
                                'После расчёта: ${_signedMoney(postTotal)} '
                                '(события, войны, политика и ИИ)',
                                style: TextStyle(
                                  color: AppColors.text.withValues(alpha: 0.55),
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'Мир',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Войн: ${state.wars.length} · '
                      'кризисов: ${state.crises.length} · '
                      'союзов: ${state.alliances.length} · '
                      'санкций: ${state.sanctions.length}',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    ),
                    if (controller.lastDayMs > 0)
                      Text(
                        'Расчёт хода: ${controller.lastDayMs} мс',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.4),
                          fontSize: 11,
                        ),
                      ),
                    if (major.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Главное',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final item in major)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${item.title}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                    if (decisions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Решение ИИ',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final decision in decisions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${decision.summary}',
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.65),
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Продолжить'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _percent(double value, double previous) {
    if (previous <= 0) return formatMoney(value);
    final delta = (value / previous - 1) * 100;
    return '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}%';
  }

  String _signed(double value) =>
      '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}';

  String _signedMoney(double value) =>
      '${value >= 0 ? '+' : ''}${formatMoney(value)}';
}

class _Delta extends StatelessWidget {
  const _Delta({
    required this.label,
    required this.value,
    required this.positive,
  });

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 110,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: positive
                  ? const Color(0xFF1E8E5A)
                  : const Color(0xFFC0392B),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
