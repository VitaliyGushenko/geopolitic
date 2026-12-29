import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Блок разведывательных операций в карточке страны.
class IntelSection extends StatelessWidget {
  const IntelSection({
    super.key,
    required this.game,
    required this.countryId,
    required this.onResult,
  });

  final GameController game;
  final String countryId;
  final ValueChanged<sim.IntelOutcome> onResult;

  @override
  Widget build(BuildContext context) {
    final reveal = game.intelReveal(countryId);
    final effects = game.intelEffectsAgainst(countryId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Разведка'),
        const SizedBox(height: 8),
        if (reveal != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x159FE3B0),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x559FE3B0)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: Color(0xFF1E8E5A),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Данные разведки актуальны до '
                    '${_formatDate(_dateForDay(reveal.expiresDay))}.',
                    style: const TextStyle(
                      color: Color(0xFF1E8E5A),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (effects.isNotEmpty) ...[
          for (final effect in effects) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0x15FFD166),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x55FFD166)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt, size: 18, color: Color(0xFFB26A00)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${effect.type.label} до '
                      '${_formatDate(_dateForDay(effect.expiresDay))}.',
                      style: const TextStyle(
                        color: Color(0xFFB26A00),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final available = constraints.maxWidth;
            if (!available.isFinite || available <= 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final type in sim.IntelOperationType.values) ...[
                    _buildOperationCard(type),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            }
            final maxColumns = math.max(
              1,
              ((available + 8) / (280 + 8)).floor(),
            );
            final columns = math.min(
              sim.IntelOperationType.values.length,
              maxColumns,
            );
            final itemWidth = (available - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in sim.IntelOperationType.values)
                  SizedBox(width: itemWidth, child: _buildOperationCard(type)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildOperationCard(sim.IntelOperationType type) {
    final cost = game.intelCost(countryId, type);
    final chance = game.intelChance(countryId, type);
    final cooldown = game.intelCooldown(countryId, type);
    final alreadyRevealed =
        type == sim.IntelOperationType.reconnaissance &&
        game.isIntelRevealed(countryId);
    final noMoney = game.state.player.treasury < cost;

    final blocked = alreadyRevealed
        ? 'Данные разведки уже актуальны'
        : cooldown > 0
        ? 'Готово через $cooldown дн.'
        : noMoney
        ? 'В казне недостаточно средств'
        : null;

    final subtitle = blocked ?? '${type.description} · шанс $chance%';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                _operationIcon(type),
                size: 18,
                color: AppColors.text.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  type.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                _money(cost),
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.45),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: blocked != null
                  ? const Color(0xFFC0392B)
                  : AppColors.text.withValues(alpha: 0.5),
              fontSize: 11,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
              key: ValueKey('intel-${type.code}'),
              onPressed: blocked == null
                  ? () => onResult(game.runIntelOperation(countryId, type))
                  : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(44, 44),
                textStyle: const TextStyle(fontSize: 11),
              ),
              child: const Text('Запустить'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.text.withValues(alpha: 0.65),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

IconData _operationIcon(sim.IntelOperationType type) {
  return switch (type) {
    sim.IntelOperationType.reconnaissance => Icons.radar,
    sim.IntelOperationType.techTheft => Icons.memory,
    sim.IntelOperationType.sabotage => Icons.bolt,
    sim.IntelOperationType.destabilization => Icons.crisis_alert,
  };
}

DateTime _dateForDay(int day) =>
    sim.WorldState.startDate.add(Duration(days: day));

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

String _money(double value) => formatMoney(value);
