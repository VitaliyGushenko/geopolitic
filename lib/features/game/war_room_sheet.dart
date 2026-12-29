import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';
import '../map/map_focus.dart';
import '../war/pow_exchange_dialog.dart';
import '../war/region_exchange_dialog.dart';
import '../war/strategic_attack_dialog.dart';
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

enum _WarRoomTab {
  fronts('Фронты', Icons.account_tree_outlined),
  peace('Переговоры', Icons.handshake_outlined),
  allies('Союзники', Icons.groups_outlined),
  chronicle('Хроника', Icons.history);

  const _WarRoomTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _WarRoomSheetState extends State<WarRoomSheet> {
  String? _warId;
  String? _message;
  bool _messageOk = true;
  _WarRoomTab _tab = _WarRoomTab.fronts;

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
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface),
        child: SafeArea(
          top: true,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final war = _war;
              if (war == null) {
                return _emptyState(context);
              }
              final wars = controller.activeWars;
              return LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  return Column(
                    children: [
                      const SizedBox(height: 8),
                      _handle(),
                      _topBar(war, wars, wide: wide),
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: _MessageBanner(
                            message: _message!,
                            good: _messageOk,
                            onClose: () => setState(() => _message = null),
                          ),
                        ),
                      Expanded(
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _wideRail(war, wars),
                                  VerticalDivider(
                                    width: 1,
                                    thickness: 1,
                                    color: AppColors.border,
                                  ),
                                  Expanded(child: _tabBody(war)),
                                ],
                              )
                            : Column(
                                children: [
                                  _narrowTabStrip(),
                                  Expanded(child: _tabBody(war)),
                                ],
                              ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tabBody(sim.War war) {
    return KeyedSubtree(
      key: ValueKey(_tab),
      child: switch (_tab) {
        _WarRoomTab.fronts => _frontsTab(war),
        _WarRoomTab.peace => _peaceTab(war),
        _WarRoomTab.allies => _alliesTab(war),
        _WarRoomTab.chronicle => _chronicleTab(war),
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        _handle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Штаб войны',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                tooltip: 'Закрыть',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(20),
              constraints: const BoxConstraints(maxWidth: 420),
              decoration: _cardDecoration(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 32,
                    color: AppColors.text.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Активных войн нет',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Объявить войну можно в карточке чужой страны, '
                    'если есть общая граница.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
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

  Widget _topBar(sim.War war, List<sim.War> wars, {required bool wide}) {
    final playerId = controller.state.playerCountryId;
    final enemyId = war.opponentLeaderOf(playerId);
    final enemyName = controller.state.countries[enemyId]?.name ?? enemyId;
    final score = controller.warScore(war.id);
    final supply = sim.warSupplyFor(controller.state, war, playerId).round();
    final morale = sim.warMoraleFor(controller.state, war, playerId).round();
    final progress = controller.warGoalProgress(war.id);
    final days = controller.state.day - war.startDay;
    final chips = [
      _chip('Счёт $score', score >= 0 ? AppColors.positive : AppColors.danger),
      _chip('Снабжение $supply%', AppColors.text.withValues(alpha: 0.6)),
      _chip('Мораль $morale%', AppColors.text.withValues(alpha: 0.6)),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Штаб войны',
                style: TextStyle(
                  fontSize: wide ? 19 : 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'против $enemyName · $days дн.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.58),
                    fontSize: 12,
                  ),
                ),
              ),
              if (!wide && wars.length > 1) _warPicker(wars, war),
              if (widget.mapEnabled)
                IconButton(
                  onPressed: () => _onMap(war),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  tooltip: 'На карте',
                  visualDensity: VisualDensity.compact,
                ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                tooltip: 'Закрыть',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (!wide) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 6, runSpacing: 4, children: chips),
            ),
          ],
          const SizedBox(height: 6),
          _goalBar(progress),
        ],
      ),
    );
  }

