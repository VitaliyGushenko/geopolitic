import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/app_settings.dart';
import '../../services/settings/feedback_service.dart';
import '../common/format.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';
import '../diplomacy/official_letter_dialog.dart';
import '../diplomacy/negotiation_sheet.dart';
import '../map/map_focus.dart';
import '../war/region_exchange_dialog.dart';
import '../war/pow_exchange_dialog.dart';
import '../war/strategic_attack_dialog.dart';
import '../war/army_composition_dialog.dart';
import 'alliances_tab.dart';
import 'world_conflicts_tab.dart';
import 'world_dashboard_tab.dart';
import 'world_diplomacy_tab.dart';
import 'world_ranking_tab.dart';
import 'war_room_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

class WarSheet extends StatefulWidget {
  const WarSheet({
    super.key,
    required this.controller,
    this.mapEnabled = false,
    this.initialIndex = 0,
    this.onOpenCountry,
    this.worldOnly = false,
  });

  final GameController controller;

  /// Показывать ли кнопку «Показать на карте».
  final bool mapEnabled;

  /// Начальная вкладка: войны, конфликты, союзы, рейтинг, мир.
  final int initialIndex;

  /// Режим раздела «Мир»: только мировой обзор, без «Моих войн» и
  /// дублирующей вкладки «Дипломатия».
  final bool worldOnly;

