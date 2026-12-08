import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/game/save_repository.dart';
import '../../services/game/save_transfer.dart';
import '../../services/settings/feedback_service.dart';
import '../../services/game/world_factory.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/game_hud.dart';
import '../common/ui_kit.dart';
import '../map/map_focus.dart';
import '../map/map_data.dart';
import '../settings/settings_dialog.dart';
import '../tutorial/tutorial_dialog.dart';
import 'command_center.dart';
import 'budget_draft_dialog.dart';
import 'day_summary_sheet.dart';
import 'diplomacy_overview_sheet.dart';
import 'game_flow.dart';
import 'history_dialog.dart';
import 'inbox_sheet.dart';
import 'intel_overview_sheet.dart';
import 'politics_dialog.dart';
import 'resources_dialog.dart';
import 'war_sheet.dart';
import 'war_room_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    this.mapData,
    this.countryId,
    this.continueGame = false,
    this.repository,
    this.controller,
  });

  final WorldMapData? mapData;
  final String? countryId;
  final bool continueGame;
  final SaveRepository? repository;
  final GameController? controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final SaveRepository _saves;

  GameController? _controller;
  bool _ownsController = true;
  bool _loading = true;
  String? _error;
  bool _overlayBusy = false;
  bool _overlayScheduled = false;
  String _newsFilter = 'all';
  GameSection _section = GameSection.economy;
  int _economyTab = 0;

  @override
  void initState() {
    super.initState();
    _saves = widget.repository ?? SaveRepository();
    if (widget.controller != null) {
      _controller = widget.controller;
      _ownsController = false;
      _loading = false;
    } else {
      _init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller?.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    try {
      sim.WorldState? state;
      if (widget.continueGame) {
        state = await _saves.loadAutosave();
        if (state == null) {
          throw StateError('Автосохранение не найдено');
        }
      } else {
        final map = widget.mapData;
        final countryId = widget.countryId;
        if (map == null || countryId == null) {
          throw StateError('Не выбрана страна');
        }
        state = WorldFactory.create(
          map,
          countryId,
          seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
        );
        await _saves.autosave(state);
      }

      final map = widget.mapData;
      if (map != null) {
        state = WorldFactory.attachNeighbors(state, map);
        state = WorldFactory.attachCountryMetadata(state, map);
      }
      state = WorldFactory.ensureArmies(state);

      if (!mounted) return;
      setState(() {
        _controller = GameController(state!);
        _loading = false;
      });
      _scheduleOverlays();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _advanceDay() async {
    final controller = _controller;
    if (controller == null || controller.isAdvancing) return;
    FeedbackService.tap();
    try {
      final before = controller.state;
      await controller.advanceDayAsync();
      if (!mounted) return;
      final snapshot = controller.state;
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        _saves.autosave(snapshot).then((_) {
          if (identical(controller.state, snapshot)) controller.markSaved();
        });
      });
      _scheduleOverlays();
      FeedbackService.success();
      final noPendingOverlay =
          controller.state.pendingEvent == null &&
          controller.state.pendingPeace == null &&
          controller.state.pendingNote == null &&
          controller.state.gameEnd == null &&
          controller.newspaperIssue == null;
      if (noPendingOverlay && mounted) {
        await showDaySummary(context, controller: controller, before: before);
      }
    } catch (error) {
      if (!mounted) return;
      FeedbackService.warning();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Не удалось завершить день: $error')),
        );
    }
  }

  Future<void> _finishGame() async {
    final controller = _controller;
    if (controller == null || !controller.canFinishEarly) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Подвести итоги?'),
        content: const Text(
          'Партия завершится досрочно, результат будет зафиксирован. '
          'Продолжить можно в sandbox.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Подвести итоги'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    controller.finishGameEarly();
    _saves.autosave(controller.state);
    controller.markSaved();
    _scheduleOverlays();
  }

  Future<void> _openRecruitDialog(GameController controller) async {
    final plan = controller.armyRecruitPlan;
    if (plan.maxThousands <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Нет доступных людских ресурсов или средств.'),
        ),
      );
      return;
    }
    var amount = controller.country.army * 0.1;
    if (amount < 1 || amount > plan.maxThousands) {
      amount = plan.maxThousands;
    }
    final selected = await showDialog<double>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocalState) {
          final cost = amount * plan.costPerThousand;
          return AlertDialog(
            title: const Text('Пополнить армию'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Доступно людей: ${_num(plan.manpowerThousands, 0)} тыс. · '
                    'казна: ${_money(controller.country.treasury)}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Призвать: ${_num(amount, 1)} тыс. · '
                    '${formatMoney(cost)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Slider(
                    value: amount.clamp(0, plan.maxThousands),
                    min: 0,
                    max: plan.maxThousands,
                    divisions: plan.maxThousands <= 1
                        ? null
                        : plan.maxThousands.clamp(1, 50).round(),
                    label: '${_num(amount, 1)} тыс.',
                    onChanged: (value) => setLocalState(() => amount = value),
                  ),
                  Text(
                    'Набор пополняет армию сразу. Ежедневно часть военного '
                    'бюджета также автоматически восстанавливает потери.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.4),
                      fontSize: 10,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: amount <= 0
                    ? null
                    : () => Navigator.of(context).pop(amount),
                child: const Text('Призвать'),
              ),
            ],
          );
        },
      ),
    );
    if (selected == null || selected <= 0 || !mounted) return;
    controller.recruitArmy(selected);
    _saves.autosave(controller.state);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('В армию призвано ${_num(selected, 1)} тыс. солдат.'),
      ),
    );
  }

  void _scheduleOverlays() {
    if (_overlayScheduled || _overlayBusy) return;
    _overlayScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _overlayScheduled = false;
      if (!mounted) return;
      final controller = _controller;
      if (controller == null) return;
      if (_overlayBusy) return;
      _overlayBusy = true;
      try {
        await showGameOverlays(context, controller: controller, saves: _saves);
      } finally {
        _overlayBusy = false;
      }
    });
  }

  void _openDiplomacy() {
    final controller = _controller;
    if (controller == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DiplomacyOverviewSheet(controller: controller),
    );
  }

  void _openIntel() {
    final controller = _controller;
    if (controller == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => IntelOverviewSheet(controller: controller),
    );
  }

  Future<void> _openWar() async {
    final controller = _controller;
    if (controller == null) return;
    final mapEnabled = widget.mapData != null;
    final focus = await showModalBottomSheet<MapFocusRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => controller.activeWars.isEmpty
          ? WarSheet(controller: controller, mapEnabled: mapEnabled)
          : WarRoomSheet(
              controller: controller,
              mapEnabled: mapEnabled,
              initialWarId: controller.activeWars.first.id,
            ),
    );
    if (focus == null || !mounted) return;
    if (mapEnabled) {
      Navigator.of(context).pop(focus);
    }
  }

  Future<void> _openWorld() async {
    final controller = _controller;
    if (controller == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => WarSheet(controller: controller, initialIndex: 5),
    );
  }

  Future<void> _openInbox() async {
    final controller = _controller;
    if (controller == null) return;
    await showInboxSheet(
      context,
      controller: controller,
      onSection: _onSection,
    );
  }

  void _openHelp() {
    showDialog<void>(
      context: context,
      builder: (context) => TutorialDialog(onFinish: () {}),
    );
  }

  void _onSection(GameSection section) {
    switch (section) {
      case GameSection.map:
        Navigator.of(context).pop();
        return;
      case GameSection.economy:
        setState(() => _section = GameSection.economy);
        return;
      case GameSection.diplomacy:
        _openDiplomacy();
        return;
      case GameSection.war:
        _openWar();
        return;
      case GameSection.intel:
        _openIntel();
        return;
      case GameSection.world:
        _openWorld();
        return;
    }
  }

  Future<void> _save() async {
    final controller = _controller;
    if (controller == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SaveSlotsSheet(
        repository: _saves,
        state: controller.state,
        loadMode: false,
      ),
    );
  }

  Future<void> _load() async {
    final state = await showModalBottomSheet<sim.WorldState>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SaveSlotsSheet(repository: _saves, loadMode: true),
    );
    if (state != null && _controller != null) {
      _controller!.replace(state);
      _scheduleOverlays();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              AppColors.surfaceAlt,
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : controller == null
              ? _buildError()
              : ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => _buildGame(controller),
                ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: AppColors.text.withValues(alpha: 0.54),
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Не удалось открыть игру',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.text.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Назад'),
          ),
        ],
      ),
    );
  }

  Widget _buildGame(GameController controller) {
    final state = controller.state;
    final country = controller.country;
    final regionCount = state.regions.values
        .where((region) => region.countryId == country.id)
        .length;

    return Stack(
      children: [
        Column(
          children: [
            _buildTopBar(controller, regionCount),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _buildEconomyPanel(controller)),
                    const SizedBox(width: 12),
                    Expanded(flex: 4, child: _buildNewsPanel(state)),
                  ],
                ),
              ),
            ),
            _buildBottomBar(controller),
          ],
        ),
        if (controller.isAdvancing)
          Positioned.fill(
            child: AbsorbPointer(
              child: Container(
                color: AppColors.background.withValues(alpha: 0.85),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Мир пересчитывает ход…'),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopBar(GameController controller, int regionCount) {
    final country = controller.country;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Назад',
              ),
              const SizedBox(width: 4),
              CountryFlag(countryId: country.id, width: 32, height: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      country.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_formatDate(controller.state.date)} · день '
                      '${controller.state.day + 1} · регионов: $regionCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.55),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _save,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      controller.hasUnsavedChanges
                          ? Icons.save
                          : Icons.save_outlined,
                    ),
                    if (controller.hasUnsavedChanges)
                      Positioned(
                        right: -1,
                        top: -1,
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.warning,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                color: controller.hasUnsavedChanges ? AppColors.warning : null,
                tooltip: controller.hasUnsavedChanges
                    ? 'Сохранить — есть несохранённые изменения'
                    : 'Сохранить',
              ),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.folder_open),
                tooltip: 'Загрузить',
              ),
              IconButton(
                onPressed: () => showSettingsDialog(context),
                icon: const Icon(Icons.tune),
                tooltip: 'Настройки',
              ),
              IconButton(
                onPressed: _openHelp,
                icon: const Icon(Icons.school_outlined),
                tooltip: 'Как играть',
              ),
            ],
          ),
          const SizedBox(height: 6),
          GameStatChips(controller: controller),
        ],
      ),
    );
  }

  double _averageUnrest(sim.WorldState state, String countryId) {
    final game = _controller;
    if (game != null) return game.averageUnrestOf(countryId);
    var total = 0.0;
    var count = 0;
    for (final region in state.regions.values) {
      if (region.ownerId != countryId) continue;
      total += region.unrest;
      count += 1;
    }
    return count == 0 ? 0 : total / count;
  }

  String _budgetImpact(GameController controller, sim.CountryState candidate) {
    final impact = controller.budgetImpactOf(candidate);
    if (impact.isNeutral) return 'без изменений';
    final parts = <String>[];
    if (impact.revenueDelta.abs() >= 0.005) {
      parts.add('доход ${_signed(impact.revenueDelta)}/д');
    }
    if (impact.spendingDelta.abs() >= 0.005) {
      parts.add('расход ${_signed(impact.spendingDelta)}/д');
    }
    if (impact.balanceDelta.abs() >= 0.005) {
      parts.add('баланс ${_signed(impact.balanceDelta)}/д');
    }
    if (impact.growthDelta.abs() >= 0.0005) {
      parts.add('рост ${_signed(impact.growthDelta * 100, digits: 2)} п.п.');
    }
    return parts.join(' · ');
  }

  String _signed(double value, {int digits = 2}) {
    final text = value.toStringAsFixed(digits);
    return value > 0 ? '+$text' : text;
  }

  Widget _buildForecastCard(GameController controller) {
    final forecast = controller.forecast;
    final country = controller.country;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Прогноз бюджета',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'долговая нагрузка '
                  '${(controller.preview.interest / controller.preview.revenue * 100).clamp(0, 999).toStringAsFixed(1)}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.45),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final point in forecast)
                if (point.years == 1 || point.years == 3 || point.years == 5)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${point.years} год',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.45),
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ВВП ${_money(point.gdp)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'долг ${(point.debtRatio * 100).toStringAsFixed(0)}% ВВП',
                          style: TextStyle(
                            color: point.debtRatio > 0.8
                                ? const Color(0xFFC0392B)
                                : AppColors.text.withValues(alpha: 0.55),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Прогноз без случайных событий и войн. Сейчас: '
            '${_money(country.gdp)}, долг '
            '${(country.debtRatio * 100).toStringAsFixed(0)}% ВВП.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.35),
              fontSize: 9,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEconomyPanel(GameController controller) {
    final country = controller.country;
    final preview = controller.preview;
    final ranking = controller.worldRanking;
    final score = ranking.scoreOf(country.id);
    final ambition = sim.evaluateAmbition(controller.state, ranking);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Экономика',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SegmentedTabs(
          tabs: const [UiTab('Сводка'), UiTab('Бюджет'), UiTab('Отрасли')],
          selectedIndex: _economyTab,
          onSelected: (index) => setState(() => _economyTab = index),
        ),
        const SizedBox(height: 8),
      ],
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_economyTab == 0) ...[
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: [
              _Metric(
                label: 'ВВП на душу',
                value: '${_num(country.gdpPerCapita, 0)} \$',
              ),
              _Metric(
                label: 'Население',
                value: '${_num(country.population, 1)} млн',
              ),
              _Metric(
                label: 'Недовольство',
                value:
                    '${_averageUnrest(controller.state, country.id).toStringAsFixed(0)}%',
              ),
              _Metric(
                label: 'Легитимность',
                value: country.legitimacy.toStringAsFixed(0),
              ),
              _Metric(
                label: 'Коррупция',
                value: country.corruption.toStringAsFixed(0),
              ),
              _Metric(label: 'Власть', value: country.government.label),
              _Metric(
                label: 'Элиты',
                value: country.eliteSupport.toStringAsFixed(0),
              ),
              _Metric(
                label: 'Реваншизм',
                value: country.revanchism.toStringAsFixed(0),
              ),
              _Metric(label: 'Долг', value: _money(country.debt)),
              _Metric(label: 'Долг / ВВП', value: _pct(country.debtRatio)),
              _Metric(
                label: 'Инфраструктура',
                value: country.infrastructure.toStringAsFixed(0),
              ),
              _Metric(
                label: 'Технологии',
                value: country.tech.toStringAsFixed(1),
              ),
              _Metric(label: 'Армия', value: '${_num(country.army, 0)} тыс.'),
              _Metric(
                label: 'Резерв',
                value: '${_num(controller.armyReserve, 0)} тыс.',
              ),
              _Metric(
                label: 'Пополнение',
                value: '+${_num(preview.armyRecruited, 1)} тыс./день',
              ),
              _Metric(
                label: 'Людские ресурсы',
                value: '${_num(country.manpower * 1000, 0)} тыс.',
              ),
              _Metric(
                label: 'Место в мире',
                value: score == null
                    ? '—'
                    : '#${score.rank} из ${ranking.total}',
              ),
              _Metric(
                label: 'Влияние',
                value:
                    '${controller.state.influence}/${sim.WorldState.maxInfluence}',
              ),
            ],
          ),
          if (controller.armyRecruitPlan.maxThousands > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _openRecruitDialog(controller),
                icon: const Icon(Icons.groups_outlined, size: 16),
                label: const Text('Пополнить армию'),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            'Цель: ${controller.state.ambition.label} · '
            '${ambition.success ? 'выполнена' : 'в процессе'}',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showPoliticsDialog(context, controller),
              icon: const Icon(Icons.account_balance_outlined, size: 16),
              label: const Text('Политика'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showResourcesDialog(context, controller),
              icon: const Icon(Icons.inventory_2_outlined, size: 16),
              label: const Text('Ресурсы и снабжение'),
            ),
          ),
          if (controller.state.history.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showHistoryDialog(context, controller),
                icon: const Icon(Icons.show_chart, size: 16),
                label: const Text('Динамика'),
              ),
            ),
          if (controller.canFinishEarly)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _finishGame,
                icon: const Icon(Icons.flag_outlined, size: 16),
                label: const Text('Подвести итоги'),
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _InfoRow(
                  label: 'Доходы в день',
                  value: _money(preview.revenue),
                ),
                _InfoRow(
                  label: 'Из них торговля',
                  value: _money(sim.tradeIncome(controller.state, country.id)),
                ),
                _InfoRow(
                  label: 'Снабжение ресурсами',
                  value:
                      '${(controller.resourceSecurityOf(country.id) * 100).round()}%',
                  accent: controller.resourceSecurityOf(country.id) >= 0.75,
                ),
                _InfoRow(
                  label: 'Расходы в день',
                  value: _money(preview.spending),
                ),
                _InfoRow(
                  label: 'Проценты по долгу',
                  value: _money(preview.interest),
                ),
                _InfoRow(
                  label: 'Баланс',
                  value:
                      '${preview.balance >= 0 ? '+' : ''}${_money(preview.balance)}',
                  accent: preview.balance >= 0,
                ),
                _InfoRow(
                  label: 'Рост ВВП',
                  value:
                      '${(preview.growthAnnual * 100).toStringAsFixed(1)}% в год',
                ),
              ],
            ),
          ),
          if (preview.balance > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Половина профицита остаётся в казне, половина идёт '
                'на погашение долга.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.38),
                  fontSize: 10,
                  height: 1.35,
                ),
              ),
            ),
        ],
        if (_economyTab == 1) ...[
          const SizedBox(height: 12),
          _buildForecastCard(controller),
        ],
        if (_economyTab == 2) ...[
          const SizedBox(height: 12),
          _buildEconomyStructure(controller),
        ],
        if (_economyTab == 1) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final preset in BudgetPreset.values)
                OutlinedButton(
                  onPressed: () => controller.applyBudgetPreset(preset),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: Text(
                    preset.label,
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => showBudgetDraftDialog(context, controller),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                icon: const Icon(Icons.edit_note, size: 16),
                label: const Text('Черновик', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Бюджет',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          _SliderRow(
            title: 'Налоги',
            valueLabel: _pct(country.taxRate),
            value: country.taxRate,
            min: 0.15,
            max: 0.45,
            divisions: 30,
            onChanged: controller.setTaxRate,
            hint: 'Доходы растут, но высокая ставка бьёт по стабильности.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                taxRate: (country.taxRate + 0.01).clamp(0.15, 0.45),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _SliderRow(
            title: 'Армия',
            valueLabel: _pct(country.militaryShare),
            value: country.militaryShare,
            min: 0.01,
            max: 0.10,
            divisions: 18,
            onChanged: controller.setMilitaryShare,
            hint: 'Больше армии — больше содержания и меньше социальных расходов.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                militaryShare: (country.militaryShare + 0.005).clamp(
                  0.01,
                  0.10,
                ),
              ),
            ),
          ),
          _SliderRow(
            title: 'Социальная сфера',
            valueLabel: _pct(country.socialShare),
            value: country.socialShare,
            min: 0.05,
            max: 0.25,
            divisions: 40,
            onChanged: controller.setSocialShare,
            hint: 'Снижает недовольство и поддерживает легитимность.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                socialShare: (country.socialShare + 0.005).clamp(0.05, 0.25),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Развитие и безопасность',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          _SliderRow(
            title: 'Разведка',
            valueLabel: _pct(country.intelShare),
            value: country.intelShare,
            min: 0.002,
            max: 0.02,
            divisions: 18,
            onChanged: controller.setIntelShare,
            hint: 'Повышает шансы разведки и контрразведки.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                intelShare: (country.intelShare + 0.001).clamp(0.002, 0.02),
              ),
            ),
          ),
          _SliderRow(
            title: 'Инфраструктура',
            valueLabel: _pct(country.infraShare),
            value: country.infraShare,
            min: 0.01,
            max: 0.08,
            divisions: 14,
            onChanged: controller.setInfraShare,
            hint: 'Долгосрочный рост ВВП и развитие регионов.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                infraShare: (country.infraShare + 0.005).clamp(0.01, 0.08),
              ),
            ),
          ),
          _SliderRow(
            title: 'Наука',
            valueLabel: _pct(country.researchShare),
            value: country.researchShare,
            min: 0.002,
            max: 0.03,
            divisions: 28,
            onChanged: controller.setResearchShare,
            hint: 'Технологии усиливают экономику и армию.',
            impact: _budgetImpact(
              controller,
              country.copyWith(
                researchShare: (country.researchShare + 0.001).clamp(
                  0.002,
                  0.03,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Всего расходов: ${_pct(country.totalSpendingShare)} ВВП',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
    return _Panel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxHeight < 220) {
            return SingleChildScrollView(
              key: ValueKey('economy-compact-$_economyTab'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(children: [header, content]),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey('economy-tab-$_economyTab'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: content,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEconomyStructure(GameController controller) {
    final country = controller.country;
    const sectorLabels = {
      'agriculture': 'Сельское хозяйство',
      'energy': 'Энергетика',
      'industry': 'Промышленность',
      'services': 'Услуги',
      'technology': 'Технологии',
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Структура экономики',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 150,
                child: _InfoRow(
                  label: 'Инфляция',
                  value: '${country.inflation.toStringAsFixed(1)}%',
                ),
              ),
              SizedBox(
                width: 150,
                child: _InfoRow(
                  label: 'Безработица',
                  value: '${country.unemployment.toStringAsFixed(1)}%',
                ),
              ),
              SizedBox(
                width: 160,
                child: _InfoRow(
                  label: 'Неравенство',
                  value: '${(country.inequality * 100).toStringAsFixed(0)}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final entry in sectorLabels.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.65),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: (country.sectorShares[entry.key] ?? 0).clamp(
                          0.0,
                          1.0,
                        ),
                        backgroundColor: AppColors.border,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${((country.sectorShares[entry.key] ?? 0) * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Наука: ${country.researchFocus.label} · '
            '${country.tech.toStringAsFixed(1)} тех. · '
            '${country.researchPoints.toStringAsFixed(0)}/100 очков',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final focus in sim.ResearchFocus.values)
                ChoiceChip(
                  label: Text(focus.label),
                  selected: country.researchFocus == focus,
                  onSelected: (_) => controller.setResearchFocus(focus),
                  labelStyle: const TextStyle(fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNewsPanel(sim.WorldState state) {
    final filtered = state.news
        .where((item) => _matchesNewsFilter(item, _newsFilter))
        .toList(growable: false);
    return _Panel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 150;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Новости',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${filtered.length}/${state.news.length}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.45),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 32,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const {
                          'all': 'Все',
                          'war': 'Война',
                          'economy': 'Экономика',
                          'diplomacy': 'Дипломатия',
                          'politics': 'Политика',
                        }.entries) ...[
                          ChoiceChip(
                            label: Text(
                              entry.value,
                              style: const TextStyle(fontSize: 10),
                            ),
                            selected: _newsFilter == entry.key,
                            onSelected: (_) =>
                                setState(() => _newsFilter = entry.key),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'В этой категории пока тихо.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.45),
                            fontSize: 12,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 8),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          return _NewsCard(item: item);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _matchesNewsFilter(sim.NewsItem item, String filter) {
    return switch (filter) {
      'war' =>
        item.type == 'war' ||
            item.type == 'military' ||
            item.type == 'alliance',
      'economy' => item.type == 'economy' || item.type == 'tech',
      'diplomacy' =>
        item.type == 'diplomacy' ||
            item.type == 'intel' ||
            item.type == 'security',
      'politics' =>
        item.type == 'politics' ||
            item.type == 'event' ||
            item.type == 'disaster',
      _ => true,
    };
  }

  Widget _buildBottomBar(GameController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: CommandCenterBar(
        active: _section,
        compact: true,
        onSelect: _onSection,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InboxButton(
              count: controller.inboxActionCount,
              onPressed: _openInbox,
            ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: controller.isAdvancing ? null : _advanceDay,
              icon: controller.isAdvancing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.skip_next, size: 20),
              label: Text(controller.isAdvancing ? '…' : 'День'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: child,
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
      width: 130,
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
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.5),
                fontSize: 11,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: accent ? const Color(0xFF1E8E5A) : AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatefulWidget {
  const _SliderRow({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.hint,
    this.impact,
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final String? hint;
  final String? impact;

  @override
  State<_SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<_SliderRow> {
  double? _draft;
  bool _dragging = false;

  double get _current => (_draft ?? widget.value).clamp(widget.min, widget.max);

  @override
  void didUpdateWidget(covariant _SliderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && oldWidget.value != widget.value) {
      _draft = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _current == widget.value
        ? widget.valueLabel
        : '${(_current * 100).toStringAsFixed(1)}%';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(widget.title, style: const TextStyle(fontSize: 12)),
            ),
            Text(
              label,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.6),
                fontSize: 11,
              ),
            ),
          ],
        ),
        SizedBox(
          height: 26,
          child: Slider(
            value: _current,
            min: widget.min,
            max: widget.max,
            divisions: widget.divisions,
            label: label,
            onChangeStart: (_) => _dragging = true,
            onChanged: (value) => setState(() => _draft = value),
            onChangeEnd: (value) {
              _dragging = false;
              widget.onChanged(value);
            },
          ),
        ),
        if (widget.hint != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              widget.hint!,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.35),
                fontSize: 9,
              ),
            ),
          ),
        if (widget.impact != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Шаг вверх: ${widget.impact}',
              style: TextStyle(
                color: const Color(0xFF1E8E5A).withValues(alpha: 0.75),
                fontSize: 9,
              ),
            ),
          ),
      ],
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.item});

  final sim.NewsItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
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
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                _formatDay(item.day),
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.38),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.body,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.62),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveSlotsSheet extends StatefulWidget {
  const _SaveSlotsSheet({
    required this.repository,
    required this.loadMode,
    this.state,
  });

  final SaveRepository repository;
  final bool loadMode;
  final sim.WorldState? state;

  @override
  State<_SaveSlotsSheet> createState() => _SaveSlotsSheetState();
}

class _SaveSlotsSheetState extends State<_SaveSlotsSheet> {
  static const List<int> _slots = [0, 1, 2, 3];

  final Map<int, SaveSlotInfo?> _infos = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadInfos();
  }

  Future<void> _loadInfos() async {
    for (final slot in _slots) {
      _infos[slot] = await widget.repository.info(slot);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save(int slot) async {
    final state = widget.state;
    if (state == null || _busy) return;
    if (_infos[slot] != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Перезаписать сохранение?'),
          content: Text(
            'Слот $slot уже содержит партию '
            '${_infos[slot]!.countryName} (день ${_infos[slot]!.day + 1}).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Перезаписать'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await widget.repository.save(slot, state);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Сохранено в слот $slot')));
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось сохранить: $error')));
    }
  }

  Future<void> _load(int slot) async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = await widget.repository.load(slot);
    if (!mounted) return;
    if (state == null) {
      setState(() => _busy = false);
      final error = widget.repository.lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Слот пуст или сохранение повреждено')),
      );
      return;
    }
    if (widget.repository.lastError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(widget.repository.lastError!)));
    }
    Navigator.of(context).pop(state);
  }

  Future<void> _export() async {
    final state = widget.state;
    if (state == null || _busy) return;
    setState(() => _busy = true);
    try {
      final text = SaveTransfer.exportState(state);
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сохранение скопировано в буфер обмена')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Импорт сохранения'),
        content: SizedBox(
          width: 560,
          child: TextField(
            controller: controller,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Вставь текст сохранения GEO1:…',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData('text/plain');
              if (data?.text != null) controller.text = data!.text!;
            },
            child: const Text('Вставить'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Импорт'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.trim().isEmpty || !mounted) return;

    try {
      final state = SaveTransfer.importState(text);
      if (!mounted) return;
      Navigator.of(context).pop(state);
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось импортировать: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось импортировать: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.86,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.text.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.loadMode ? 'Загрузить игру' : 'Сохранить игру',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    if (widget.state != null)
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _export,
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: const Text('Экспорт'),
                      ),
                    if (widget.loadMode) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _import,
                        icon: const Icon(Icons.download, size: 18),
                        label: const Text('Импорт'),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        children: [
                          for (final slot in _slots)
                            _slotTile(slot, _infos[slot]),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slotTile(int slot, SaveSlotInfo? info) {
    final isAutosave = slot == SaveRepository.autosaveSlot;
    final title = isAutosave ? 'Автосохранение' : 'Слот $slot';
    final subtitle = info == null
        ? 'Пусто'
        : '${info.countryName} · ${_formatDate(info.date)} · день ${info.day + 1}';

    Widget? action;
    if (widget.loadMode) {
      if (info != null) {
        action = FilledButton(
          onPressed: _busy ? null : () => _load(slot),
          child: const Text('Загрузить'),
        );
      }
    } else if (!isAutosave) {
      action = FilledButton(
        onPressed: _busy ? null : () => _save(slot),
        child: const Text('Сохранить'),
      );
    } else {
      action = Text(
        'авто',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.4),
          fontSize: 11,
        ),
      );
    }

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: action,
    );
  }
}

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

String _formatDay(int day) {
  final date = sim.WorldState.startDate.add(Duration(days: day));
  return '${date.day} ${_months[date.month - 1]}';
}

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

String _pct(double value) => '${(value * 100).toStringAsFixed(1)}%';