  Widget _goalBar(int progress) {
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (progress / 100).clamp(0, 1),
              minHeight: 4,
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
    );
  }

  Widget _warPicker(List<sim.War> wars, sim.War current) {
    return PopupMenuButton<String>(
      tooltip: 'Выбрать войну',
      icon: const Icon(Icons.swap_horiz, size: 18),
      onSelected: (value) => setState(() => _warId = value),
      itemBuilder: (context) => [
        for (final item in wars)
          CheckedPopupMenuItem<String>(
            value: item.id,
            checked: item.id == current.id,
            child: Text(
              controller.state.countries[item.defenderId]?.name ??
                  item.defenderId,
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _wideRail(sim.War war, List<sim.War> wars) {
    return Container(
      width: 276,
      color: AppColors.surfaceAlt.withValues(alpha: 0.35),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          if (wars.length > 1) ...[
            DropdownButtonFormField<String>(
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
                      controller.state.countries[item.defenderId]?.name ??
                          item.defenderId,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _warId = value);
              },
            ),
            const SizedBox(height: 12),
          ],
          _railSummary(war),
          const SizedBox(height: 12),
          SegmentedTabs(
            vertical: true,
            tabs: [
              for (final tab in _WarRoomTab.values)
                UiTab(tab.label, icon: tab.icon),
            ],
            selectedIndex: _WarRoomTab.values.indexOf(_tab),
            onSelected: (index) =>
                setState(() => _tab = _WarRoomTab.values[index]),
          ),
        ],
      ),
    );
  }

  Widget _railSummary(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final score = controller.warScore(war.id);
    final progress = controller.warGoalProgress(war.id);
    final supply = sim.warSupplyFor(controller.state, war, playerId).round();
    final morale = sim.warMoraleFor(controller.state, war, playerId).round();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ВОЕННАЯ СВОДКА',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.42),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 8),
          _statLine(
            'Военный счёт',
            '$score',
            score >= 0 ? AppColors.positive : AppColors.danger,
          ),
          _statLine('Снабжение', '$supply%'),
          _statLine('Мораль', '$morale%'),
          const SizedBox(height: 8),
          _goalBar(progress),
        ],
      ),
    );
  }

  Widget _statLine(String label, String value, [Color? valueColor]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.55),
                fontSize: 11,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? AppColors.text,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _narrowTabStrip() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: SegmentedTabs(
        dense: true,
        tabs: [
          for (final tab in _WarRoomTab.values)
            UiTab(tab.label, icon: tab.icon),
        ],
        selectedIndex: _WarRoomTab.values.indexOf(_tab),
        onSelected: (index) => setState(() => _tab = _WarRoomTab.values[index]),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.text.withValues(alpha: 0.035),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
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
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Раскладывает карточки в колонки по доступной ширине.
  Widget _responsiveGrid(
    List<Widget> children, {
    double minItemWidth = 260,
    double spacing = 10,
  }) {
    return UiResponsiveGrid(
      minItemWidth: minItemWidth,
      spacing: spacing,
      children: children,
    );
  }

  Widget _actionTile({
    required String title,
    String? subtitle,
    IconData? icon,
    bool enabled = true,
    String? badge,
    Color? badgeColor,
    VoidCallback? onTap,
  }) {
    final foreground = enabled
        ? AppColors.text
        : AppColors.text.withValues(alpha: 0.4);
    return Opacity(
      opacity: enabled ? 1 : 0.62,
      child: Material(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 17,
                    color: foreground.withValues(alpha: 0.65),
                  ),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.text.withValues(
                              alpha: enabled ? 0.5 : 0.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 8),
                  _chip(
                    badge,
                    badgeColor ?? AppColors.text.withValues(alpha: 0.6),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _offerIcon(sim.PeaceOffer offer) {
    return switch (offer) {
      sim.PeaceOffer.whitePeace => Icons.handshake_outlined,
      sim.PeaceOffer.reparations => Icons.payments_outlined,
      sim.PeaceOffer.annexOccupied => Icons.map_outlined,
      sim.PeaceOffer.regionExchange => Icons.swap_horiz,
      sim.PeaceOffer.prisonerExchange => Icons.groups_outlined,
      sim.PeaceOffer.demilitarization => Icons.shield_outlined,
      sim.PeaceOffer.regimeChange => Icons.swap_vert,
      sim.PeaceOffer.capitulate => Icons.flag_outlined,
    };
  }

  Color _chanceColor(int chance) {
    if (chance >= 60) return AppColors.positive;
    if (chance >= 30) return AppColors.warning;
    return AppColors.danger;
  }

  // --- Фронты ---------------------------------------------------------------

  Widget _frontsTab(sim.War war) {
    final fronts = controller.playerFronts
        .where((front) => front.warId == war.id)
        .toList(growable: false);
    final movements = controller.movementsOf(controller.state.playerCountryId)
      ..sort((a, b) => a.remainingDays.compareTo(b.remainingDays));
    final navalTargets = controller.isLandlocked
        ? const <sim.StrategicTarget>[]
        : controller.strategicTargets(war.id, sim.StrategicAttackMode.naval);
    final expeditionTargets = controller.strategicTargets(
      war.id,
      sim.StrategicAttackMode.expedition,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        _sectionTitle(fronts.isEmpty ? 'Фронты' : 'Фронты · ${fronts.length}'),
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
          _responsiveGrid([
            for (final front in fronts) _frontCard(war, front),
          ], minItemWidth: 360),
        if (navalTargets.isNotEmpty || expeditionTargets.isNotEmpty) ...[
          const SizedBox(height: 18),
          _sectionTitle('Дальний театр'),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  controller.isLandlocked
                      ? 'У вас нет выхода к морю, но можно использовать '
                            'территорию союзника как плацдарм.'
                      : 'Можно высадиться на побережье противника или '
                            'провести экспедицию через территорию союзника.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (navalTargets.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () => _openStrategicAttack(
                          war,
                          sim.StrategicAttackMode.naval,
                        ),
                        icon: const Icon(
                          Icons.directions_boat_outlined,
                          size: 16,
                        ),
                        label: Text('Высадка · целей: ${navalTargets.length}'),
                      ),
                    if (expeditionTargets.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _openStrategicAttack(
                          war,
                          sim.StrategicAttackMode.expedition,
                        ),
                        icon: const Icon(Icons.route_outlined, size: 16),
                        label: Text(
                          'Экспедиция · целей: ${expeditionTargets.length}',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (movements.isNotEmpty) ...[
          const SizedBox(height: 18),
          _sectionTitle('Марши · ${movements.length}'),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: _cardDecoration(),
            child: Column(
              children: [
                for (final movement in movements.take(8))
                  _movementRow(movement),
              ],
            ),
          ),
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
      decoration: _cardDecoration(),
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
            'доля ${(front.share * 100).round()}% · '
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
                      : 'Атаковать · целей: ${targets.length}',
                ),
              ),
            ],
          ),
        ],
      ),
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
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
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
                  if (estimate != null)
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

  Widget _postWarCard(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final occupied = controller.state.regions.values
        .where(
          (region) =>
              region.controllerId == playerId && region.ownerId != playerId,
        )
        .toList(growable: false);
    final lost = controller.state.regions.values
        .where(
          (region) =>
              region.ownerId == playerId && region.controllerId != playerId,
        )
        .toList(growable: false);
    final unrest = occupied.isEmpty
        ? 0.0
        : occupied.fold<double>(0, (sum, region) => sum + region.unrest) /
              occupied.length;
    final destruction = occupied.isEmpty
        ? 0.0
        : occupied.fold<double>(0, (sum, region) => sum + region.destruction) /
              occupied.length;
    final refugees = occupied.fold<double>(
      0,
      (sum, region) => sum + region.refugees,
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.handyman_outlined,
                size: 18,
                color: Color(0xFFB26A00),
              ),
              const SizedBox(width: 6),
              const Text(
                'После войны',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Вы контролируете ${occupied.length} оккупированных регионов; '
            'под оккупацией у вас ${lost.length}.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.68),
              fontSize: 12,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _PostWarMetric(
                label: 'Недовольство',
                value: '${unrest.round()}%',
              ),
              _PostWarMetric(
                label: 'Разрушения',
                value: '${destruction.round()}%',
              ),
              _PostWarMetric(
                label: 'Беженцы',
                value: '${_num(refugees, 2)} млн',
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'После мира регионы потребуют восстановления. '
            'Гарнизоны и закреплённый контроль снижают риск восстания.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _peaceTab(sim.War war) {
    final playerId = controller.state.playerCountryId;
    final playerIsAttacker = war.isAttackerSide(playerId);
    final score = controller.warScore(war.id);
    final best = controller.bestPeaceOffer(war.id);
    final exchangeable = controller.exchangeableRegions(war.id);
    final ceasefireChance = controller.ceasefireChance(war.id);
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        _sectionTitle('Ожидаемый мир'),
        _peaceOutlook(
          war,
          best?.$1.label ?? 'Нет данных',
          best?.$2 ?? 0,
          score,
        ),
        const SizedBox(height: 12),
        _postWarCard(war),
        const SizedBox(height: 16),
        _sectionTitle('Предложить условия'),
        _responsiveGrid([
          for (final offer in offers)
            _actionTile(
              title: offer.$1,
              subtitle: offer.$3
                  ? 'Ожидаемый шанс'
                  : 'Недоступно по военному счёту',
              icon: _offerIcon(offer.$2),
              enabled: offer.$3,
              badge: '${controller.peaceChance(war.id, offer.$2)}%',
              badgeColor: _chanceColor(
                controller.peaceChance(war.id, offer.$2),
              ),
              onTap: () => _proposePeace(war, offer.$2),
            ),
          if (exchangeable.isNotEmpty)
            _actionTile(
              title: 'Обмен регионами',
              subtitle: 'Доступно ${exchangeable.length} регион(ов)',
              icon: Icons.swap_horiz,
              onTap: () => showRegionExchangeDialog(context, controller, war),
            ),
        ], minItemWidth: 240),
        const SizedBox(height: 16),
        _sectionTitle('Политика и пленные'),
        _responsiveGrid([
          _actionTile(
            title: 'Потребовать мира',
            subtitle: '${sim.ceasefireInfluenceCost} влияния · статус-кво',
            icon: Icons.pause_circle_outline,
            enabled: controller.state.influence >= sim.ceasefireInfluenceCost,
            badge: '$ceasefireChance%',
            badgeColor: _chanceColor(ceasefireChance),
            onTap: () {
              final outcome = controller.demandCeasefire(war.id);
              _showMessage(outcome.message, outcome.ok && outcome.accepted);
            },
          ),
          _actionTile(
            title: 'Обмен пленными',
            subtitle: 'Вернуть своих и передать чужих',
            icon: Icons.groups_outlined,
            onTap: () => showPowExchangeDialog(context, controller, war),
          ),
        ], minItemWidth: 260),
        const SizedBox(height: 16),
        _sectionTitle('Мобилизация'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.mobilizationLevel.isActive
                    ? '${controller.mobilizationLevel.label}: '
                          '${_num(controller.state.player.mobilizationRaised, 1)} тыс.'
                    : 'Мобилизация не объявлена.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.65),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (controller.mobilizationLevel ==
                      sim.MobilizationLevel.none)
                    OutlinedButton(
                      onPressed: controller.partialMobilizationPlan.available
                          ? () => controller.mobilize(
                              target: sim.MobilizationLevel.partial,
                            )
                          : null,
                      child: const Text('Частичная'),
                    ),
                  if (controller.mobilizationLevel !=
                      sim.MobilizationLevel.full)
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
          ),
        ),
      ],
    );
  }

  Widget _peaceOutlook(sim.War war, String label, int chance, int score) {
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 3),
        Text(
          'Шанс $chance% · военный счёт $score',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.6),
            fontSize: 11,
          ),
        ),
      ],
    );
    final button = FilledButton.icon(
      onPressed: () => _openPeaceConference(war),
      icon: const Icon(Icons.handshake_outlined, size: 18),
      label: const Text('Мирная конференция'),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [info, const SizedBox(height: 10), button],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              button,
            ],
          );
        },
      ),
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        if (controller.warCouncilFor(war.id) != null) ...[
          _councilCard(war),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            final own = _alliesColumn(
              'Ваша сторона',
              [playerId, ...allies],
              war: war,
              highlight: true,
            );
            final enemyColumn = _alliesColumn(
              'Противник',
              enemies,
              war: war,
              hostile: true,
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: own),
                  const SizedBox(width: 16),
                  Expanded(child: enemyColumn),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [own, const SizedBox(height: 16), enemyColumn],
            );
          },
        ),
        if (sortedCandidates.isNotEmpty) ...[
          const SizedBox(height: 18),
          _sectionTitle('Можно позвать'),
          _responsiveGrid([
            for (final id in sortedCandidates)
              _actionTile(
                title: controller.state.countries[id]?.name ?? id,
                subtitle: 'Военный союз',
                icon: Icons.group_add_outlined,
                badge: '${controller.allyCallChance(war.id, id)}%',
                badgeColor: _chanceColor(controller.allyCallChance(war.id, id)),
                onTap: () {
                  final outcome = controller.callAllyToWar(war.id, id);
                  _showMessage(outcome.message, outcome.ok);
                },
              ),
          ], minItemWidth: 250),
        ],
      ],
    );
  }

  Widget _alliesColumn(
    String title,
    Iterable<String> ids, {
    required sim.War war,
    bool highlight = false,
    bool hostile = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(title),
        for (final id in ids)
          _countryRow(
            id,
            war: war,
            highlight: highlight && id == controller.state.playerCountryId,
            hostile: hostile,
          ),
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
      decoration: _cardDecoration(),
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
                onPressed: () => controller.voteWarGoal(council.id, true),
                child: const Text('За цель'),
              ),
              OutlinedButton(
                onPressed: () => controller.voteCouncilPeace(council.id, true),
                child: const Text('Согласовать мир'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Вклад',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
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
                fontSize: 11,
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        _sectionTitle('Итоги'),
        _responsiveGrid([
          _metricCard('Победы', '$victories', Icons.emoji_events_outlined),
          _metricCard('Поражения', '$defeats', Icons.flag_outlined),
          _metricCard(
            'Ваши потери',
            '${_num(losses, 1)} тыс.',
            Icons.trending_down,
          ),
          _metricCard(
            'Потери врага',
            '${_num(enemyLosses, 1)} тыс.',
            Icons.trending_up,
          ),
          _metricCard(
            'Пленные',
            '${_num(war.totalPrisonersTaken, 1)} тыс.',
            Icons.groups_outlined,
          ),
        ], minItemWidth: 150),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final battlesColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle('Последние бои'),
                if (battles.isEmpty)
                  _mutedText('Боёв ещё не было.')
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: _cardDecoration(),
                    child: Column(
                      children: [
                        for (final battle in battles)
                          _battleRow(battle, war: war),
                      ],
                    ),
                  ),
              ],
            );
            final decisionsColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle('Решения ИИ'),
                if (decisions.isEmpty)
                  _mutedText('Решений по войне пока нет.')
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: _cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final record in decisions)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'День ${record.day}: ${record.summary}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.6),
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
            if (constraints.maxWidth >= 700) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: battlesColumn),
                  const SizedBox(width: 16),
                  Expanded(child: decisionsColumn),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                battlesColumn,
                const SizedBox(height: 16),
                decisionsColumn,
              ],
            );
          },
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
              fontSize: 11,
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
      child: UiSectionTitle(text.toUpperCase()),
    );
  }

  Widget _metricCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.text.withValues(alpha: 0.45)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.5),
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

  Widget _mutedText(String text) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.text.withValues(alpha: 0.55),
        fontSize: 12,
      ),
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
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String title, String body, {Widget? action}) {
    return UiEmptyState(title: title, body: body, action: action);
  }
}

String _num(double value, [int digits = 1]) {
  return value.toStringAsFixed(digits);
}

class _PostWarMetric extends StatelessWidget {
  const _PostWarMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.55),
            fontSize: 11,
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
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