  /// Переход из рейтинга в карточку страны.
  final ValueChanged<String>? onOpenCountry;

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
    final worldOnly = widget.worldOnly;
    final tabCount = worldOnly ? 4 : 6;
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface),
        child: SafeArea(
          top: true,
          child: DefaultTabController(
            length: tabCount,
            initialIndex: widget.initialIndex.clamp(0, tabCount - 1),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Обзор мира',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'Очки влияния: ${controller.state.influence} / '
                            '${sim.WorldState.maxInfluence}',
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.72),
                              fontSize: 12,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    TabBar(
                      labelColor: AppColors.text,
                      unselectedLabelColor: AppColors.text.withValues(
                        alpha: 0.54,
                      ),
                      indicatorColor: AppColors.primary,
                      tabs: worldOnly
                          ? const [
                              Tab(text: 'Обзор мира'),
                              Tab(text: 'Рейтинг'),
                              Tab(text: 'Конфликты'),
                              Tab(text: 'Союзы'),
                            ]
                          : const [
                              Tab(text: 'Мои войны'),
                              Tab(text: 'Мировые конфликты'),
                              Tab(text: 'Союзы'),
                              Tab(text: 'Дипломатия'),
                              Tab(text: 'Рейтинг'),
                              Tab(text: 'Мир'),
                            ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: worldOnly
                            ? [
                                WorldDashboardTab(controller: controller),
                                WorldRankingTab(
                                  controller: controller,
                                  onOpenCountry: widget.onOpenCountry,
                                ),
                                WorldConflictsTab(
                                  controller: controller,
                                  mapEnabled: widget.mapEnabled,
                                  onShowOnMap: _showWarOnMap,
                                ),
                                WorldAlliancesTab(
                                  controller: controller,
                                  onShowOnMap: widget.mapEnabled
                                      ? _showAllianceOnMap
                                      : null,
                                ),
                              ]
                            : [
                                _buildMyWarsList(),
                                WorldConflictsTab(
                                  controller: controller,
                                  mapEnabled: widget.mapEnabled,
                                  onShowOnMap: _showWarOnMap,
                                ),
                                WorldAlliancesTab(
                                  controller: controller,
                                  onShowOnMap: widget.mapEnabled
                                      ? _showAllianceOnMap
                                      : null,
                                ),
                                WorldDiplomacyTab(controller: controller),
                                WorldRankingTab(
                                  controller: controller,
                                  onOpenCountry: widget.onOpenCountry,
                                ),
                                WorldDashboardTab(controller: controller),
                              ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMyWarsList() {
    final wars = controller.activeWars;
    final fronts = controller.playerFronts;
    final movements = controller.movementsOf(controller.state.playerCountryId)
      ..sort((a, b) => a.remainingDays.compareTo(b.remainingDays));
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        if (_message != null) ...[
          _MessageBanner(
            message: _message!,
            good: _messageOk,
            onClose: () => setState(() => _message = null),
          ),
          const SizedBox(height: 12),
        ],
        if (wars.isNotEmpty) ...[
          FilledButton.icon(
            onPressed: () => _openWarRoom(wars.first),
            icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
            label: const Text('Открыть штаб войны'),
          ),
          const SizedBox(height: 12),
        ],
        if (fronts.isNotEmpty) ...[
          _buildFrontsSection(fronts),
          const SizedBox(height: 14),
        ],
        if (movements.isNotEmpty) ...[
          _buildMovementSection(movements),
          const SizedBox(height: 14),
        ],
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
  }

  Widget _buildFrontsSection(List<sim.Front> fronts) {
    return _WarSection(
      storageKey: 'fronts',
      title: 'Фронты · ${fronts.length}',
      icon: Icons.flag_outlined,
      initiallyExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final front in fronts) ...[
            _buildFrontCard(front),
            if (front != fronts.last) const Divider(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _buildFrontCard(sim.Front front) {
    final state = controller.state;
    final war = controller.warById(front.warId);
    final enemyId = war?.opponentLeaderOf(front.countryId) ?? '';
    final enemyName = state.countries[enemyId]?.name ?? enemyId;
    final troops = controller.frontTroops(front);
    final targets = controller.frontAttackTargets(front);
    final regions = front.regionIds
        .map((id) => state.regions[id]?.name ?? id)
        .take(3)
        .join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                front.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              front.stance.label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${front.regionIds.length} рег. · ${_num(troops, 1)} тыс. · '
          'доля ${(front.share * 100).round()}% · '
          '${enemyName.isEmpty ? 'без войны' : 'против $enemyName'}',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
        if (regions.isNotEmpty)
          Text(
            regions,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final stance in sim.FrontStance.values)
              ChoiceChip(
                label: Text(stance.label, style: const TextStyle(fontSize: 11)),
                selected: front.stance == stance,
                onSelected: (_) {
                  if (stance == sim.FrontStance.withdraw) {
                    final outcome = controller.retreatFront(front.id);
                    _showMessage(outcome.message, outcome.ok);
                  } else {
                    controller.setFrontStance(front.id, stance);
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                final outcome = controller.reinforceFront(front);
                _showMessage(outcome.message, outcome.ok);
              },
              icon: const Icon(Icons.add_circle_outline, size: 16),
              label: const Text('Усилить'),
            ),
            FilledButton.icon(
              onPressed: targets.isEmpty
                  ? null
                  : () => _openFrontAttack(front, targets),
              icon: const Icon(Icons.gps_fixed, size: 16),
              label: Text(
                targets.isEmpty
                    ? 'Нет целей'
                    : 'Атаковать · целей: ${targets.length}',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openFrontAttack(
    sim.Front front,
    List<sim.RegionState> targets,
  ) async {
    var targetId = targets.first.id;
    var source = sim.frontSourceForTarget(controller.state, front, targetId);
    var maxTroops = source?.troops ?? 0;
    var troops = maxTroops;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) {
          final estimate = controller.frontBattleEstimate(
            front,
            targetId,
            troops,
          );
          final targetRegion = controller.state.regions[targetId];
          final defenderId =
              targetRegion?.controllerId ?? targetRegion?.ownerId ?? '';
          final known =
              defenderId == controller.state.playerCountryId ||
              controller.isIntelRevealed(defenderId);
          return AlertDialog(
            title: const Text('Атака с фронта'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: targetId,
                    decoration: const InputDecoration(
                      labelText: 'Цель',
                      isDense: true,
                    ),
                    items: [
                      for (final target in targets)
                        DropdownMenuItem(
                          value: target.id,
                          child: Text(
                            '${target.name} · ${_num(target.troops, 1)} тыс.',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setLocalState(() {
                        targetId = value;
                        source = sim.frontSourceForTarget(
                          controller.state,
                          front,
                          targetId,
                        );
                        maxTroops = source?.troops ?? 0;
                        troops = maxTroops;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'В атаку: ${_num(troops, 1)} из ${_num(maxTroops, 1)} тыс.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Slider(
                    value: troops.clamp(0.0, maxTroops <= 0 ? 0.1 : maxTroops),
                    min: 0,
                    max: maxTroops <= 0 ? 0.1 : maxTroops,
                    onChanged: maxTroops <= 0
                        ? null
                        : (value) => setLocalState(() => troops = value),
                  ),
                  if (estimate != null) ...[
                    Text(
                      known
                          ? 'Шанс: ${estimate.winChance}% · потери '
                                '~${_num(estimate.attackerLossEstimate, 1)} / '
                                '~${_num(estimate.defenderLossEstimate, 1)} тыс.'
                          : 'Шанс: скрыт — проведите разведку. '
                                'Оценка потерь: '
                                '~${_num(estimate.attackerLossEstimate, 1)} / '
                                '~${_num(estimate.defenderLossEstimate, 1)} тыс.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (estimate.reason != null)
                      Text(
                        estimate.reason!,
                        style: TextStyle(
                          color: AppColors.danger,
                          fontSize: 11,
                        ),
                      ),
                  ] else
                    Text(
                      'У цели нет закреплённых войск фронта.',
                      style: TextStyle(color: AppColors.danger, fontSize: 11),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: estimate == null || !estimate.canAttack
                    ? null
                    : () => Navigator.of(dialogContext).pop(true),
                child: const Text('Атаковать'),
              ),
            ],
          );
        },
      ),
    );
    if (result != true || !mounted) return;
    final outcome = controller.attackFromFront(
      front.id,
      targetId,
      troops: troops,
    );
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  Widget _buildMovementSection(List<sim.ArmyMovement> movements) {
    return _WarSection(
      storageKey: 'movements',
      title: 'Марши · ${movements.length} в пути',
      icon: Icons.route_outlined,
      actionKey: const Key('movements-actions'),
      actions: [
        for (final movement in movements)
          _WarAction(
            'Отменить: ${controller.regionName(movement.originRegionId)} → '
            '${movement.toReserve ? 'резерв' : controller.regionName(movement.destinationRegionId)}',
            () => _confirmCancelMovement(movement),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final movement in movements) ...[
            _buildMovementRow(movement),
            if (movement != movements.last) const Divider(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildMovementRow(sim.ArmyMovement movement) {
    final origin = controller.regionName(movement.originRegionId);
    final destination = movement.toReserve
        ? 'резерв'
        : controller.regionName(movement.destinationRegionId);
    final naval = movement.mode == sim.ArmyMoveMode.naval;
    final label =
        'Марш $origin в $destination, '
        '${_num(movement.troops, 1)} тыс., '
        'осталось ${movement.remainingDays} дн.';
    return Semantics(
      container: true,
      label: label,
      child: Row(
        children: [
          Icon(
            naval ? Icons.directions_boat_outlined : Icons.shield_outlined,
            size: 18,
            color: naval ? AppColors.info : AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$origin → $destination',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${_num(movement.troops, 1)} тыс. · ${movement.mode.label} · '
                  '${movement.remainingDays} дн.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmCancelMovement(sim.ArmyMovement movement) async {
    final origin = controller.regionName(movement.originRegionId);
    final destination = movement.toReserve
        ? 'резерв'
        : controller.regionName(movement.destinationRegionId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Отменить марш?'),
        content: Text(
          'Колонна $origin → $destination повернёт назад. '
          'Войска не исчезнут: они вернутся в $origin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Оставить'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Отменить марш'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final outcome = controller.cancelMovement(movement.id);
    if (outcome.ok) {
      FeedbackService.success();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok);
  }

  void _showWarOnMap(sim.War war) {
    if (!mounted) return;
    Navigator.of(context).pop(MapFocusRequest.war(war));
  }

  Future<void> _openWarRoom(sim.War war) async {
    final focus = await showFullScreenPage<MapFocusRequest>(
      context,
      (context) => WarRoomSheet(
        controller: controller,
        mapEnabled: widget.mapEnabled,
        initialWarId: war.id,
      ),
    );
    if (focus != null && mounted) {
      Navigator.of(context).pop(focus);
    }
  }

  Future<void> _openNegotiation(sim.War war) async {
    controller.openPeaceNegotiation(war.id);
    sim.NegotiationSession? session;
    for (final item in controller.negotiations) {
      if (item.isOpen && item.warId == war.id) {
        session = item;
        break;
      }
    }
    if (session == null || !mounted) return;
    await showNegotiationSheet(
      context,
      controller: controller,
      sessionId: session.id,
    );
  }

  void _showAllianceOnMap(sim.Alliance alliance) {
    if (!mounted) return;
    Navigator.of(context).pop(MapFocusRequest.alliance(alliance));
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
    final navalTargets = controller.isLandlocked
        ? const <sim.StrategicTarget>[]
        : controller.strategicTargets(war.id, sim.StrategicAttackMode.naval);
    final expeditionTargets = controller.strategicTargets(
      war.id,
      sim.StrategicAttackMode.expedition,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.military_tech_outlined,
                color: AppColors.danger,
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
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _ScoreChip(score: score),
              if (widget.mapEnabled) ...[
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => _openWarRoom(war),
                  icon: const Icon(
                    Icons.dashboard_customize_outlined,
                    size: 18,
                  ),
                  tooltip: 'Штаб войны',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: () => showArmyCompositionDialog(
                    context,
                    controller: controller,
                  ),
                  icon: const Icon(Icons.tune, size: 18),
                  tooltip: 'Состав армии',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: () => _showWarOnMap(war),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  tooltip: 'Показать на карте',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
          _WarSection(
            storageKey: 'war-${war.id}-overview',
            title: 'Обзор',
            icon: Icons.info_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (war.casusBelliText.isNotEmpty) ...[
                  Text(
                    'Причина: ${war.casusBelliText}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                if (war.goal != null) ...[
                  Text(
                    'Цель: ${war.goal!.text} · '
                    'прогресс ${controller.warGoalProgress(war.id)}%',
                    style: TextStyle(
                      color: AppColors.warning,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (controller.warGoalProgress(war.id) / 100).clamp(
                        0,
                        1,
                      ),
                      minHeight: 5,
                      backgroundColor: AppColors.text.withValues(alpha: 0.08),
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  'Фронтов: '
                  '${sim.warFrontRegions(controller.state, playerId).length}'
                  ' · до 3 боёв в день; дальние участки снабжаются хуже.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
                if (controller.blockadeAgainst(playerId)?.enemyId ==
                    enemyId) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Морская блокада противника: снабжение −'
                    '${controller.blockadeAgainst(playerId)!.supplyLossPercent}%.',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _WarMetric(label: 'Победы', value: '$victories'),
                    _WarMetric(label: 'Поражения', value: '$defeats'),
                    _WarMetric(label: 'Оккупировано', value: '$occupied'),
                    _WarMetric(label: 'Потеряно', value: '$lost'),
                    _WarMetric(
                      label: 'Снабжение',
                      value:
                          '${sim.warSupplyFor(controller.state, war, playerId).round()}%',
                    ),
                    _WarMetric(
                      label: 'Мораль',
                      value:
                          '${sim.warMoraleFor(controller.state, war, playerId).round()}%',
                    ),
                  ],
                ),
              ],
            ),
          ),
          _buildPowsSection(war, playerSide, enemySide),
          if (navalTargets.isNotEmpty || expeditionTargets.isNotEmpty)
            _WarSection(
              storageKey: 'war-${war.id}-far',
              title: 'Дальний театр',
              icon: Icons.public,
              actionKey: const Key('far-actions'),
              actions: [
                if (navalTargets.isNotEmpty)
                  _WarAction(
                    'Высадка · целей: ${navalTargets.length}',
                    () => _openStrategicAttack(
                      war,
                      sim.StrategicAttackMode.naval,
                    ),
                  ),
                if (expeditionTargets.isNotEmpty)
                  _WarAction(
                    'Экспедиция · целей: ${expeditionTargets.length}',
                    () => _openStrategicAttack(
                      war,
                      sim.StrategicAttackMode.expedition,
                    ),
                  ),
              ],
              child: Text(
                controller.isLandlocked
                    ? 'У вас нет выхода к морю, но можно использовать '
                          'территорию союзника как плацдарм.'
                    : 'Можно высадиться на побережье противника или провести '
                          'экспедицию через территорию союзника.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          _WarSection(
            storageKey: 'war-${war.id}-front',
            title: 'Фронт',
            icon: Icons.flag_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (controller.warFronts.isEmpty)
                  Text(
                    'Линия соприкосновения не найдена: нет общей границы '
                    'или активных боёв. Используй морскую высадку '
                    'и экспедиции.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final front in controller.warFronts.take(6))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.text.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.text.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Text(
                            '${front.name} · ${_num(front.troops, 0)} тыс.',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  'Снабжение '
                  '${sim.warSupplyFor(controller.state, war, playerId).round()}% · '
                  'мораль '
                  '${sim.warMoraleFor(controller.state, war, playerId).round()}% · '
                  'фронтов ${controller.warFronts.length}. '
                  'Снабжение зависит от ресурсов, блокады и хода войны.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          _WarSection(
            storageKey: 'war-${war.id}-peace',
            title: 'Мир',
            icon: Icons.handshake_outlined,
            actionKey: const Key('peace-actions'),
            actions: [
              _WarAction('Мирная конференция', () => _openNegotiation(war)),
              _WarAction(
                'Белый мир',
                () => _runPeace(
                  controller.proposePeace(war.id, sim.PeaceOffer.whitePeace),
                ),
              ),
              _WarAction(
                'Репарации · шанс '
                '${controller.peaceChance(war.id, sim.PeaceOffer.reparations)}%',
                score > 0
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.reparations,
                        ),
                      )
                    : null,
                reason: score > 0
                    ? null
                    : 'Нужен положительный военный счёт',
              ),
              _WarAction(
                'Аннексия · шанс '
                '${controller.peaceChance(war.id, sim.PeaceOffer.annexOccupied)}%',
                score >= 50 && occupied > 0
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.annexOccupied,
                        ),
                      )
                    : null,
                reason: score < 50
                    ? 'Нужен военный счёт 50+'
                    : occupied == 0
                    ? 'Нет занятых регионов для аннексии'
                    : null,
              ),
              _WarAction(
                'Демилитаризация · шанс '
                '${controller.peaceChance(war.id, sim.PeaceOffer.demilitarization)}%',
                score > 20 && playerIsAttacker
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.demilitarization,
                        ),
                      )
                    : null,
                reason: score <= 20
                    ? 'Нужен военный счёт выше 20'
                    : !playerIsAttacker
                    ? 'Доступно только нападающей стороне'
                    : null,
              ),
              _WarAction(
                'Смена режима · шанс '
                '${controller.peaceChance(war.id, sim.PeaceOffer.regimeChange)}%',
                score >= 55 && playerIsAttacker
                    ? () => _runPeace(
                        controller.proposePeace(
                          war.id,
                          sim.PeaceOffer.regimeChange,
                        ),
                      )
                    : null,
                reason: score < 55
                    ? 'Нужен военный счёт 55+'
                    : !playerIsAttacker
                    ? 'Доступно только нападающей стороне'
                    : null,
              ),
              _WarAction(
                'Капитулировать',
                score <= 0
                    ? () => _confirmAndRun(
                        title: 'Капитулировать?',
                        body:
                            'Война завершится поражением. Условия мира '
                            'продолжит противник, а стабильность и легитимность '
                            'пострадают.',
                        confirmLabel: 'Капитулировать',
                        action: () => _runPeace(
                          controller.proposePeace(
                            war.id,
                            sim.PeaceOffer.capitulate,
                          ),
                        ),
                      )
                    : null,
                reason: score <= 0
                    ? null
                    : 'Доступно только при невыгодном счёте войны',
              ),
              _WarAction(
                'Обмен регионами',
                controller.exchangeableRegions(war.id).isNotEmpty
                    ? () => showRegionExchangeDialog(context, controller, war)
                    : null,
              ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _expectedPeace(war),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Один бой за день с каждой стороны. Оккупация даёт 30% '
                  'экономики региона, но растит недовольство. Мир возможен '
                  'в любой момент.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          _WarSection(
            storageKey: 'war-${war.id}-politics',
            title: 'Политический торг',
            icon: Icons.campaign_outlined,
            actionKey: const Key('politics-actions'),
            actions: [
              _WarAction(
                'Потребовать мира · ${sim.ceasefireInfluenceCost} очков влияния · '
                'шанс ${controller.ceasefireChance(war.id)}%',
                controller.state.influence >= sim.ceasefireInfluenceCost
                    ? () =>
                          _runPolitics(war, controller.demandCeasefire(war.id))
                    : null,
                reason:
                    controller.state.influence >= sim.ceasefireInfluenceCost
                    ? null
                    : 'Нужно ${sim.ceasefireInfluenceCost} очков влияния, '
                          'сейчас ${controller.state.influence}',
              ),
              if (controller.mobilizationLevel == sim.MobilizationLevel.none)
                _WarAction(
                  controller.partialMobilizationPlan.available
                      ? 'Частичная мобилизация · '
                            '${_num(controller.partialMobilizationPlan.recruits, 1)} тыс. '
                            'за ${_money(controller.partialMobilizationPlan.cost)}'
                      : 'Частичная мобилизация · недоступна',
                  controller.partialMobilizationPlan.available
                      ? () => _runMobilization(sim.MobilizationLevel.partial)
                      : null,
                  reason: controller.partialMobilizationPlan.available
                      ? null
                      : controller.partialMobilizationPlan.blockReason,
                ),
              if (controller.mobilizationLevel != sim.MobilizationLevel.full)
                _WarAction(
                  controller.mobilizationPlan.available
                      ? 'Всеобщая мобилизация · '
                            '${_num(controller.mobilizationPlan.recruits, 1)} тыс. '
                            'за ${_money(controller.mobilizationPlan.cost)}'
                      : 'Всеобщая мобилизация · недоступна',
                  controller.mobilizationPlan.available
                      ? () => _runMobilization(sim.MobilizationLevel.full)
                      : null,
                  reason: controller.mobilizationPlan.available
                      ? null
                      : controller.mobilizationPlan.blockReason,
                ),
              if (controller.canDemobilize)
                _WarAction('Отменить мобилизацию', _runDemobilization),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _politicsHint(war, playerId),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _mobilizationHint(),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPowsSection(
    sim.War war,
    Set<String> playerSide,
    Set<String> enemySide,
  ) {
    final playerId = controller.state.playerCountryId;
    var takenByUs = 0.0;
    var takenFromUs = 0.0;
    var ourOfficers = 0;
    var theirOfficers = 0;
    final heldCohorts = <sim.PowCohort>[];
    for (final cohort in controller.state.pows) {
      final ours =
          playerSide.contains(cohort.holderId) &&
          enemySide.contains(cohort.originId);
      final theirs =
          enemySide.contains(cohort.holderId) &&
          playerSide.contains(cohort.originId);
      if (ours) {
        takenByUs += cohort.count;
        ourOfficers += cohort.officers;
        if (cohort.holderId == playerId) heldCohorts.add(cohort);
      } else if (theirs) {
        takenFromUs += cohort.count;
        theirOfficers += cohort.officers;
      }
    }
    heldCohorts.sort((a, b) => b.count.compareTo(a.count));
    final improveCost = sim.powImproveCostFor(controller.state, playerId);
    final upkeep = sim.powDailyUpkeepFor(controller.state, playerId);
    final canImprove = controller.state.player.treasury + 1e-9 >= improveCost;
    final canExchange = takenByUs > 0.001 && takenFromUs > 0.001;
    final multi = heldCohorts.length > 1;
    final actions = <_WarAction>[
      for (final cohort in heldCohorts.take(5)) ...[
        _WarAction(
          multi
              ? 'Освободить · '
                    '${controller.state.countries[cohort.originId]?.name ?? cohort.originId}'
              : 'Освободить',
          () => _confirmAndRun(
            title: 'Освободить пленных?',
            body:
                'Пленные вернутся домой и больше не будут стоить казне '
                'содержания, но выкуп за них вы не получите.',
            confirmLabel: 'Освободить',
            action: () => _runPow(controller.releasePows(cohort.originId)),
          ),
          effect: '−${_num(cohort.count, 1)} тыс. пленных у вас',
        ),
        _WarAction(
          multi
              ? 'Выкуп · '
                    '${controller.state.countries[cohort.originId]?.name ?? cohort.originId}'
                    ' за ${_num(sim.powRansomPriceFor(cohort), 1)} млрд'
              : 'Выкуп за ${_num(sim.powRansomPriceFor(cohort), 1)} млрд',
          ((controller.state.countries[cohort.originId]?.treasury ?? 0) +
                      1e-9 >=
                  sim.powRansomPriceFor(cohort))
              ? () => _confirmAndRun(
                  title: 'Получить выкуп?',
                  body:
                      'Пленные вернутся домой, а в казну поступит '
                      '${_num(sim.powRansomPriceFor(cohort), 1)} млрд. '
                      'Пленные больше не будут влиять на переговоры.',
                  confirmLabel: 'Взять выкуп',
                  action: () => _runPow(
                    controller.ransomPows(cohort.originId),
                  ),
                )
              : null,
          reason: ((controller.state.countries[cohort.originId]?.treasury ??
                          0) +
                      1e-9 >=
                  sim.powRansomPriceFor(cohort))
              ? null
              : 'У страны-источника недостаточно денег',
          effect: '+${_num(sim.powRansomPriceFor(cohort), 1)} млрд в казну',
        ),
      ],
      _WarAction(
        'Улучшить условия за ${_num(improveCost, 2)} млрд',
        canImprove ? () => _runPow(controller.improvePowConditions()) : null,
      ),
      if (canExchange)
        _WarAction(
          'Обмен пленными',
          () => showPowExchangeDialog(context, controller, war),
        ),
    ];
    return _WarSection(
      storageKey: 'war-${war.id}-pows',
      title: 'Пленные',
      icon: Icons.groups_2_outlined,
      actionKey: const Key('pow-actions'),
      actions: actions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label:
                'Пленные: мы взяли ${_num(takenByUs, 1)} тыс., '
                'у нас взяли ${_num(takenFromUs, 1)} тыс.',
            child: Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _WarMetric(
                  label: 'Взяли мы',
                  value: '${_num(takenByUs, 1)} тыс.',
                ),
                _WarMetric(
                  label: 'Взяли у нас',
                  value: '${_num(takenFromUs, 1)} тыс.',
                ),
                _WarMetric(label: 'Их офицеры у нас', value: '$ourOfficers'),
                _WarMetric(
                  label: 'Наши офицеры у них',
                  value: '$theirOfficers',
                ),
                _WarMetric(
                  label: 'Давление плена',
                  value:
                      '${controller.state.player.powPressure.toStringAsFixed(0)}%',
                ),
              ],
            ),
          ),
          if (heldCohorts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Содержание: ${_num(upkeep, 2)} млрд/день. '
              'Улучшение условий: ${_num(improveCost, 2)} млрд.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            for (final cohort in heldCohorts.take(5))
              _buildPowCohortRow(cohort),
          ],
          const SizedBox(height: 6),
          Text(
            'Пленные появляются после боёв и не входят в армию. '
            'Содержание стоит денег; плохие условия бьют по репутации, '
            'а свои солдаты в плену давят на стабильность.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPowCohortRow(sim.PowCohort cohort) {
    final origin = controller.state.countries[cohort.originId];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountryFlag(countryId: cohort.originId, width: 22, height: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${origin?.name ?? cohort.originId} · '
                  '${_num(cohort.count, 1)} тыс.',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Состояние ${cohort.condition.toStringAsFixed(0)}% · '
                  'офицеров ${cohort.officers}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _runPow(sim.PowActionResult outcome) {
    if (outcome.ok) {
      FeedbackService.success();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok);
  }

  String _expectedPeace(sim.War war) {
    final best = controller.bestPeaceOffer(war.id);
    if (best == null) return 'Ожидаемые условия мира: нет данных.';
    final (offer, chance) = best;
    final score = controller.warScore(war.id);
    final hint = score > 25
        ? 'Вы диктуете условия.'
        : score < -25
        ? 'Противник диктует условия.'
        : 'Позиции примерно равны.';
    return 'Ожидаемый мир: ${offer.label} · шанс $chance% · '
        'военный счёт $score. $hint';
  }

  String _politicsHint(sim.War war, String playerId) {
    final own = war.isAttackerSide(playerId)
        ? war.condemnedBy
        : war.defenderCondemnedBy;
    final enemy = war.isAttackerSide(playerId)
        ? war.defenderCondemnedBy
        : war.condemnedBy;
    final parts = <String>[];
    if (own.isNotEmpty) {
      parts.add('вашу сторону осудили ${own.length} стр.');
    }
    if (enemy.isNotEmpty) {
      parts.add('противника осудили ${enemy.length} стр.');
    }
    final enemyMobilization = controller
        .state
        .countries[war.opponentLeaderOf(playerId)]
        ?.mobilization;
    if (enemyMobilization != null && enemyMobilization.isActive) {
      parts.add('у противника ${enemyMobilization.label.toLowerCase()}');
    }
    if (parts.isEmpty) {
      return 'Требование мира опирается на ваше влияние, ход войны и '
          'отношения. Противник может согласиться, отказать или выставить '
          'условия по территориям.';
    }
    return 'Международная реакция: ${parts.join(', ')}. Осуждение противника '
        'повышает шанс мира и репараций.';
  }

  Future<void> _runPolitics(sim.War war, sim.WarPoliticsOutcome outcome) async {
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
    final decision = outcome.decision;
    if (outcome.accepted || decision == null || !mounted) return;
    final fromId = outcome.decisionBy.isNotEmpty
        ? outcome.decisionBy
        : war.opponentLeaderOf(controller.state.playerCountryId);
    await showOfficialLetterDialog(
      context,
      state: controller.state,
      fromCountryId: fromId,
      title: 'Требование отвергнуто',
      body:
          'Мы получили ваше требование прекратить огонь, но вынуждены '
          'отказать. ${outcome.message}',
      decision: decision,
      rejectedLabel: 'Решение: требование отклонено.',
    );
  }

  String _mobilizationHint() {
    final level = controller.mobilizationLevel;
    final player = controller.state.player;
    if (level.isActive) {
      final growth = (level.growthPenalty * 100).toStringAsFixed(1);
      final spending = (level.spendingShare * 100).toStringAsFixed(1);
      return '${level.label}: призвано '
          '${_num(player.mobilizationRaised, 1)} тыс. '
          'Экономика: −$growth% роста ВВП в год, +$spending% ВВП расходов. '
          'Отмена вернёт солдат к мирной жизни и снимет нагрузку.';
    }
    final partial = controller.partialMobilizationPlan;
    final full = controller.mobilizationPlan;
    final parts = <String>[];
    if (partial.available) {
      parts.add(
        'частичная: ${_num(partial.recruits, 1)} тыс. за '
        '${_money(partial.cost)}, стабильность −'
        '${partial.stabilityCost.toStringAsFixed(0)}',
      );
    } else if (partial.blockReason != null) {
      parts.add('частичная: ${partial.blockReason}');
    }
    if (full.available) {
      parts.add(
        'всеобщая: ${_num(full.recruits, 1)} тыс. за '
        '${_money(full.cost)}, стабильность −'
        '${full.stabilityCost.toStringAsFixed(0)}',
      );
    } else if (full.blockReason != null) {
      parts.add('всеобщая: ${full.blockReason}');
    }
    return parts.join(' · ');
  }

  Future<void> _runMobilization(sim.MobilizationLevel target) async {
    final plan = target == sim.MobilizationLevel.partial
        ? controller.partialMobilizationPlan
        : controller.mobilizationPlan;
    if (!plan.available) return;
    final ok = await _confirmAction(
      title: '${target.label}?',
      body:
          'В армию будет призвано ${_num(plan.recruits, 1)} тыс. солдат '
          'за ${_money(plan.cost)}. Стабильность снизится на '
          '${plan.stabilityCost.toStringAsFixed(0)}.',
      confirmLabel: 'Мобилизовать',
    );
    if (!ok || !mounted) return;
    controller.mobilize(target: target);
    _showMessage(
      '${target.label}: в армию призвано '
      '${_num(plan.recruits, 1)} тыс. солдат.',
      true,
    );
  }

  Future<void> _confirmAndRun({
    required String title,
    required String body,
    required String confirmLabel,
    required VoidCallback action,
  }) async {
    final ok = await _confirmAction(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
    );
    if (!ok || !mounted) return;
    action();
  }

  Future<bool> _confirmAction({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _runDemobilization() {
    controller.demobilize();
    _showMessage(
      'Мобилизация отменена. Экономическая нагрузка снята, '
      'солдаты возвращаются к мирной жизни.',
      true,
    );
  }

  Future<void> _openStrategicAttack(
    sim.War war,
    sim.StrategicAttackMode mode,
  ) async {
    final outcome = await showDialog<sim.StrategicAttackOutcome>(
      context: context,
      useRootNavigator: true,
      builder: (context) =>
          StrategicAttackDialog(controller: controller, war: war, mode: mode),
    );
    if (outcome == null || !mounted) return;
    if (outcome.ok && outcome.accepted) {
      FeedbackService.war();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  void _runPeace(sim.PeaceOutcome outcome) {
    if (outcome.ok && outcome.accepted) {
      FeedbackService.success();
    } else {
      FeedbackService.warning();
    }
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
        duration: AppSettings.instance.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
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
        ? AppColors.positive
        : score < -10
        ? AppColors.danger
        : AppColors.text.withValues(alpha: 0.72);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Военный счёт: ${score > 0 ? '+' : ''}$score',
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
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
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

class _WarAction {
  const _WarAction(
    this.label,
    this.onPressed, {
    this.effect,
    this.reason,
  });

  final String label;

  /// `null` — действие недоступно, но видно в списке.
  final VoidCallback? onPressed;

  /// Короткий эффект действия (цена, результат).
  final String? effect;

  /// Причина, по которой действие недоступно.
  final String? reason;
}

class _WarSection extends StatelessWidget {
  const _WarSection({
    required this.storageKey,
    required this.title,
    required this.icon,
    required this.child,
    this.actions = const [],
    this.actionKey,
    this.initiallyExpanded = false,
  });

  final String storageKey;
  final String title;
  final IconData icon;
  final Widget child;
  final List<_WarAction> actions;
  final Key? actionKey;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.028),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeyedSubtree(
              key: actionKey ??
                  PageStorageKey<String>('$storageKey|$initiallyExpanded'),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SectionTitle(title, overflow: TextOverflow.ellipsis),
                  ),
                  if (actions.isNotEmpty)
                    Text(
                      'Действия: ${actions.length}',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final action in actions)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 150,
                        maxWidth: 280,
                      ),
                      child: OutlinedButton(
                        onPressed: action.onPressed,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              action.label,
                              style: const TextStyle(fontSize: 11),
                            ),
                            if (action.effect != null)
                              Text(
                                action.effect!,
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 11,
                                ),
                              ),
                            if (action.onPressed == null &&
                                action.reason != null)
                              Text(
                                action.reason!,
                                style: TextStyle(
                                  color: AppColors.warning,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.overflow});

  final String text;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) =>
      UiSectionTitle(text, overflow: overflow);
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
    final color = good ? AppColors.positive : AppColors.danger;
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
        color: AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

DateTime _dateForDay(int day) =>
    sim.WorldState.startDate.add(Duration(days: day));

String _num(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  final parts = text.split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return parts.length > 1 ? '$integer,${parts[1]}' : integer;
}

String _money(double value) => formatMoney(value);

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
