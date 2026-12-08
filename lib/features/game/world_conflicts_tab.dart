import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../diplomacy/official_letter_dialog.dart';

import 'package:geopolitica/features/common/app_colors.dart';

const Color _attackerColor = Color(0xFFFF7B7B);
const Color _defenderColor = Color(0xFF6BA8FF);

/// Вкладка со всеми войнами мира и подробностями по каждой.
class WorldConflictsTab extends StatelessWidget {
  const WorldConflictsTab({
    super.key,
    required this.controller,
    this.mapEnabled = false,
    this.onShowOnMap,
  });

  final GameController controller;
  final bool mapEnabled;
  final ValueChanged<sim.War>? onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final wars = controller.worldWars;
    if (wars.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: const [
          _EmptyState(
            'В мире сейчас нет активных войн. Когда страны начнут воевать, '
            'здесь появятся все конфликты, их участники, захваты и потери.',
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      itemCount: wars.length,
      separatorBuilder: (context, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final war = wars[index];
        return _ConflictCard(
          controller: controller,
          war: war,
          onTap: () => _openDetails(context, war),
        );
      },
    );
  }

  Future<void> _openDetails(BuildContext context, sim.War war) async {
    final showOnMap = await showDialog<bool>(
      context: context,
      builder: (context) => _ConflictDetailsDialog(
        controller: controller,
        war: war,
        mapEnabled: mapEnabled,
      ),
    );
    if (showOnMap != true) return;
    final latest = sim.warById(controller.state, war.id) ?? war;
    onShowOnMap?.call(latest);
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard({
    required this.controller,
    required this.war,
    required this.onTap,
  });

  final GameController controller;
  final sim.War war;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final playerInvolved = war.involves(state.playerCountryId);
    final days = (state.day - war.startDay).clamp(0, 1 << 30);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: playerInvolved
                  ? const Color(0x55FFD166)
                  : AppColors.text.withValues(alpha: 0.07),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _SideDot(color: _attackerColor),
                  const SizedBox(width: 6),
                  CountryFlag(
                    countryId: war.attackerId,
                    width: 24,
                    height: 15,
                    borderRadius: 3,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _name(state, war.attackerId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.swap_horiz,
                    size: 18,
                    color: AppColors.text.withValues(alpha: 0.38),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _name(state, war.defenderId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  CountryFlag(
                    countryId: war.defenderId,
                    width: 24,
                    height: 15,
                    borderRadius: 3,
                  ),
                  const SizedBox(width: 6),
                  _SideDot(color: _defenderColor),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Нападавший · ${_plural(days, 'день', 'дня', 'дней')} войны'
                '${playerInvolved ? ' · вы участвуете' : ''}',
                style: TextStyle(
                  color: playerInvolved
                      ? const Color(0xFFB26A00)
                      : AppColors.text.withValues(alpha: 0.45),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _Metric(label: 'Боёв', value: '${war.totalBattles}'),
                  _Metric(
                    label: 'Победы',
                    value:
                        '${war.attackerVictories} : ${war.defenderVictories}',
                  ),
                  _Metric(
                    label: 'Захвачено',
                    value: '${war.attackerCaptures} : ${war.defenderCaptures}',
                  ),
                  _Metric(
                    label: 'Потери',
                    value:
                        '${_troops(war.attackerLosses)} : '
                        '${_troops(war.defenderLosses)}',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Подробнее',
                    style: TextStyle(
                      color: _attackerColor.withValues(alpha: 0.9),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: _attackerColor.withValues(alpha: 0.9),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConflictDialogFrame extends StatelessWidget {
  const _ConflictDialogFrame({
    required this.title,
    required this.content,
    required this.actions,
    required this.onClose,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x77000000),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
                child: Row(
                  children: [
                    Expanded(child: title),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                      tooltip: 'Закрыть',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.text.withValues(alpha: 0.08)),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  child: content,
                ),
              ),
              if (actions.isNotEmpty) ...[
                Divider(
                  height: 1,
                  color: AppColors.text.withValues(alpha: 0.08),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: actions,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ConflictDetailsDialog extends StatelessWidget {
  const _ConflictDetailsDialog({
    required this.controller,
    required this.war,
    required this.mapEnabled,
  });

  final GameController controller;
  final sim.War war;
  final bool mapEnabled;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final current = sim.warById(controller.state, war.id);
        if (current == null) {
          return AlertDialog(
            title: const Text('Война завершена'),
            content: const Text('Этот конфликт больше не идёт.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Закрыть'),
              ),
            ],
          );
        }
        return _buildDialog(context, current);
      },
    );
  }

  Widget _buildDialog(BuildContext context, sim.War war) {
    final state = controller.state;
    final attackerName = _name(state, war.attackerId);
    final defenderName = _name(state, war.defenderId);
    final days = (state.day - war.startDay).clamp(0, 1 << 30);
    final attackerOccupied = controller.warOccupiedRegions(
      war.id,
      byAttacker: true,
    );
    final defenderOccupied = controller.warOccupiedRegions(
      war.id,
      byAttacker: false,
    );
    final score = sim.warScoreFor(state, war, war.attackerId);
    final playerInvolved = war.involves(state.playerCountryId);
    final playerId = state.playerCountryId;
    final canCondemnAttacker =
        !war.isAttackerSide(playerId) && !war.condemnedBy.contains(playerId);
    final canCondemnDefender =
        !war.isDefenderSide(playerId) &&
        !war.defenderCondemnedBy.contains(playerId);

    return _ConflictDialogFrame(
      onClose: () => Navigator.of(context).pop(false),
      title: Row(
        children: [
          const Icon(
            Icons.local_fire_department_outlined,
            color: _attackerColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Детали конфликта'),
                Text(
                  '$attackerName против $defenderName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Начало: ${_formatDate(_dateForDay(war.startDay))} · '
            '${_plural(days, 'день', 'дня', 'дней')}'
            '${playerInvolved ? ' · вы участвуете' : ''}',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          if (war.casusBelliText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Причина войны: ${war.casusBelliText}',
              style: const TextStyle(
                color: Color(0xFFB26A00),
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
          if (war.goal != null) ...[
            const SizedBox(height: 4),
            Text(
              'Цель нападавшего: ${war.goal!.text} · '
              'прогресс ${sim.warGoalProgress(state, war, war.attackerId)}%',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
          if (war.fullOccupationSince != null) ...[
            const SizedBox(height: 6),
            Text(
              'Защитник полностью оккупирован с '
              '${_formatDate(_dateForDay(war.fullOccupationSince!))}.',
              style: const TextStyle(color: Color(0xFFB26A00), fontSize: 11),
            ),
          ],
          const SizedBox(height: 16),
          _SidePanel(
            color: _attackerColor,
            label: 'Нападавшая сторона',
            countryId: war.attackerId,
            leader: attackerName,
            allies: war.attackerAllies
                .map((id) => _name(state, id))
                .toList(growable: false),
          ),
          const SizedBox(height: 8),
          _SidePanel(
            color: _defenderColor,
            label: 'Обороняющаяся сторона',
            countryId: war.defenderId,
            leader: defenderName,
            allies: war.defenderAllies
                .map((id) => _name(state, id))
                .toList(growable: false),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Ход войны'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 22,
            runSpacing: 10,
            children: [
              _Metric(label: 'Боёв', value: '${war.totalBattles}'),
              _Metric(
                label: 'Победы',
                value:
                    '$attackerName ${war.attackerVictories} : '
                    '${war.defenderVictories} $defenderName',
              ),
              _Metric(
                label: 'Захвачено',
                value:
                    '$attackerName ${war.attackerCaptures} : '
                    '${war.defenderCaptures} $defenderName',
              ),
              _Metric(
                label: 'Военный счёт',
                value: score > 0 ? '+$score' : '$score',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _LossPanel(
                  color: _attackerColor,
                  label: 'Потери $attackerName',
                  value: _troops(war.attackerLosses),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LossPanel(
                  color: _defenderColor,
                  label: 'Потери $defenderName',
                  value: _troops(war.defenderLosses),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Захваченные территории'),
          const SizedBox(height: 8),
          if (attackerOccupied.isEmpty && defenderOccupied.isEmpty)
            Text(
              'Сейчас ни одна сторона не удерживает чужих регионов.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            )
          else ...[
            if (attackerOccupied.isNotEmpty)
              _OccupiedBlock(
                color: _attackerColor,
                title: '$attackerName удерживает',
                regions: attackerOccupied,
                state: state,
              ),
            if (defenderOccupied.isNotEmpty) ...[
              const SizedBox(height: 8),
              _OccupiedBlock(
                color: _defenderColor,
                title: '$defenderName удерживает',
                regions: defenderOccupied,
                state: state,
              ),
            ],
          ],
          const SizedBox(height: 16),
          const _SectionTitle('Международная реакция'),
          const SizedBox(height: 8),
          _ReactionBlock(war: war, state: state),
          const SizedBox(height: 16),
          const _SectionTitle('Последние бои'),
          const SizedBox(height: 8),
          if (war.battles.isEmpty)
            Text(
              'Боёв ещё не было.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            )
          else
            for (final battle in war.battles.take(10)) ...[
              _BattleRow(battle: battle, state: state),
              const SizedBox(height: 6),
            ],
        ],
      ),
      actions: [
        if (canCondemnAttacker)
          OutlinedButton.icon(
            onPressed: () => _condemn(context, war, sim.WarSide.attacker),
            icon: const Icon(Icons.gavel, size: 18),
            label: const Text('Осудить нападение · 1'),
          ),
        if (canCondemnDefender)
          OutlinedButton.icon(
            onPressed: () => _condemn(context, war, sim.WarSide.defender),
            icon: const Icon(Icons.gavel, size: 18),
            label: const Text('Осудить оборону · 1'),
          ),
        if (!playerInvolved)
          FilledButton.tonalIcon(
            onPressed: state.influence >= sim.ceasefireInfluenceCost
                ? () => _mediate(context, war)
                : null,
            icon: const Icon(Icons.campaign_outlined, size: 18),
            label: Text(
              'Потребовать мира · ${sim.ceasefireInfluenceCost} · '
              '${controller.ceasefireChance(war.id)}%',
            ),
          ),
        if (!playerInvolved)
          FilledButton.tonalIcon(
            onPressed: () => _joinWar(context),
            icon: const Icon(Icons.login, size: 18),
            label: const Text('Вступить в войну'),
          ),
        if (!playerInvolved)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Вступление стоит 1 влияние.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.5),
                fontSize: 10,
              ),
            ),
          ),
        if (mapEnabled)
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Показать на карте'),
          ),
      ],
    );
  }

  void _condemn(BuildContext context, sim.War war, sim.WarSide side) {
    final outcome = controller.condemnWar(war.id, side);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome.message)));
  }

  Future<void> _mediate(BuildContext context, sim.War war) async {
    final outcome = controller.demandCeasefire(war.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome.message)));
    final decision = outcome.decision;
    if (outcome.accepted || decision == null || !context.mounted) return;
    await showOfficialLetterDialog(
      context,
      state: controller.state,
      fromCountryId: outcome.decisionBy,
      title: 'Посредничество отвергнуто',
      body:
          'Мы получили ваше требование прекратить войну, но вынуждены '
          'отказать. ${outcome.message}',
      decision: decision,
      rejectedLabel: 'Решение: требование отклонено.',
    );
  }

  Future<void> _joinWar(BuildContext context) async {
    final action = await showDialog<_JoinWarAction>(
      context: context,
      builder: (context) => _JoinWarDialog(controller: controller, war: war),
    );
    if (action == null || !context.mounted) return;
    final message = action.withAlliance
        ? controller.requestAllianceWarJoin(war.id, action.side).message
        : controller.joinWar(war.id, action.side).message;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ReactionBlock extends StatelessWidget {
  const _ReactionBlock({required this.war, required this.state});

  final sim.War war;
  final sim.WorldState state;

  @override
  Widget build(BuildContext context) {
    final attackerNames = war.condemnedBy
        .map((id) => _name(state, id))
        .toList(growable: false);
    final defenderNames = war.defenderCondemnedBy
        .map((id) => _name(state, id))
        .toList(growable: false);
    if (attackerNames.isEmpty && defenderNames.isEmpty) {
      return Text(
        'Пока никто не выступил с осуждением. Страны реагируют на новые '
        'войны и могут осудить любую из сторон.',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.45),
          fontSize: 11,
          height: 1.35,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (attackerNames.isNotEmpty)
          _ReactionRow(
            color: _attackerColor,
            label: 'Нападение осудили',
            names: attackerNames,
          ),
        if (defenderNames.isNotEmpty)
          _ReactionRow(
            color: _defenderColor,
            label: 'Оборону осудили',
            names: defenderNames,
          ),
      ],
    );
  }
}

class _ReactionRow extends StatelessWidget {
  const _ReactionRow({
    required this.color,
    required this.label,
    required this.names,
  });

  final Color color;
  final String label;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SideDot(color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label: ${names.join(', ')}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.75),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinWarAction {
  const _JoinWarAction(this.side, this.withAlliance);

  final sim.WarSide side;
  final bool withAlliance;
}

class _JoinWarDialog extends StatefulWidget {
  const _JoinWarDialog({required this.controller, required this.war});

  final GameController controller;
  final sim.War war;

  @override
  State<_JoinWarDialog> createState() => _JoinWarDialogState();
}

class _JoinWarDialogState extends State<_JoinWarDialog> {
  sim.WarSide _side = sim.WarSide.attacker;
  bool _withAlliance = false;

  GameController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final alliance = controller.militaryAlliance;
    final attackerName =
        state.countries[widget.war.attackerId]?.name ?? widget.war.attackerId;
    final defenderName =
        state.countries[widget.war.defenderId]?.name ?? widget.war.defenderId;
    final personalBlock = controller.warJoinBlock(widget.war.id, _side);
    String? allianceBlock;
    if (alliance != null) {
      for (final member in alliance.members) {
        final block = sim.warJoinBlock(state, widget.war.id, member, _side);
        if (block != null) {
          final name = state.countries[member]?.name ?? member;
          allianceBlock = '$name: ${block.toLowerCase()}';
          break;
        }
      }
    }
    final canJoin = _withAlliance
        ? alliance != null && allianceBlock == null
        : personalBlock == null;
    final hasInfluence = state.influence >= 1;

    return AlertDialog(
      title: const Text('Вступить в войну'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$attackerName против $defenderName',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              _WarSideSelector(
                side: _side,
                attackerName: attackerName,
                defenderName: defenderName,
                onChanged: (side) => setState(() {
                  _side = side;
                  _withAlliance = false;
                }),
              ),
              const SizedBox(height: 10),
              if (alliance != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _withAlliance,
                  onChanged: (value) =>
                      setState(() => _withAlliance = value ?? false),
                  title: Text('Вместе с союзом «${alliance.name}»'),
                  subtitle: Text(
                    'Все участники должны проголосовать «за».',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.45),
                      fontSize: 10,
                    ),
                  ),
                ),
              if (!hasInfluence)
                Text(
                  'Нужно 1 очко влияния.',
                  style: const TextStyle(
                    color: Color(0xFFC0392B),
                    fontSize: 11,
                  ),
                )
              else if (personalBlock != null && !_withAlliance)
                Text(
                  personalBlock,
                  style: const TextStyle(
                    color: Color(0xFFC0392B),
                    fontSize: 11,
                  ),
                )
              else if (allianceBlock != null && _withAlliance)
                Text(
                  'Союз не может вступить: $allianceBlock',
                  style: const TextStyle(
                    color: Color(0xFFC0392B),
                    fontSize: 11,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                _withAlliance
                    ? 'Будет создано голосование союза. При согласии всех '
                          'участников союз вступит в войну на выбранной стороне.'
                    : 'Вы вступите лично. Это ухудшит отношения с '
                          'противоположной стороной.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.45),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: canJoin && hasInfluence
              ? () =>
                    Navigator.of(context)
                        .pop(_JoinWarAction(_side, _withAlliance))
              : null,
          child: Text(_withAlliance ? 'На голосование' : 'Вступить'),
        ),
      ],
    );
  }
}

class _WarSideSelector extends StatelessWidget {
  const _WarSideSelector({
    required this.side,
    required this.attackerName,
    required this.defenderName,
    required this.onChanged,
  });

  final sim.WarSide side;
  final String attackerName;
  final String defenderName;
  final ValueChanged<sim.WarSide> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<sim.WarSide>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: sim.WarSide.attacker,
          label: Text('За $attackerName'),
          icon: const Icon(Icons.gps_fixed, size: 16),
        ),
        ButtonSegment(
          value: sim.WarSide.defender,
          label: Text('За $defenderName'),
          icon: const Icon(Icons.shield_outlined, size: 16),
        ),
      ],
      selected: {side},
      onSelectionChanged: (value) => onChanged(value.first),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({
    required this.color,
    required this.label,
    required this.countryId,
    required this.leader,
    required this.allies,
  });

  final Color color;
  final String label;
  final String countryId;
  final String leader;
  final List<String> allies;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SideDot(color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              CountryFlag(
                countryId: countryId,
                width: 24,
                height: 15,
                borderRadius: 3,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  leader,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (allies.isNotEmpty)
            Text(
              'Союзники: ${allies.join(', ')}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

class _LossPanel extends StatelessWidget {
  const _LossPanel({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _OccupiedBlock extends StatelessWidget {
  const _OccupiedBlock({
    required this.color,
    required this.title,
    required this.regions,
    required this.state,
  });

  final Color color;
  final String title;
  final List<sim.RegionState> regions;
  final sim.WorldState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        for (final region in regions)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '${region.name} · ранее ${_name(state, region.ownerId)}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }
}

class _BattleRow extends StatelessWidget {
  const _BattleRow({required this.battle, required this.state});

  final sim.WarBattle battle;
  final sim.WorldState state;

  @override
  Widget build(BuildContext context) {
    final attacker = _name(state, battle.attackerId);
    final defender = _name(state, battle.defenderId);
    final text = battle.success
        ? '$attacker заняла ${battle.regionName} у $defender'
        : '$attacker не смогла взять ${battle.regionName}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 74,
            child: Text(
              _formatDate(_dateForDay(battle.day)),
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.45),
                fontSize: 10,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(fontSize: 11)),
                Text(
                  'Потери: ${_troops(battle.attackerLoss)} / '
                  '${_troops(battle.defenderLoss)}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.4),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SideDot extends StatelessWidget {
  const _SideDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.5),
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

String _name(sim.WorldState state, String id) =>
    state.countries[id]?.name ?? id;

String _troops(double value) => '${value.toStringAsFixed(1)} тыс.';

String _plural(int value, String one, String few, String many) {
  final mod100 = value % 100;
  final mod10 = value % 10;
  if (mod100 >= 11 && mod100 <= 14) return '$value $many';
  if (mod10 == 1) return '$value $one';
  if (mod10 >= 2 && mod10 <= 4) return '$value $few';
  return '$value $many';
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
