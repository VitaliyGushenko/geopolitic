import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showWorldChronicle(
  BuildContext context, {
  required GameController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _WorldChronicleSheet(controller: controller),
  );
}

class _WorldChronicleSheet extends StatefulWidget {
  const _WorldChronicleSheet({required this.controller});

  final GameController controller;

  @override
  State<_WorldChronicleSheet> createState() => _WorldChronicleSheetState();
}

class _WorldChronicleSheetState extends State<_WorldChronicleSheet> {
  bool _onlyMajor = false;
  bool _onlyMine = false;
  String _decisionFilter = 'all';

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final state = widget.controller.state;
              final source = state.chronicle.isEmpty
                  ? state.news
                  : state.chronicle;
              final items = source
                  .where(
                    (item) =>
                        (!_onlyMajor ||
                            item.importance.weight >=
                                sim.NewsImportance.major.weight) &&
                        (!_onlyMine ||
                            item.body.contains(state.player.name) ||
                            item.title.contains(state.player.name)),
                  )
                  .toList(growable: false);
              final decisions = widget.controller.recentAiDecisions;
              final filteredDecisions = decisions
                  .where(
                    (decision) =>
                        _decisionFilter == 'all' ||
                        _decisionGroup(decision.action) == _decisionFilter,
                  )
                  .toList(growable: false);

              return ListView(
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
                          'Хроника мира',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      FilterChip(
                        label: const Text('Только главное'),
                        selected: _onlyMajor,
                        onSelected: (value) =>
                            setState(() => _onlyMajor = value),
                      ),
                      FilterChip(
                        label: const Text('Моя страна'),
                        selected: _onlyMine,
                        onSelected: (value) =>
                            setState(() => _onlyMine = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    Text(
                      'Записей пока нет.',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                  for (final item in items) ...[
                    _ChronicleEntry(item: item),
                    const SizedBox(height: 6),
                  ],
                  if (decisions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Решения ИИ (${filteredDecisions.length})',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        DropdownButton<String>(
                          value: _decisionFilter,
                          isDense: true,
                          dropdownColor: AppColors.surface,
                          style: const TextStyle(fontSize: 11),
                          items: const [
                            DropdownMenuItem(value: 'all', child: Text('Все')),
                            DropdownMenuItem(
                              value: 'war',
                              child: Text('Война'),
                            ),
                            DropdownMenuItem(
                              value: 'diplomacy',
                              child: Text('Дипломатия'),
                            ),
                            DropdownMenuItem(
                              value: 'intel',
                              child: Text('Разведка'),
                            ),
                            DropdownMenuItem(
                              value: 'economy',
                              child: Text('Экономика'),
                            ),
                            DropdownMenuItem(
                              value: 'politics',
                              child: Text('Политика'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _decisionFilter = value);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final decision in filteredDecisions) ...[
                      Text(
                        'День ${decision.day + 1} · ${decision.action}',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.45),
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        decision.summary,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _decisionGroup(String action) {
    switch (action) {
      case 'war':
      case 'peace':
        return 'war';
      case 'diplomacy':
      case 'treaty':
      case 'alliance':
      case 'embargo':
      case 'sanction':
        return 'diplomacy';
      case 'intel':
        return 'intel';
      case 'economy':
      case 'fortification':
        return 'economy';
      default:
        return 'politics';
    }
  }
}

class _ChronicleEntry extends StatelessWidget {
  const _ChronicleEntry({required this.item});

  final sim.NewsItem item;

  @override
  Widget build(BuildContext context) {
    final important = item.importance.weight >= sim.NewsImportance.major.weight;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: important
            ? const Color(0x22FFD166)
            : AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: important ? Border.all(color: const Color(0x44FFD166)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'День ${item.day + 1}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.4),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.body,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 11,
              height: 1.35,
            ),
          ),
          if (item.cause.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Причина: ${item.cause}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.42),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
