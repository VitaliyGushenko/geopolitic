import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../war/territory_trade_map.dart';

Future<void> showNegotiationSheet(
  BuildContext context, {
  required GameController controller,
  required String sessionId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        NegotiationSheet(controller: controller, sessionId: sessionId),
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

class _NegotiationSheetState extends State<NegotiationSheet> {
  final Set<String> _demandRegions = {};
  final Set<String> _giveRegions = {};
  double _cash = 0;
  bool _demilitarization = false;
  bool _regimeChange = false;
  bool _liftSanctions = false;
  bool _whitePeace = true;
  double _powCount = 0;
  String _treatyCode = '';
  String? _message;
  bool _messageOk = true;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final current = widget.controller.negotiationById(widget.sessionId);
    _whitePeace = current?.context == sim.NegotiationContext.peace;
    if (current != null) {
      for (final item in current.deal.items) {
        if (item.type == sim.DealItemType.treaty) {
          _treatyCode = item.treatyCode;
          break;
        }
      }
    }
  }

  sim.NegotiationSession? get session =>
      controller.negotiationById(widget.sessionId);

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Material(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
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
        : const <sim.RegionState>[];
    final giveRegions = isPeace
        ? controller.exchangeableOwnRegions(session.warId)
        : const <sim.RegionState>[];
    final maxCash = (player.gdp * 0.08).clamp(1.0, 500.0);
    final counter = session.deal;

    return Column(
      children: [
        const SizedBox(height: 10),
        _handle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 10, 0),
          child: Row(
            children: [
              CountryFlag(countryId: enemyId, width: 34, height: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Переговоры: ${enemy.name}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${session.context.label} · раунд ${session.round}/'
                      '${session.maxRounds} · до дня ${session.deadlineDay}',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.55),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: _banner(),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _section('Встречное предложение'),
              _dealCard(counter),
              const SizedBox(height: 12),
              if (session.round > 1)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () {
                      final outcome = controller.acceptNegotiationOffer(
                        session.id,
                      );
                      _show(outcome.message, outcome.ok && outcome.accepted);
                      if (outcome.ok && outcome.accepted) {
                        Navigator.of(context).pop();
                      }
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Принять встречное'),
                  ),
                ),
              const SizedBox(height: 12),
              if (session.history.isNotEmpty) ...[
                _section('История раундов'),
                for (var index = 0; index < session.history.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      'Раунд ${index + 1}: '
                      '${_dealSummary(session.history[index])}',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.55),
                        fontSize: 11,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 16),
              _section('Наши условия'),
              if (isPeace) _territoryTrade(session, gainRegions, giveRegions),
              const SizedBox(height: 6),
              Text(
                _cash == 0
                    ? 'Деньги: без выплат'
                    : _cash > 0
                    ? 'Мы платим ${_money(_cash)}'
                    : 'Нам платят ${_money(-_cash)}',
                style: const TextStyle(fontSize: 12),
              ),
              Slider(
                value: _cash.clamp(-maxCash, maxCash),
                min: -maxCash,
                max: maxCash,
                divisions: 20,
                onChanged: (value) => setState(() => _cash = value),
              ),
              SwitchListTile(
                value: _whitePeace,
                contentPadding: EdgeInsets.zero,
                title: const Text('Белый мир / прекращение огня'),
                onChanged: (value) => setState(() => _whitePeace = value),
              ),
              SwitchListTile(
                value: _demilitarization,
                contentPadding: EdgeInsets.zero,
                title: const Text('Демилитаризация противника'),
                onChanged: (value) => setState(() => _demilitarization = value),
              ),
              SwitchListTile(
                value: _regimeChange,
                contentPadding: EdgeInsets.zero,
                title: const Text('Смена режима противника'),
                onChanged: (value) => setState(() => _regimeChange = value),
              ),
              SwitchListTile(
                value: _liftSanctions,
                contentPadding: EdgeInsets.zero,
                title: const Text('Снять наши санкции'),
                onChanged: (value) => setState(() => _liftSanctions = value),
              ),
              SwitchListTile(
                value: _powCount > 0,
                contentPadding: EdgeInsets.zero,
                title: const Text('Обмен пленными'),
                onChanged: (value) => setState(() => _powCount = value ? 5 : 0),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Договор в пакете'),
                trailing: DropdownButton<String>(
                  value: _treatyCode,
                  hint: const Text('нет'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('нет')),
                    DropdownMenuItem(
                      value: 'trade_agreement',
                      child: Text('торговый'),
                    ),
                    DropdownMenuItem(
                      value: 'non_aggression_pact',
                      child: Text('о ненападении'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _treatyCode = value ?? ''),
                ),
              ),
              const SizedBox(height: 10),
              _section('Реакция'),
              Text(
                preview.accepted
                    ? 'Сделка приемлема: ${preview.chance}% уверенности.'
                    : 'Сделка пока невыгодна: ${preview.chance}%.',
                style: TextStyle(
                  color: preview.accepted
                      ? AppColors.positive
                      : AppColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              for (final factor in preview.factors.take(6))
                Text(
                  '${factor.label}: ${factor.weight.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.55),
                    fontSize: 11,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      final outcome = controller.rejectNegotiation(session.id);
                      _show(outcome.message, outcome.ok);
                    },
                    child: const Text('Прекратить'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () {
                      final outcome = controller.submitNegotiationDeal(
                        session.id,
                        deal,
                      );
                      _show(outcome.message, outcome.ok && outcome.accepted);
                      if (outcome.ok && outcome.accepted) {
                        Navigator.of(context).pop();
                      }
                    },
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Отправить'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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
    if (_powCount > 0) {
      items.add(
        sim.DealItem(
          type: sim.DealItemType.prisonerExchange,
          fromId: playerId,
          toId: enemyId,
          count: _powCount,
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
            color: AppColors.text.withValues(alpha: 0.55),
            fontSize: 11,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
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
                color: AppColors.text.withValues(alpha: 0.45),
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
                        style: TextStyle(color: color, fontSize: 10),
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
    if (deal.items.isEmpty) {
      return Text(
        'Пустая сделка.',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.55),
          fontSize: 12,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in deal.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                _itemLabel(item),
                style: const TextStyle(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  String _dealSummary(sim.Deal deal) {
    if (deal.items.isEmpty) return 'пусто';
    return deal.items.map((item) => item.type.label).join(', ');
  }

  String _itemLabel(sim.DealItem item) {
    final from = controller.state.countries[item.fromId]?.name ?? item.fromId;
    final to = controller.state.countries[item.toId]?.name ?? item.toId;
    return switch (item.type) {
      sim.DealItemType.regionTransfer =>
        '${item.type.label}: ${controller.regionName(item.regionId)} '
            '($from → $to)',
      sim.DealItemType.cash || sim.DealItemType.reparations =>
        '${item.type.label}: ${_money(item.amount)} ($from → $to)',
      sim.DealItemType.prisonerExchange =>
        '${item.type.label}: ${item.count.toStringAsFixed(1)} тыс.',
      sim.DealItemType.treaty =>
        '${item.type.label}: ${sim.TreatyType.fromCode(item.treatyCode)?.label ?? item.treatyCode}',
      _ => '${item.type.label} ($from → $to)',
    };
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
          color: AppColors.text.withValues(alpha: 0.45),
          fontSize: 10,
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

String _money(double value) => '${value.toStringAsFixed(1)} млрд';
