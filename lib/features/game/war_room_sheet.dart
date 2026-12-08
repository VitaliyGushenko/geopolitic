import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../map/map_focus.dart';
import '../war/pow_exchange_dialog.dart';
import '../war/region_exchange_dialog.dart';
import '../diplomacy/negotiation_sheet.dart';

/// Штаб войны: фронты, мир, союзники и хроника в одном окне.
class WarRoomSheet extends StatefulWidget {
  const WarRoomSheet({
    super.key,
    required this.controller,
    this.mapEnabled = false,
    this.initialWarId,
  });

  final GameController controller;

  /// Можно ли вернуть запрос карте.
  final bool mapEnabled;
  final String? initialWarId;

  @override
  State<WarRoomSheet> createState() => _WarRoomSheetState();
}

class _WarRoomSheetState extends State<WarRoomSheet> {
  String? _warId;
  String? _message;
  bool _messageOk = true;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _warId = widget.initialWarId;
  }

  sim.War? get _war {
    final wars = controller.activeWars;
    if (wars.isEmpty) return null;
    for (final war in wars) {
      if (war.id == _warId) return war;
    }
    return wars.first;
  }

  void _showMessage(String message, bool good) {
    setState(() {
      _message = message;
      _messageOk = good;
    });
  }

  void _onMap(sim.War war) {
    if (!widget.mapEnabled) {
      _showMessage('Карта доступна из игрового экрана.', false);
      return;
    }
    Navigator.of(context).pop(MapFocusRequest.war(war));
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final war = _war;
              if (war == null) {
                return _emptyState(context);
              }
              final wars = controller.activeWars;
              return DefaultTabController(
                length: 4,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    _handle(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 10, 0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Штаб войны',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close),
                            tooltip: 'Закрыть',
                          ),
                        ],
                      ),
                    ),
                    if (wars.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                        child: DropdownButtonFormField<String>(
                          initialValue: war.id,
                          decoration: const InputDecoration(
                            labelText: 'Война',
                            isDense: true,
                          ),
                          items: [
                            for (final item in wars)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  controller
                                          .state
                                          .countries[item.defenderId]
                                          ?.name ??
                                      item.defenderId,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _warId = value);
                          },
                        ),
                      ),
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                        child: _MessageBanner(
                          message: _message!,
                          good: _messageOk,
                          onClose: () => setState(() => _message = null),
                        ),
                      ),
                    _summary(war),
                    TabBar(
                      labelColor: AppColors.text,
                      unselectedLabelColor: Colors.grey,
                      indicatorColor: Color(0xFF3D5AFE),
                      tabs: [
                        Tab(text: 'Фронты'),
                        Tab(text: 'Мир'),
                        Tab(text: 'Союзники'),
                        Tab(text: 'Хроника'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _frontsTab(war),
                          _peaceTab(war),
                          _alliesTab(war),
                          _chronicleTab(war),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 16),
        _handle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Штаб войны',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Expanded(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Активных войн нет. Объявить войну можно в карточке '
                'чужой страны, если есть общая граница.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: 44,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.text.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }

  Widget _summary(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final enemyId = war.opponentLeaderOf(playerId);
    final enemyName = controller.state.countries[enemyId]?.name ?? enemyId;
    final score = controller.warScore(war.id);
    final progress = controller.warGoalProgress(war.id);
    final supply = sim.warSupplyFor(controller.state, war, playerId).round();
    final morale = sim.warMoraleFor(controller.state, war, playerId).round();
    final days = controller.state.day - war.startDay;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Против: $enemyName · $days дн.',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (widget.mapEnabled)
                IconButton(
                  onPressed: () => _onMap(war),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  tooltip: 'На карте',
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _chip(
                'Счёт $score',
                score >= 0 ? AppColors.positive : AppColors.danger,
              ),
              _chip(
                'Снабжение $supply%',
                AppColors.text.withValues(alpha: 0.6),
              ),
              _chip('Мораль $morale%', AppColors.text.withValues(alpha: 0.6)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: (progress / 100).clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: AppColors.text.withValues(alpha: 0.08),
                    color: const Color(0xFFB26A00),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Цель $progress%',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // --- Фронты ---------------------------------------------------------------

  Widget _frontsTab(sim.War war) {
    final fronts = controller.playerFronts
        .where((front) => front.warId == war.id)
        .toList(growable: false);
    final movements = controller.movementsOf(controller.state.playerCountryId)
      ..sort((a, b) => a.remainingDays.compareTo(b.remainingDays));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        if (fronts.isEmpty)
          _emptyCard(
            'Фронтов нет',
            'Сформируйте фронт на карте: выберите свои регионы у линии '
                'соприкосновения и нажмите «Фронт».',
            action: widget.mapEnabled
                ? FilledButton.icon(
                    onPressed: () => _onMap(war),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Открыть карту'),
                  )
                : null,
          )
        else
          for (final front in fronts) ...[
            _frontCard(war, front),
            const SizedBox(height: 10),
          ],
        if (movements.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Марши · ${movements.length}',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          for (final movement in movements.take(6)) _movementRow(movement),
        ],
      ],
    );
  }

  Widget _frontCard(sim.War war, sim.Front front) {
    final state = controller.state;
    final troops = controller.frontTroops(front);
    final targets = controller.frontAttackTargets(front);
    final regions = front.regionIds
        .map((id) => state.regions[id]?.name ?? id)
        .take(3)
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  front.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                front.stance.label,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.55),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${front.regionIds.length} рег. · ${_num(troops, 1)} тыс. · '
            '${targets.isEmpty ? 'нет целей' : 'целей ${targets.length}'}',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          if (regions.isNotEmpty)
            Text(
              regions,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final stance in sim.FrontStance.values)
                ChoiceChip(
                  label: Text(
                    stance.label,
                    style: const TextStyle(fontSize: 11),
                  ),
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
                      : 'Атаковать · ${targets.length}',
                ),
              ),
            ],
          ),
        ],
      ),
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
                  if (estimate != null)
                    Text(
                      'Шанс: ${estimate.winChance}% · потери '
                      '~${_num(estimate.attackerLossEstimate, 1)} / '
                      '~${_num(estimate.defenderLossEstimate, 1)} тыс.',
                      style: const TextStyle(fontSize: 12),
                    )
                  else
                    const Text(
                      'У цели нет закреплённых войск фронта.',
                      style: TextStyle(color: Color(0xFFC0392B), fontSize: 11),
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

  // --- Мир ------------------------------------------------------------------

  Widget _peaceTab(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final playerIsAttacker = war.isAttackerSide(playerId);
    final score = controller.warScore(war.id);
    final best = controller.bestPeaceOffer(war.id);
    final exchangeable = controller.exchangeableRegions(war.id);
    final offers = <(String, sim.PeaceOffer, bool)>[
      ('Белый мир', sim.PeaceOffer.whitePeace, true),
      ('Репарации', sim.PeaceOffer.reparations, score > 0),
      (
        'Аннексия',
        sim.PeaceOffer.annexOccupied,
        score >= 50 && controller.annexableRegions(war.id).isNotEmpty,
      ),
      (
        'Демилитаризация',
        sim.PeaceOffer.demilitarization,
        score > 20 && playerIsAttacker,
      ),
      (
        'Смена режима',
        sim.PeaceOffer.regimeChange,
        score >= 55 && playerIsAttacker,
      ),
      ('Капитулировать', sim.PeaceOffer.capitulate, score <= 0),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _sectionTitle('Ожидаемый мир'),
        Text(
          best == null
              ? 'Нет данных.'
              : '${best.$1.label} · шанс ${best.$2}% · счёт $score',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.65),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => _openPeaceConference(war),
          icon: const Icon(Icons.handshake_outlined, size: 18),
          label: const Text('Мирная конференция'),
        ),
        const SizedBox(height: 12),
        _sectionTitle('Предложить условия'),
        for (final offer in offers)
          _offerRow(
            label: offer.$1,
            chance: controller.peaceChance(war.id, offer.$2),
            enabled: offer.$3,
            onTap: () => _proposePeace(war, offer.$2),
          ),
        if (exchangeable.isNotEmpty)
          _actionRow(
            'Обмен регионами · доступно ${exchangeable.length}',
            true,
            () => showRegionExchangeDialog(context, controller, war),
          ),
        const SizedBox(height: 14),
        _sectionTitle('Политика и пленные'),
        _actionRow(
          'Потребовать мира · ${sim.ceasefireInfluenceCost} влияния · '
          'шанс ${controller.ceasefireChance(war.id)}%',
          controller.state.influence >= sim.ceasefireInfluenceCost,
          () {
            final outcome = controller.demandCeasefire(war.id);
            _showMessage(outcome.message, outcome.ok && outcome.accepted);
          },
        ),
        _actionRow(
          'Обмен пленными',
          true,
          () => showPowExchangeDialog(context, controller, war),
        ),
        const SizedBox(height: 14),
        _sectionTitle('Мобилизация'),
        Text(
          controller.mobilizationLevel.isActive
              ? '${controller.mobilizationLevel.label}: '
                    '${_num(controller.state.player.mobilizationRaised, 1)} тыс.'
              : 'Мобилизация не объявлена.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.6),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (controller.mobilizationLevel == sim.MobilizationLevel.none)
              OutlinedButton(
                onPressed: controller.partialMobilizationPlan.available
                    ? () => controller.mobilize(
                        target: sim.MobilizationLevel.partial,
                      )
                    : null,
                child: const Text('Частичная'),
              ),
            if (controller.mobilizationLevel != sim.MobilizationLevel.full)
              OutlinedButton(
                onPressed: controller.mobilizationPlan.available
                    ? () => controller.mobilize(
                        target: sim.MobilizationLevel.full,
                      )
                    : null,
                child: const Text('Всеобщая'),
              ),
            if (controller.canDemobilize)
              OutlinedButton(
                onPressed: controller.demobilize,
                child: const Text('Отменить'),
              ),
          ],
        ),
      ],
    );
  }

  void _proposePeace(sim.War war, sim.PeaceOffer offer) {
    final outcome = controller.proposePeace(war.id, offer);
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  Future<void> _openPeaceConference(sim.War war) async {
    controller.openPeaceNegotiation(war.id);
    sim.NegotiationSession? session;
    for (final item in controller.negotiations) {
      if (item.isOpen && item.warId == war.id) {
        session = item;
        break;
      }
    }
    if (session == null) {
      _showMessage('Не удалось открыть переговоры.', false);
      return;
    }
    await showNegotiationSheet(
      context,
      controller: controller,
      sessionId: session.id,
    );
  }

  // --- Союзники -------------------------------------------------------------

  Widget _alliesTab(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final side = war.sideOf(playerId);
    final enemies = war.sideOf(war.opponentLeaderOf(playerId));
    final allies = side.where((id) => id != playerId).toList(growable: false);
    final ownAlliance = controller.state.alliances
        .where(
          (alliance) =>
              alliance.type == sim.AllianceType.military &&
              alliance.involves(playerId),
        )
        .toList(growable: false);
    final candidates = <String>{};
    for (final alliance in ownAlliance) {
      for (final member in alliance.members) {
        if (member == playerId || war.involves(member)) continue;
        candidates.add(member);
      }
    }
    final sortedCandidates = candidates.toList()
      ..sort(
        (a, b) => controller
            .allyCallChance(war.id, b)
            .compareTo(controller.allyCallChance(war.id, a)),
      );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        if (controller.warCouncilFor(war.id) != null) ...[
          _councilCard(war),
          const SizedBox(height: 14),
        ],
        _sectionTitle('Ваша сторона'),
        for (final id in [playerId, ...allies])
          _countryRow(id, war: war, highlight: id == playerId),
        const SizedBox(height: 14),
        _sectionTitle('Противник'),
        for (final id in enemies) _countryRow(id, war: war, hostile: true),
        if (sortedCandidates.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('Можно позвать'),
          for (final id in sortedCandidates)
            _actionRow(
              '${controller.state.countries[id]?.name ?? id} · '
              'шанс ${controller.allyCallChance(war.id, id)}%',
              true,
              () {
                final outcome = controller.callAllyToWar(war.id, id);
                _showMessage(outcome.message, outcome.ok);
              },
            ),
        ],
      ],
    );
  }

  Widget _councilCard(sim.War war) {
    final council = controller.warCouncilFor(war.id);
    if (council == null) return const SizedBox.shrink();
    final shares = controller.warContributionShares(war.id);
    final members = [...council.members]
      ..sort((a, b) => (shares[b] ?? 0).compareTo(shares[a] ?? 0));
    final goalVotes = council.goalVotes.values.where((value) => value).length;
    final peaceVotes = council.peaceVotes.values.where((value) => value).length;
    final peaceApproved = controller.councilPeaceApproved(war.id);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Военный совет',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            council.goalText.isEmpty ? 'Цель не согласована' : council.goalText,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Цель: $goalVotes/${council.members.length} · '
            'мир: $peaceVotes/${council.members.length}'
            '${peaceApproved ? ' · согласован' : ' · не согласован'}',
            style: TextStyle(
              color: peaceApproved ? AppColors.positive : AppColors.danger,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<sim.WarGoalType>(
            initialValue: council.goalType,
            decoration: const InputDecoration(
              labelText: 'Совместная цель',
              isDense: true,
            ),
            items: [
              for (final type in sim.WarGoalType.values)
                DropdownMenuItem(
                  value: type,
                  child: Text(type.label, style: const TextStyle(fontSize: 11)),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              controller.proposeWarGoal(
                council.id,
                value,
                regionId: war.goal?.regionId ?? '',
              );
            },
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                onPressed: () =>
                    controller.voteWarGoal(council.id, true),
                child: const Text('За цель'),
              ),
              OutlinedButton(
                onPressed: () =>
                    controller.voteCouncilPeace(council.id, true),
                child: const Text('Согласовать мир'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Вклад',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      controller.state.countries[member]?.name ?? member,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  Text(
                    '${((shares[member] ?? 0) * 100).round()}%',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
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

  Widget _countryRow(
    String id, {
    required sim.War war,
    bool highlight = false,
    bool hostile = false,
  }) {
    final country = controller.state.countries[id];
    final inWar = war.sideOf(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CountryFlag(countryId: id, width: 26, height: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              country?.name ?? id,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: hostile ? AppColors.danger : AppColors.text,
              ),
            ),
          ),
          Text(
            '${_num(country?.army ?? 0, 0)} тыс.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          if (inWar.length > 1) ...[
            const SizedBox(width: 8),
            Text(
              'союзники: ${inWar.length - 1}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Хроника --------------------------------------------------------------

  Widget _chronicleTab(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final playerIsAttacker = war.isAttackerSide(playerId);
    final victories = playerIsAttacker
        ? war.attackerVictories
        : war.defenderVictories;
    final defeats = playerIsAttacker
        ? war.defenderVictories
        : war.attackerVictories;
    final losses = playerIsAttacker ? war.attackerLosses : war.defenderLosses;
    final enemyLosses = playerIsAttacker
        ? war.defenderLosses
        : war.attackerLosses;
    final battles = war.battles.take(12).toList(growable: false);
    final decisions = controller.state.aiDecisions
        .where(
          (record) =>
              record.action == 'war' ||
              record.action == 'peace' ||
              record.action == 'condemn',
        )
        .take(10)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _sectionTitle('Итоги'),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _metric('Победы', '$victories'),
            _metric('Поражения', '$defeats'),
            _metric('Ваши потери', '${_num(losses, 1)} тыс.'),
            _metric('Потери врага', '${_num(enemyLosses, 1)} тыс.'),
            _metric('Пленные', '${_num(war.totalPrisonersTaken, 1)} тыс.'),
          ],
        ),
        const SizedBox(height: 14),
        _sectionTitle('Последние бои'),
        if (battles.isEmpty)
          Text(
            'Боёв ещё не было.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          )
        else
          for (final battle in battles) _battleRow(battle, war: war),
        const SizedBox(height: 14),
        _sectionTitle('Решения ИИ'),
        if (decisions.isEmpty)
          Text(
            'Решений по войне пока нет.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          )
        else
          for (final record in decisions)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'День ${record.day}: ${record.summary}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
            ),
      ],
    );
  }

  Widget _battleRow(sim.WarBattle battle, {required sim.War war}) {
    final playerId = controller.state.playerCountryId;
    final weAttacked = battle.attackerId == playerId;
    final won = weAttacked ? battle.success : !battle.success;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            won ? Icons.check_circle_outline : Icons.cancel_outlined,
            size: 16,
            color: won ? AppColors.positive : AppColors.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'День ${battle.day} · ${battle.regionName} · '
              '${weAttacked ? 'наша атака' : 'атака врага'}',
              style: const TextStyle(fontSize: 11),
            ),
          ),
          Text(
            '${_num(battle.attackerLoss, 1)} / '
            '${_num(battle.defenderLoss, 1)} тыс.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // --- Общие виджеты --------------------------------------------------------

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.45),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _offerRow({
    required String label,
    required int chance,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return _actionRow('$label · шанс $chance%', enabled, onTap);
  }

  Widget _actionRow(String label, bool enabled, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: enabled ? onTap : null,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        Text(
          label,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.5),
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Widget _movementRow(sim.ArmyMovement movement) {
    final origin = controller.regionName(movement.originRegionId);
    final destination = movement.toReserve
        ? 'резерв'
        : controller.regionName(movement.destinationRegionId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            movement.mode == sim.ArmyMoveMode.naval
                ? Icons.directions_boat_outlined
                : Icons.route_outlined,
            size: 16,
            color: AppColors.text.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$origin → $destination · ${_num(movement.troops, 1)} тыс.',
              style: const TextStyle(fontSize: 11),
            ),
          ),
          Text(
            '${movement.remainingDays} дн.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String title, String body, {Widget? action}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
              height: 1.35,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 8), action],
        ],
      ),
    );
  }
}

String _num(double value, [int digits = 1]) {
  return value.toStringAsFixed(digits);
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            good ? Icons.check_circle_outline : Icons.error_outline,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(fontSize: 11, color: color)),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 14),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
