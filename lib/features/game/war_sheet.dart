import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

class WarSheet extends StatefulWidget {
  const WarSheet({super.key, required this.controller});

  final GameController controller;

  @override
  State<WarSheet> createState() => _WarSheetState();
}

class _WarSheetState extends State<WarSheet> {
  final ScrollController _scroll = ScrollController();
  String? _message;
  bool _messageOk = true;

  GameController get controller => widget.controller;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF111A2D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final wars = controller.activeWars;
              return ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Война',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'Влияние: ${controller.state.influence} / '
                        '${sim.WorldState.maxInfluence}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 8),
                    _MessageBanner(
                      message: _message!,
                      good: _messageOk,
                      onClose: () => setState(() => _message = null),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (wars.isEmpty)
                    const _EmptyState(
                      'Активных войн нет. Объявить войну можно в карточке '
                      'чужой страны, если есть общая граница.',
                    )
                  else
                    for (final war in wars) ...[
                      _buildWarCard(war),
                      const SizedBox(height: 14),
                    ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWarCard(sim.War war) {
    final state = controller.state;
    final playerId = state.playerCountryId;
    final enemyId = war.opponentLeaderOf(playerId);
    final enemyName = state.countries[enemyId]?.name ?? enemyId;
    final score = controller.warScore(war.id);
    final playerIsAttacker = war.isAttackerSide(playerId);
    final victories = playerIsAttacker
        ? war.attackerVictories
        : war.defenderVictories;
    final defeats = playerIsAttacker
        ? war.defenderVictories
        : war.attackerVictories;
    final playerSide = war.sideOf(playerId).toSet();
    final enemySide = war.sideOf(enemyId).toSet();
    final occupied = state.regions.values
        .where(
          (region) =>
              enemySide.contains(region.ownerId) &&
              region.controllerId == playerId,
        )
        .length;
    final lost = state.regions.values
        .where(
          (region) =>
              playerSide.contains(region.ownerId) &&
              enemySide.contains(region.controllerId),
        )
        .length;
    final attackable = controller.attackableRegions(war.id);
    final allies = controller.militaryAllyIds
        .where((id) => !war.involves(id))
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151B2E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x33FF9A9A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.military_tech_outlined,
                color: Color(0xFFFF9A9A),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      enemyName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${playerIsAttacker ? 'Мы напали' : 'Мы обороняемся'} · '
                      'с ${_formatDate(_dateForDay(war.startDay))}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _ScoreChip(score: score),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _WarMetric(label: 'Победы', value: '$victories'),
              _WarMetric(label: 'Поражения', value: '$defeats'),
              _WarMetric(label: 'Оккупировано', value: '$occupied'),
              _WarMetric(label: 'Потеряно', value: '$lost'),
            ],
          ),
          const SizedBox(height: 14),
          const _SectionTitle('Фронт'),
          const SizedBox(height: 8),
          if (attackable.isEmpty)
            Text(
              'Нет регионов, доступных для атаки. Нужна общая граница '
              'с противником.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 11,
                height: 1.35,
              ),
            )
          else
            for (final region in attackable.take(8)) ...[
              _buildAttackRow(war, region),
              const SizedBox(height: 6),
            ],
          if (attackable.length > 8)
            Text(
              'И ещё ${attackable.length - 8} регион(ов) на фронте.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            ),
          if (allies.isNotEmpty) ...[
            const SizedBox(height: 14),
            const _SectionTitle('Союзники'),
            const SizedBox(height: 8),
            for (final allyId in allies) ...[
              _buildAllyRow(war, allyId),
              const SizedBox(height: 6),
            ],
          ],
          const SizedBox(height: 14),
          const _SectionTitle('Мир'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _runPeace(
                  controller.proposePeace(war.id, sim.PeaceOffer.whitePeace),
                ),
                child: const Text('Белый мир'),
              ),
              FilledButton.tonal(
                onPressed: score > 0
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.reparations,
                        ),
                      )
                    : null,
                child: Text(
                  'Репарации · '
                  '${controller.peaceChance(war.id, sim.PeaceOffer.reparations)}%',
                ),
              ),
              FilledButton.tonal(
                onPressed: score >= 50 && occupied > 0
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.annexOccupied,
                        ),
                      )
                    : null,
                child: Text(
                  'Аннексия · '
                  '${controller.peaceChance(war.id, sim.PeaceOffer.annexOccupied)}%',
                ),
              ),
              if (score <= 0)
                TextButton(
                  onPressed: () => _runPeace(
                    controller.proposePeace(war.id, sim.PeaceOffer.capitulate),
                  ),
                  child: const Text('Капитулировать'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Один бой за день. Оккупация даёт 30% экономики региона, '
            'но растит недовольство. Мир возможен в любой момент.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.38),
              fontSize: 10,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttackRow(sim.War war, sim.RegionState region) {
    final estimate = controller.battleEstimate(war.id, region.id);
    final owner =
        controller.state.countries[region.ownerId]?.name ?? region.ownerId;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.place, size: 18, color: Color(0xFFFFD166)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${region.name} · $owner',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  estimate.canAttack
                      ? 'Шанс: ${estimate.winChance}% · '
                            '${_money(estimate.cost)} · '
                            'сила ${_power(estimate.attackPower)} / '
                            '${_power(estimate.defensePower)}'
                      : estimate.reason ?? 'Атака невозможна',
                  style: TextStyle(
                    color: estimate.canAttack
                        ? Colors.white.withValues(alpha: 0.5)
                        : const Color(0xFFFFB4A9),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            key: ValueKey('attack-${war.id}-${region.id}'),
            onPressed: estimate.canAttack
                ? () => _runWar(controller.attackRegion(war.id, region.id))
                : null,
            child: const Text('Атаковать'),
          ),
        ],
      ),
    );
  }

  Widget _buildAllyRow(sim.War war, String allyId) {
    final name = controller.state.countries[allyId]?.name ?? allyId;
    final chance = controller.allyCallChance(war.id, allyId);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.handshake_outlined, size: 18, color: Colors.white54),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$name · шанс вступления $chance%',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => _runWar(controller.callAllyToWar(war.id, allyId)),
            child: const Text('Призвать'),
          ),
        ],
      ),
    );
  }

  void _runWar(sim.WarOutcome outcome) {
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  void _runPeace(sim.PeaceOutcome outcome) {
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  void _showMessage(String message, bool good) {
    setState(() {
      _message = message;
      _messageOk = good;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = score > 10
        ? const Color(0xFF9FE3B0)
        : score < -10
        ? const Color(0xFFFF9A9A)
        : Colors.white70;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Счёт: ${score > 0 ? '+' : ''}$score',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _WarMetric extends StatelessWidget {
  const _WarMetric({required this.label, required this.value});

  final String label;
  final String value;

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
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
        color: Colors.white.withValues(alpha: 0.65),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.message,
    required this.good,
    required this.onClose,
  });

  final String message;
  final bool good;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final color = good ? const Color(0xFF9FE3B0) : const Color(0xFFFFB4A9);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            good ? Icons.check_circle_outline : Icons.info_outline,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12, height: 1.3),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.5),
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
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

String _money(double value) => '${value.toStringAsFixed(2)} млрд';

String _power(double value) {
  if (value >= 100) return '${(value / 100).toStringAsFixed(0)}00';
  if (value >= 10) return value.toStringAsFixed(0);
  return value.toStringAsFixed(1);
}
