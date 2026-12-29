import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/app_settings.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/ui_kit.dart';
import '../war/territory_trade_map.dart';

Future<void> showNegotiationSheet(
  BuildContext context, {
  required GameController controller,
  required String sessionId,
}) {
  return showFullScreenPage<void>(
    context,
    (_) => NegotiationSheet(controller: controller, sessionId: sessionId),
  );
}

class NegotiationSheet extends StatefulWidget {
  const NegotiationSheet({
    super.key,
    required this.controller,
    required this.sessionId,
  });

  final GameController controller;
  final String sessionId;

  @override
  State<NegotiationSheet> createState() => _NegotiationSheetState();
}

enum _NegotiationTab {
  peace,
  prisoners,
  territories,
  thirdParties,
  treaties,
  sanctions,
}

class _NegotiationSheetState extends State<NegotiationSheet> {
  final Set<String> _demandRegions = {};
  final Set<String> _giveRegions = {};
  double _cash = 0;
  bool _demilitarization = false;
  double _demilLimit = 0;
  bool _regimeChange = false;
  bool _liftSanctions = false;
  bool _demandLiftSanctions = false;
  bool _thirdSanctionByPlayer = false;
  bool _thirdSanctionByEnemy = false;
  String _thirdSanctionTarget = '';
  bool _thirdEmbargoByPlayer = false;
  bool _thirdEmbargoByEnemy = false;
  String _thirdEmbargoTarget = '';
  bool _thirdTreatyBreak = false;
  String _thirdTreatyBreakKey = '';
  bool _thirdWarEnd = false;
  String _thirdWarEndTarget = '';
  bool _whitePeace = true;
  double _powTake = 0;
  double _powGive = 0;
  String _treatyCode = '';
  String? _message;
  bool _messageOk = true;
  _NegotiationTab _tab = _NegotiationTab.treaties;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final current = widget.controller.negotiationById(widget.sessionId);
    _whitePeace = current?.context == sim.NegotiationContext.peace;
    if (_whitePeace) _tab = _NegotiationTab.peace;
    if (current != null) {
      for (final item in current.deal.items) {
        if (item.type == sim.DealItemType.treaty) {
          _treatyCode = item.treatyCode;
        }
        if (item.type == sim.DealItemType.prisonerRelease) {
          if (item.fromId == current.responderId) {
            _powTake = item.count;
          } else {
            _powGive = item.count;
          }
        }
      }
    }
  }

  sim.NegotiationSession? get session =>
      controller.negotiationById(widget.sessionId);

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: true,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final current = session;
              if (current == null) {
                return _closedState();
              }
              return _buildBody(current);
            },
          ),
        ),
      ),
    );
  }

  Widget _closedState() {
    return Column(
      children: [
        const SizedBox(height: 18),
        const Text('Переговоры завершены', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }

  Widget _buildBody(sim.NegotiationSession session) {
    final state = controller.state;
    final playerId = state.playerCountryId;
    final enemyId = session.responderId;
    final enemy = state.countries[enemyId];
    final player = state.countries[playerId];
    if (enemy == null || player == null) return _closedState();
    final deal = _buildDeal(session);
    final preview = controller.previewDeal(session.id, deal);
    final isPeace =
        session.context == sim.NegotiationContext.peace &&
        session.warId.isNotEmpty;
    final gainRegions = isPeace
        ? controller.exchangeableRegions(session.warId)
        : controller.exchangeableRegionsWith(session.responderId);
    final giveRegions = isPeace
        ? controller.exchangeableOwnRegions(session.warId)
        : controller.exchangeableOwnRegionsWith(session.responderId);
    final maxCash = math.max(
      0.1,
      math.min(player.gdp * 0.08, player.treasury),
    );
    final counter = session.deal;
    final availableTabs = [
      if (isPeace) _NegotiationTab.peace,
      if (_hasPows) _NegotiationTab.prisoners,
      _NegotiationTab.territories,
      _NegotiationTab.thirdParties,
      _NegotiationTab.treaties,
      _NegotiationTab.sanctions,
    ];
    final selectedTab = availableTabs.contains(_tab)
        ? _tab
        : availableTabs.first;

    return Column(
      children: [
        const SizedBox(height: 8),
        _handle(),
        _header(session, enemyId, enemy),
        if (session.aiInitiated && session.round == 1)
          _aiOfferStrip(enemy.name)
        else
          _reactionStrip(preview),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: _banner(),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          child: SegmentedTabs(
            tabs: [
              for (final tab in availableTabs)
                UiTab(switch (tab) {
                  _NegotiationTab.peace => 'Мир',
                  _NegotiationTab.prisoners => 'Пленные',
                  _NegotiationTab.territories => 'Территории',
                  _NegotiationTab.thirdParties => 'Третьи страны',
                  _NegotiationTab.treaties => 'Договоры',
                  _NegotiationTab.sanctions => 'Санкции',
                }),
            ],
            selectedIndex: availableTabs.indexOf(selectedTab),
            onSelected: (index) => setState(() => _tab = availableTabs[index]),
          ),
        ),
        Expanded(
          child: _content(
            session: session,
            counter: counter,
            isPeace: isPeace,
            gainRegions: gainRegions,
            giveRegions: giveRegions,
            maxCash: maxCash,
            tab: selectedTab,
          ),
        ),
        _footer(session, deal),
      ],
    );
  }

  Widget _header(
    sim.NegotiationSession session,
    String enemyId,
    sim.CountryState enemy,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          CountryFlag(countryId: enemyId, width: 30, height: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Переговоры: ${enemy.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${session.context.label} · раунд ${session.round}/'
                  '${session.maxRounds} · до дня ${session.deadlineDay}',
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
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _aiOfferStrip(String enemyName) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(Icons.handshake_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$enemyName предлагает мирные условия. Примите их или '
              'измените условия и отправьте встречное.',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reactionStrip(sim.NegotiationPreview preview) {
    final redLine = preview.factors.any(
      (factor) => factor.label == 'Красная линия',
    );
    final forbidden = preview.factors.any(
      (factor) => factor.label.contains('оформляются в разделе «Союзы»'),
    );
    final gap = preview.threshold - preview.score;
    final color = preview.accepted ? AppColors.positive : AppColors.danger;
    final status = redLine
        ? 'Не согласится: красная линия'
        : forbidden
        ? 'Не согласится: союзы оформляются отдельно'
        : preview.accepted
        ? 'Согласится на эти условия'
        : 'Откажется: не хватает ${gap.ceil()} очков до порога';
    final verdict = preview.accepted
        ? 'Согласится'
        : redLine || forbidden
        ? 'Откажется'
        : 'Не хватает ${gap.ceil()}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                preview.accepted
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _pill(verdict, color),
            ],
          ),
          if (preview.factors.isNotEmpty) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final factor in preview.factors.take(8))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _factorChip(factor),
                    ),
                ],
              ),
            ),
          ],
          if (!preview.accepted && gap >= 20) ...[
            const SizedBox(height: 6),
            Text(
              'УЛЬТИМАТУМ · условия заведомо невыгодны противоположной стороне. '
              'Оцените факторы: часть из них можно изменить до отправки.',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Оценка сделки: ${preview.score.toStringAsFixed(0)} · '
            'порог согласия: ${preview.threshold.toStringAsFixed(0)}. '
            'Решение детерминированное: факторы и порог известны заранее.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _factorChip(sim.DiplomaticDecisionFactor factor) {
    final positive = factor.weight >= 0;
    final color = positive ? AppColors.positive : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${factor.label} ${positive ? '+' : ''}'
        '${factor.weight.toStringAsFixed(0)}',
        style: TextStyle(fontSize: 11, color: color),
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _content({
    required sim.NegotiationSession session,
    required sim.Deal counter,
    required bool isPeace,
    required List<sim.RegionState> gainRegions,
    required List<sim.RegionState> giveRegions,
    required double maxCash,
    required _NegotiationTab tab,
  }) {
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
          session.aiInitiated && session.round == 1
              ? 'Предложение противника'
              : 'Встречное предложение',
        ),
        _dealCard(counter),
        if (session.history.isNotEmpty) ...[
          const SizedBox(height: 18),
          _section('История раундов'),
          _historyCard(session),
        ],
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section('Наши условия'),
        if (tab == _NegotiationTab.peace) ...[
          if (isPeace) _territoryTrade(session, gainRegions, giveRegions),
          const SizedBox(height: 10),
          _cashCard(maxCash),
          const SizedBox(height: 12),
          _section('Мирные пункты'),
          _peaceOptions(),
        ] else if (tab == _NegotiationTab.prisoners) ...[
          _prisonersTab(session),
          const SizedBox(height: 12),
          _section('Деньги'),
          _cashCard(maxCash),
        ] else if (tab == _NegotiationTab.territories) ...[
          _territoryPicker(session, gainRegions, giveRegions),
          const SizedBox(height: 12),
          _section('Деньги'),
          _cashCard(maxCash),
          const SizedBox(height: 12),
          _section('Требования'),
          _demandOptions(session),
        ] else if (tab == _NegotiationTab.thirdParties) ...[
          _thirdPartiesTab(session),
        ] else if (tab == _NegotiationTab.treaties) ...[
          const SizedBox(height: 4),
          _treatyCard(),
          const SizedBox(height: 12),
          _section('Деньги'),
          _cashCard(maxCash),
        ] else ...[
          const SizedBox(height: 4),
          _sanctionOptions(session),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: left),
                    const SizedBox(width: 18),
                    Expanded(flex: 6, child: right),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [left, const SizedBox(height: 18), right],
                ),
        );
      },
    );
  }

  Widget _historyCard(sim.NegotiationSession session) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < session.history.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Раунд ${index + 1}: ${_dealSummary(session.history[index])}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _peaceOptions() {
    return _responsiveGrid([
      _optionTile(
        title: 'Белый мир / прекращение огня',
        icon: Icons.handshake_outlined,
        value: _whitePeace,
        onChanged: (value) => setState(() => _whitePeace = value),
      ),
    ], minItemWidth: 220);
  }

  Widget _demandOptions(sim.NegotiationSession session) {
    final enemy = controller.state.countries[session.responderId];
    final maxArmy = enemy?.army ?? 0;
    final limit = _demilLimit.clamp(0.0, maxArmy).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _responsiveGrid([
          _optionTile(
            title: 'Демилитаризация противника',
            icon: Icons.shield_outlined,
            value: _demilitarization,
            onChanged: (value) => setState(() {
              _demilitarization = value;
              if (value && _demilLimit <= 0 && maxArmy > 0) {
                _demilLimit = maxArmy * 0.5;
              }
            }),
          ),
          _optionTile(
            title: 'Смена режима противника',
            icon: Icons.swap_vert,
            value: _regimeChange,
            onChanged: (value) => setState(() => _regimeChange = value),
          ),
        ], minItemWidth: 240),
        if (_demilitarization && maxArmy > 0) ...[
          const SizedBox(height: 8),
          Text(
            'Останется войск: ${limit.toStringAsFixed(1)} из '
            '${maxArmy.toStringAsFixed(1)} тыс. '
            'Чем меньше лимит, тем ниже шанс сделки.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
          Slider(
            value: limit,
            min: 0,
            max: maxArmy,
            divisions: 20,
            label: '${limit.toStringAsFixed(1)} тыс.',
            onChanged: (value) => setState(() => _demilLimit = value),
          ),
        ],
      ],
    );
  }

  Widget _thirdPartiesTab(sim.NegotiationSession session) {
    final state = controller.state;
    final playerId = state.playerCountryId;
    final enemyId = session.responderId;
    final countries =
        state.countries.values
            .where(
              (country) =>
                  country.id != playerId &&
                  country.id != enemyId &&
                  country.sovereign &&
                  !country.collapsed,
            )
            .toList(growable: false)
          ..sort((a, b) => a.name.compareTo(b.name));
    final treaties = state.treaties
        .where(
          (treaty) =>
              treaty.isActiveOn(state.day) &&
              treaty.involves(enemyId) &&
              treaty.other(enemyId) != playerId,
        )
        .toList(growable: false);
    final wars = state.wars
        .where((war) => war.involves(enemyId) && !war.involves(playerId))
        .toList(growable: false);
    String relationLabel(String id) {
      final relation = controller.relationWith(id);
      return '$relation';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Можно включить в сделку обязательства по третьим странам. '
          'ИИ учитывает свои отношения с ними.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _thirdSanctionTarget.isEmpty
              ? null
              : _thirdSanctionTarget,
          decoration: const InputDecoration(
            labelText: 'Санкции против страны',
            isDense: true,
          ),
          items: [
            for (final country in countries)
              DropdownMenuItem(
                value: country.id,
                child: Text(
                  '${country.name} · отношения ${relationLabel(country.id)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
          ],
          onChanged: (value) => setState(() {
            _thirdSanctionTarget = value ?? '';
            _thirdSanctionByPlayer = value != null;
            _thirdSanctionByEnemy = value != null;
          }),
        ),
        if (_thirdSanctionTarget.isNotEmpty) ...[
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _thirdSanctionByPlayer,
            onChanged: (value) =>
                setState(() => _thirdSanctionByPlayer = value),
            title: const Text('Мы вводим санкции'),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _thirdSanctionByEnemy,
            onChanged: (value) => setState(() => _thirdSanctionByEnemy = value),
            title: const Text('Страна вводит санкции'),
          ),
        ],
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _thirdEmbargoTarget.isEmpty
              ? null
              : _thirdEmbargoTarget,
          decoration: const InputDecoration(
            labelText: 'Эмбарго против страны',
            isDense: true,
          ),
          items: [
            for (final country in countries)
              DropdownMenuItem(
                value: country.id,
                child: Text(
                  '${country.name} · отношения ${relationLabel(country.id)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
          ],
          onChanged: (value) => setState(() {
            _thirdEmbargoTarget = value ?? '';
            _thirdEmbargoByPlayer = value != null;
            _thirdEmbargoByEnemy = value != null;
          }),
        ),
        if (_thirdEmbargoTarget.isNotEmpty) ...[
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _thirdEmbargoByPlayer,
            onChanged: (value) => setState(() => _thirdEmbargoByPlayer = value),
            title: const Text('Мы вводим эмбарго'),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _thirdEmbargoByEnemy,
            onChanged: (value) => setState(() => _thirdEmbargoByEnemy = value),
            title: const Text('Страна вводит эмбарго'),
          ),
        ],
        if (treaties.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _thirdTreatyBreakKey.isEmpty
                ? null
                : _thirdTreatyBreakKey,
            decoration: const InputDecoration(
              labelText: 'Разорвать договор страны с третьей стороной',
              isDense: true,
            ),
            items: [
              for (final treaty in treaties)
                DropdownMenuItem(
                  value: '${treaty.other(enemyId)}|${treaty.type.code}',
                  child: Text(
                    '${state.countries[treaty.other(enemyId)]?.name ?? treaty.other(enemyId)} · ${treaty.type.label}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
            onChanged: (value) => setState(() {
              _thirdTreatyBreakKey = value ?? '';
              _thirdTreatyBreak = value != null;
            }),
          ),
        ],
        if (wars.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _thirdWarEndTarget.isEmpty
                ? null
                : _thirdWarEndTarget,
            decoration: const InputDecoration(
              labelText: 'Завершить войну страны с третьей стороной',
              isDense: true,
            ),
            items: [
              for (final war in wars)
                DropdownMenuItem(
                  value: war.opponentLeaderOf(enemyId),
                  child: Text(
                    state.countries[war.opponentLeaderOf(enemyId)]?.name ??
                        war.opponentLeaderOf(enemyId),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
            onChanged: (value) => setState(() {
              _thirdWarEndTarget = value ?? '';
              _thirdWarEnd = value != null;
            }),
          ),
        ],
      ],
    );
  }

  Widget _territoryPicker(
    sim.NegotiationSession session,
    List<sim.RegionState> gainRegions,
    List<sim.RegionState> giveRegions,
  ) {
    final enemyName =
        controller.state.countries[session.responderId]?.name ??
        session.responderId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Выбери регионы на карте: что запросить у $enemyName и что '
          'уступить взамен.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: () => _pickRegionsOnMap(session),
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Выбрать территории на карте'),
          ),
        ),
        const SizedBox(height: 8),
        if (gainRegions.isEmpty && giveRegions.isEmpty)
          Text(
            'Подходящих регионов для обмена нет.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          )
        else
          Text(
            'Выбрано: требуем ${_demandRegions.length}, '
            'уступаем ${_giveRegions.length}. '
            'Изменить выбор можно на карте.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
      ],
    );
  }

  Widget _sanctionOptions(sim.NegotiationSession session) {
    final enemyId = session.responderId;
    final canLiftOurs = controller.hasSanctionsOn(enemyId);
    final canDemandTheirs = controller.isSanctionedBy(enemyId);
    if (!canLiftOurs && !canDemandTheirs) {
      return Text(
        'Санкций между вами и этой страной нет.',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 12,
        ),
      );
    }
    return _responsiveGrid([
      if (canLiftOurs)
        _optionTile(
          title: 'Снять наши санкции',
          icon: Icons.gavel_outlined,
          value: _liftSanctions,
          onChanged: (value) => setState(() => _liftSanctions = value),
        ),
      if (canDemandTheirs)
        _optionTile(
          title: 'Потребовать снять их санкции',
          icon: Icons.report_gmailerrorred,
          value: _demandLiftSanctions,
          onChanged: (value) => setState(() => _demandLiftSanctions = value),
        ),
    ], minItemWidth: 240);
  }

  /// Наши пленные, которых держит вторая сторона.
  double get _ourPowsHeldByEnemy {
    final session = this.session;
    if (session == null) return 0;
    final state = controller.state;
    return sim.powsHeldBy(
      state,
      session.responderId,
      origins: {state.playerCountryId},
    );
  }

  /// Пленные второй стороны, которых держим мы.
  double get _theirPowsHeldByUs {
    final session = this.session;
    if (session == null) return 0;
    final state = controller.state;
    return sim.powsHeldBy(
      state,
      state.playerCountryId,
      origins: {session.responderId},
    );
  }

  bool get _hasPows =>
      _ourPowsHeldByEnemy > 0.001 || _theirPowsHeldByUs > 0.001;

  Widget _prisonersTab(sim.NegotiationSession session) {
    final enemyName =
        controller.state.countries[session.responderId]?.name ??
        session.responderId;
    final ourPows = _ourPowsHeldByEnemy;
    final theirPows = _theirPowsHeldByUs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Наши у $enemyName: ${ourPows.toStringAsFixed(1)} тыс. · '
          'их у нас: ${theirPows.toStringAsFixed(1)} тыс.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.7),
            fontSize: 12,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        if (ourPows > 0.001)
          _powSlider(
            label: 'Вернуть наших',
            value: _powTake.clamp(0.0, ourPows),
            max: ourPows,
            onChanged: (value) => setState(() => _powTake = value),
          ),
        if (theirPows > 0.001)
          _powSlider(
            label: 'Передать их',
            value: _powGive.clamp(0.0, theirPows),
            max: theirPows,
            onChanged: (value) => setState(() => _powGive = value),
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: () => setState(() {
                _powTake = ourPows;
                _powGive = theirPows;
              }),
              child: const Text('Все на всех'),
            ),
            OutlinedButton(
              onPressed: () => setState(() {
                _powTake = ourPows;
                _powGive = 0;
              }),
              child: const Text('Только наших'),
            ),
            OutlinedButton(
              onPressed: () => setState(() {
                _powTake = 0;
                _powGive = theirPows;
              }),
              child: const Text('Только их'),
            ),
            OutlinedButton(
              onPressed: () => setState(() {
                _powTake = 0;
                _powGive = 0;
              }),
              child: const Text('Сбросить'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Чтобы попросить деньги за возврат пленных, добавь сумму в разделе '
          '«Деньги»: отрицательное значение означает, что платят нам.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _powSlider({
    required String label,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    final safeMax = math.max(max, 0.1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '${value.toStringAsFixed(1)} / ${max.toStringAsFixed(1)} тыс.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(0.0, safeMax),
          min: 0,
          max: safeMax,
          divisions: 20,
          label: '${value.toStringAsFixed(1)} тыс.',
          onChanged: (next) => onChanged(next.clamp(0.0, max)),
        ),
      ],
    );
  }

  Widget _optionTile({
    required String title,
    String? subtitle,
    IconData? icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final color = value
        ? AppColors.primary
        : AppColors.text.withValues(alpha: 0.72);
    return Material(
      color: value
          ? AppColors.primary.withValues(alpha: 0.07)
          : AppColors.text.withValues(alpha: 0.03),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: value
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : AppColors.text.withValues(alpha: 0.07),
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: value
                            ? AppColors.text
                            : AppColors.text.withValues(alpha: 0.8),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.text.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: AppSettings.instance.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? AppColors.primary : Colors.transparent,
                  border: Border.all(
                    color: value
                        ? AppColors.primary
                        : AppColors.text.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
                child: value
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cashCard(double maxCash) {
    final label = _cash == 0
        ? 'Без выплат'
        : _cash > 0
        ? 'Мы платим ${_money(_cash)}'
        : 'Нам платят ${_money(-_cash)}';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 17,
                color: AppColors.text.withValues(alpha: 0.72),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Деньги',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: _cash == 0
                      ? AppColors.text.withValues(alpha: 0.72)
                      : AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(
            value: _cash.clamp(-maxCash, maxCash),
            min: -maxCash,
            max: maxCash,
            divisions: 20,
            onChanged: (value) => setState(() => _cash = value),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Нам платят ${_money(maxCash)}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Мы платим ${_money(maxCash)}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _treatyCard() {
    final treatyValue = sim.TreatyType.fromCode(_treatyCode) == null
        ? ''
        : _treatyCode;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Icon(
            Icons.description_outlined,
            size: 17,
            color: AppColors.text.withValues(alpha: 0.72),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Договор в пакете',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          DropdownButton<String>(
            value: treatyValue.isEmpty ? null : treatyValue,
            hint: const Text('нет', style: TextStyle(fontSize: 11)),
            underline: const SizedBox.shrink(),
            items: [
              const DropdownMenuItem(value: '', child: Text('нет')),
              for (final type in sim.TreatyType.values)
                if (type != sim.TreatyType.economicUnion &&
                    type != sim.TreatyType.militaryAlliance)
                  DropdownMenuItem(
                    value: type.code,
                    child: Text(
                      type.label,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
            ],
            onChanged: (value) => setState(() => _treatyCode = value ?? ''),
          ),
        ],
      ),
    );
  }

  Widget _footer(sim.NegotiationSession session, sim.Deal deal) {
    final aiInitial = session.aiInitiated && session.round == 1;
    final actions = <Widget>[
      TextButton(
        onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(
                aiInitial ? 'Продолжить войну?' : 'Прекратить переговоры?',
              ),
              content: Text(
                aiInitial
                    ? 'Мирное предложение будет отклонено, и война продолжится.'
                    : 'Сессия переговоров закроется, текущие условия не будут приняты.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(aiInitial ? 'Продолжить войну' : 'Прекратить'),
                ),
              ],
            ),
          );
          if (confirmed != true || !mounted) return;
          final outcome = controller.rejectNegotiation(session.id);
          _show(outcome.message, outcome.ok);
          if (outcome.ok) Navigator.of(context).pop();
        },
        child: Text(aiInitial ? 'Продолжить войну' : 'Прекратить'),
      ),
      if (session.round > 1 || session.aiInitiated)
        OutlinedButton.icon(
          onPressed: () {
            final outcome = controller.acceptNegotiationOffer(session.id);
            _show(outcome.message, outcome.ok && outcome.accepted);
            if (outcome.ok && outcome.accepted) {
              Navigator.of(context).pop();
            }
          },
          icon: const Icon(Icons.check, size: 18),
          label: Text(aiInitial ? 'Принять условия' : 'Принять встречное'),
        ),
      FilledButton.icon(
        onPressed: () {
          final outcome = controller.submitNegotiationDeal(session.id, deal);
          _show(outcome.message, outcome.ok && outcome.accepted);
          if (outcome.ok && outcome.accepted) {
            Navigator.of(context).pop();
          }
        },
        icon: const Icon(Icons.send_outlined, size: 18),
        label: Text(aiInitial ? 'Отправить встречное' : 'Отправить'),
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 720) {
            return Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            );
          }
          return Row(
            children: [
              actions.first,
              const Spacer(),
              for (final action in actions.skip(1)) ...[
                action,
                const SizedBox(width: 8),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _responsiveGrid(
    List<Widget> children, {
    double minItemWidth = 220,
    double spacing = 8,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite || available <= 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }
        if (children.isEmpty) return const SizedBox.shrink();
        final maxColumns = math.max(
          1,
          ((available + spacing) / (minItemWidth + spacing)).floor(),
        );
        final columns = math.min(children.length, maxColumns);
        final itemWidth = (available - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.text.withValues(alpha: 0.035),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
    );
  }

  sim.Deal _buildDeal(sim.NegotiationSession session) {
    final playerId = controller.state.playerCountryId;
    final enemyId = session.responderId;
    final items = <sim.DealItem>[];
    if (_whitePeace) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.whitePeace,
          fromId: enemyId,
          toId: playerId,
        ),
      );
    }
    for (final regionId in _demandRegions) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.regionTransfer,
          fromId: enemyId,
          toId: playerId,
          regionId: regionId,
        ),
      );
    }
    for (final regionId in _giveRegions) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.regionTransfer,
          fromId: playerId,
          toId: enemyId,
          regionId: regionId,
        ),
      );
    }
    if (_cash.abs() > 0.01) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.cash,
          fromId: _cash > 0 ? playerId : enemyId,
          toId: _cash > 0 ? enemyId : playerId,
          amount: _cash.abs(),
        ),
      );
    }
    if (_demilitarization) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.demilitarization,
          fromId: playerId,
          toId: enemyId,
          count: _demilLimit,
        ),
      );
    }
    if (_regimeChange) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.regimeChange,
          fromId: playerId,
          toId: enemyId,
        ),
      );
    }
    if (_liftSanctions) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.sanctionLift,
          fromId: playerId,
          toId: enemyId,
        ),
      );
    }
    if (_demandLiftSanctions) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.sanctionLift,
          fromId: enemyId,
          toId: playerId,
        ),
      );
    }
    if (_thirdSanctionTarget.isNotEmpty) {
      if (_thirdSanctionByPlayer) {
        items.add(
          sim.DealItem(
            type: sim.DealItemType.thirdSanctionImpose,
            fromId: playerId,
            toId: enemyId,
            thirdCountryId: _thirdSanctionTarget,
          ),
        );
      }
      if (_thirdSanctionByEnemy) {
        items.add(
          sim.DealItem(
            type: sim.DealItemType.thirdSanctionImpose,
            fromId: enemyId,
            toId: playerId,
            thirdCountryId: _thirdSanctionTarget,
          ),
        );
      }
    }
    if (_thirdEmbargoTarget.isNotEmpty) {
      if (_thirdEmbargoByPlayer) {
        items.add(
          sim.DealItem(
            type: sim.DealItemType.thirdEmbargoImpose,
            fromId: playerId,
            toId: enemyId,
            thirdCountryId: _thirdEmbargoTarget,
          ),
        );
      }
      if (_thirdEmbargoByEnemy) {
        items.add(
          sim.DealItem(
            type: sim.DealItemType.thirdEmbargoImpose,
            fromId: enemyId,
            toId: playerId,
            thirdCountryId: _thirdEmbargoTarget,
          ),
        );
      }
    }
    if (_thirdTreatyBreak && _thirdTreatyBreakKey.isNotEmpty) {
      final parts = _thirdTreatyBreakKey.split('|');
      if (parts.length == 2) {
        items.add(
          sim.DealItem(
            type: sim.DealItemType.thirdTreatyBreak,
            fromId: enemyId,
            toId: playerId,
            thirdCountryId: parts[0],
            treatyCode: parts[1],
          ),
        );
      }
    }
    if (_thirdWarEnd && _thirdWarEndTarget.isNotEmpty) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.thirdWarEnd,
          fromId: enemyId,
          toId: playerId,
          thirdCountryId: _thirdWarEndTarget,
        ),
      );
    }
    if (_powTake > 0.001) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.prisonerRelease,
          fromId: enemyId,
          toId: playerId,
          count: _powTake,
        ),
      );
    }
    if (_powGive > 0.001) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.prisonerRelease,
          fromId: playerId,
          toId: enemyId,
          count: _powGive,
        ),
      );
    }
    if (_treatyCode.isNotEmpty) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.treaty,
          fromId: playerId,
          toId: enemyId,
          treatyCode: _treatyCode,
        ),
      );
    }
    return sim.Deal(
      id: 'player|${session.id}|${session.round}',
      context: session.context,
      warId: session.warId,
      createdDay: controller.state.day,
      items: items,
    );
  }

  Widget _territoryTrade(
    sim.NegotiationSession session,
    List<sim.RegionState> gainRegions,
    List<sim.RegionState> giveRegions,
  ) {
    final blocked = controller.blockedExchangeRegions(session.warId).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Территории выбираются на карте. Доступно для требования: '
          '${gainRegions.length}, для уступки: ${giveRegions.length}. '
          'Цвет региона показывает, насколько охотно ИИ расстанется с ним.'
          '${blocked == 0 ? '' : ' Серый крест — регион занят, но не '
                    'закреплён: его нельзя выбрать, пока контроль не '
                    'достигнет '
                    '${sim.RegionState.consolidationThreshold.toStringAsFixed(0)}%.'}',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: session.warId.isEmpty
                ? null
                : () => _pickRegionsOnMap(session),
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Выбрать территории на карте'),
          ),
        ),
        if (_demandRegions.isNotEmpty)
          _selectedRegionList('Получаем', _demandRegions, AppColors.positive),
        if (_giveRegions.isNotEmpty)
          _selectedRegionList('Уступаем', _giveRegions, AppColors.primary),
        if (_demandRegions.isEmpty && _giveRegions.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Пока не выбрано ни одной территории. Можно заключить мир '
              'и без территориальных изменений.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }

  Widget _selectedRegionList(String label, Set<String> ids, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label (${ids.length})',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final id in ids)
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 3, 3, 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        controller.regionName(id),
                        style: TextStyle(color: color, fontSize: 11),
                      ),
                      const SizedBox(width: 2),
                      InkWell(
                        onTap: () => setState(() {
                          ids.remove(id);
                        }),
                        child: Icon(Icons.close, size: 13, color: color),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickRegionsOnMap(sim.NegotiationSession session) async {
    final selection = await showTerritoryTradeMap(
      context,
      controller: controller,
      warId: session.warId,
      otherId: session.responderId,
      initialDemand: _demandRegions,
      initialGive: _giveRegions,
    );
    if (!mounted || selection == null) return;
    setState(() {
      _demandRegions
        ..clear()
        ..addAll(selection.demand);
      _giveRegions
        ..clear()
        ..addAll(selection.give);
    });
  }

  Widget _dealCard(sim.Deal deal) {
    final playerId = controller.state.playerCountryId;
    final gains = <({String label, int tone})>[];
    final losses = <({String label, int tone})>[];
    final terms = <({String label, int tone})>[];
    final seenRegions = <String>{};
    for (final item in deal.items) {
      if (item.type == sim.DealItemType.regionTransfer &&
          !seenRegions.add(item.regionId)) {
        continue;
      }
      final view = _dealItemForPlayer(item, playerId);
      if (view.tone > 0) {
        gains.add(view);
      } else if (view.tone < 0) {
        losses.add(view);
      } else {
        terms.add(view);
      }
    }
    if (gains.isEmpty && losses.isEmpty && terms.isEmpty) {
      return Text(
        'Пустая сделка.',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 12,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (gains.isNotEmpty)
            _dealGroup('Получаем', AppColors.positive, gains),
          if (losses.isNotEmpty) ...[
            if (gains.isNotEmpty) const SizedBox(height: 10),
            _dealGroup('Отдаём', AppColors.warning, losses),
          ],
          if (terms.isNotEmpty) ...[
            if (gains.isNotEmpty || losses.isNotEmpty)
              const SizedBox(height: 10),
            _dealGroup(
              'Условия',
              AppColors.text.withValues(alpha: 0.72),
              terms,
            ),
          ],
        ],
      ),
    );
  }

  Widget _dealGroup(
    String title,
    Color color,
    List<({String label, int tone})> lines,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 5),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  line.tone > 0
                      ? Icons.add_circle_outline
                      : line.tone < 0
                      ? Icons.remove_circle_outline
                      : Icons.info_outline,
                  size: 13,
                  color: color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    line.label,
                    style: const TextStyle(fontSize: 12, height: 1.25),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  ({String label, int tone}) _dealItemForPlayer(
    sim.DealItem item,
    String playerId,
  ) {
    final fromName =
        controller.state.countries[item.fromId]?.name ?? item.fromId;
    final toName = controller.state.countries[item.toId]?.name ?? item.toId;
    final receives = item.toId == playerId;
    final gives = item.fromId == playerId;
    switch (item.type) {
      case sim.DealItemType.regionTransfer:
        final name = controller.regionName(item.regionId);
        if (receives) return (label: 'Вам переходит $name', tone: 1);
        if (gives) return (label: 'Вы передаёте $name', tone: -1);
        return (label: '$fromName передаёт $name → $toName', tone: 0);
      case sim.DealItemType.cash:
        if (receives) {
          return (label: 'Вы получаете ${_money(item.amount)}', tone: 1);
        }
        if (gives) {
          return (label: 'Вы платите ${_money(item.amount)}', tone: -1);
        }
        return (label: '${_money(item.amount)}: $fromName → $toName', tone: 0);
      case sim.DealItemType.reparations:
        if (receives) {
          return (
            label: 'Вам выплачивают репарации ${_money(item.amount)}',
            tone: 1,
          );
        }
        if (gives) {
          return (
            label: 'Вы платите репарации ${_money(item.amount)}',
            tone: -1,
          );
        }
        return (
          label: 'Репарации ${_money(item.amount)}: $fromName → $toName',
          tone: 0,
        );
      case sim.DealItemType.demilitarization:
        final limit = item.count > 0
            ? ' до ${item.count.toStringAsFixed(1)} тыс.'
            : '';
        if (item.toId == playerId) {
          return (label: 'Вы демилитаризуетесь$limit', tone: -1);
        }
        return (label: '$toName демилитаризуется$limit', tone: 1);
      case sim.DealItemType.regimeChange:
        if (item.toId == playerId) {
          return (label: 'Смена вашего режима', tone: -1);
        }
        return (label: 'Смена режима: $toName', tone: 1);
      case sim.DealItemType.prisonerExchange:
        final count = item.count > 0
            ? ' · ${item.count.toStringAsFixed(1)} тыс.'
            : '';
        return (label: 'Обмен пленными$count', tone: 0);
      case sim.DealItemType.prisonerRelease:
        final count = item.count > 0
            ? ' · ${item.count.toStringAsFixed(1)} тыс.'
            : '';
        if (receives) {
          return (label: 'Вам возвращают пленных$count', tone: 1);
        }
        if (gives) {
          return (label: 'Вы освобождаете пленных$count', tone: -1);
        }
        return (label: 'Освобождение пленных$count', tone: 0);
      case sim.DealItemType.sanctionLift:
        if (receives) return (label: 'С вас снимают санкции', tone: 1);
        if (gives) {
          return (label: 'Вы снимаете санкции с $toName', tone: -1);
        }
        return (label: 'Снятие санкций', tone: 0);
      case sim.DealItemType.sanctionImpose:
        if (gives) {
          return (label: 'Вы вводите санкции против $toName', tone: 1);
        }
        if (receives) {
          return (label: 'Против вас вводят санкции', tone: -1);
        }
        return (label: 'Санкции', tone: 0);
      case sim.DealItemType.thirdSanctionImpose:
        final third =
            controller.state.countries[item.thirdCountryId]?.name ??
            item.thirdCountryId;
        return (
          label: item.fromId == playerId
              ? 'Вы вводите санкции против $third'
              : '$fromName вводит санкции против $third',
          tone: 0,
        );
      case sim.DealItemType.thirdEmbargoImpose:
        final third =
            controller.state.countries[item.thirdCountryId]?.name ??
            item.thirdCountryId;
        return (
          label: item.fromId == playerId
              ? 'Вы вводите эмбарго против $third'
              : '$fromName вводит эмбарго против $third',
          tone: 0,
        );
      case sim.DealItemType.thirdTreatyBreak:
        final third =
            controller.state.countries[item.thirdCountryId]?.name ??
            item.thirdCountryId;
        final type = sim.TreatyType.fromCode(item.treatyCode);
        return (
          label:
              '$fromName разрывает ${type?.label.toLowerCase() ?? 'договор'} '
              'с $third',
          tone: 0,
        );
      case sim.DealItemType.thirdWarEnd:
        final third =
            controller.state.countries[item.thirdCountryId]?.name ??
            item.thirdCountryId;
        return (label: '$fromName завершает войну с $third', tone: 0);
      case sim.DealItemType.treaty:
        final type = sim.TreatyType.fromCode(item.treatyCode);
        return (label: 'Договор: ${type?.label ?? item.treatyCode}', tone: 0);
      case sim.DealItemType.ceasefire:
        return (label: 'Прекращение огня', tone: 0);
      case sim.DealItemType.whitePeace:
        return (label: 'Мир / прекращение огня', tone: 0);
      case sim.DealItemType.recognition:
        if (receives) return (label: 'Вас признают', tone: 1);
        if (gives) return (label: 'Вы признаёте $toName', tone: -1);
        return (label: 'Признание', tone: 0);
    }
  }

  String _dealSummary(sim.Deal deal) {
    if (deal.items.isEmpty) return 'пусто';
    final playerId = controller.state.playerCountryId;
    final seenRegions = <String>{};
    final parts = <String>[];
    for (final item in deal.items) {
      if (item.type == sim.DealItemType.regionTransfer &&
          !seenRegions.add(item.regionId)) {
        continue;
      }
      parts.add(_dealItemForPlayer(item, playerId).label);
      if (parts.length == 4) break;
    }
    final suffix = deal.items.length > parts.length ? ' …' : '';
    return parts.join(' · ') + suffix;
  }

  Widget _banner() {
    final color = _messageOk ? AppColors.positive : AppColors.danger;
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
          Expanded(
            child: Text(
              _message!,
              style: TextStyle(fontSize: 11, color: color),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _message = null),
            icon: const Icon(Icons.close, size: 14),
          ),
        ],
      ),
    );
  }

  void _show(String message, bool good) {
    setState(() {
      _message = message;
      _messageOk = good;
    });
  }

  Widget _section(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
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
}

String _money(double value) => formatMoney(value);
