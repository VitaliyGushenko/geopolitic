import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/game/new_game_setup.dart';
import '../../services/game/save_repository.dart';
import '../../services/game/country_archetype.dart';
import '../../services/game/seed_code.dart';
import '../../services/game/world_factory.dart';
import '../../services/localization/app_strings.dart';
import '../about/about_dialog.dart';
import '../../services/settings/app_settings.dart';
import '../../services/settings/feedback_service.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/game_hud.dart';
import '../common/ui_kit.dart';
import '../endgame/ambition_dialog.dart';
import '../endgame/goal_progress_sheet.dart';
import '../game/advisor_sheet.dart';
import '../game/command_center.dart';
import '../game/day_summary_sheet.dart';
import '../game/game_flow.dart';
import '../game/game_screen.dart';
import '../game/inbox_sheet.dart';
import '../game/intel_overview_sheet.dart';
import '../game/war_sheet.dart';
import '../game/war_room_sheet.dart';
import '../game/diplomacy_desk_sheet.dart';
import '../news/world_chronicle_sheet.dart';
import '../settings/settings_dialog.dart';
import '../start/difficulty_ui.dart';
import '../start/game_setup_labels.dart';
import '../tutorial/help_reference_sheet.dart';
import 'diplomacy_sheet.dart';
import 'front_painter.dart';
import 'garrison_dialog.dart';
import 'map_data.dart';
import 'map_effects_painter.dart';
import 'map_focus.dart';
import 'map_layers.dart';
import 'map_painter.dart';
import 'movement_painter.dart';
import 'region_inspector_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.continueGame = false,
    this.repository,
    this.initialData,
    this.initialGame,
    this.loadSlot,
    this.aiDifficulty = sim.AiDifficulty.normal,
    this.scenario = WorldScenario.standard,
    this.challenge = sim.GameChallenge.none,
    this.horizonDays = 1825,
    this.seed,
    this.newGame,
  });

  final bool continueGame;
  final SaveRepository? repository;
  final WorldMapData? initialData;
  final GameController? initialGame;

  /// Загрузить конкретный слот при открытии карты.
  final int? loadSlot;
  final sim.AiDifficulty aiDifficulty;
  final WorldScenario scenario;
  final sim.GameChallenge challenge;
  final int horizonDays;
  final int? seed;

  /// Параметры, выбранные на экране «Новая игра». Если заданы, карта
  /// открывается в режиме выбора страны для новой партии.
  final NewGameSetup? newGame;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  static const double _mapSize = 2048;

  sim.AiDifficulty get _difficulty =>
      widget.newGame?.difficulty ?? widget.aiDifficulty;
  WorldScenario get _scenario =>
      widget.newGame?.scenario ?? widget.scenario;
  sim.GameChallenge get _challenge =>
      widget.newGame?.challenge ?? widget.challenge;
  int get _horizonDays => widget.newGame?.horizonDays ?? widget.horizonDays;
  int? get _seed => widget.newGame?.seed ?? widget.seed;

  final TransformationController _controller = TransformationController();
  late final SaveRepository _saves;
  MapColors? _colors;

  WorldMapData? _data;
  List<MapCountry> _labelCountries = const [];
  MapRegion? _selectedRegion;
  String? _selectedCountry;
  GameController? _game;
  double _cameraScale = 1;
  bool _loading = true;
  bool _fitted = false;
  String? _error;
  Size _viewport = Size.zero;
  bool _overlayBusy = false;
  bool _overlayScheduled = false;
  bool _modalOpen = false;
  bool _daySummaryOpen = false;
  bool _allowPop = false;
  bool _tutorialPending = false;
  bool _childScreenOpen = false;
  bool _pendingGameRefresh = false;
  bool _hintShowing = false;
  int _advisorDismissedDay = -1;
  sim.WorldState? _territoryState;
  int _ownershipSignature = 0;
  int _occupationSignature = 0;
  Map<String, String> _occupationsCache = const {};
  Map<String, String> _ownersCache = const {};
  Map<String, Set<String>> _controlledCache = const {};
  Set<String> _changedTerritoryCache = const {};
  Map<String, ui.Path> _ownerBorderCache = const {};
  sim.WorldState? _rebelState;
  Set<String> _rebelCache = const {};

  late final AnimationController _warPulse;
  late final AnimationController _territoryPulse;
  Map<String, String> _lastOwners = const {};
  Map<String, String> _changedOwners = const {};
  bool _territoryInitialized = false;

  MapLayer _mapLayer = MapLayer.political;
  bool _warMode = false;
  bool _warHelpCollapsed = false;
  String? _warSourceId;
  String? _warTargetId;
  String? _redeployTargetId;
  _WarAction _warAction = _WarAction.attack;
  double _redeployAmount = 0;
  double _attackTroops = 0;
  Set<String> _frontSelection = {};
  double _frontShare = 1.0;

  Set<String> _conflictCountryIds = const {};
  Map<String, Color> _conflictSideColors = const {};
  String _conflictTitle = '';
  String? _conflictWarId;
  String? _focusAllianceId;
  bool _focusIsAlliance = false;
  String _focusSubtitle = 'Конфликт на карте';
  String _focusFounderName = '';

  @override
  void initState() {
    super.initState();
    _warPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _territoryPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _saves = widget.repository ?? SaveRepository();
    final initialGame = widget.initialGame;
    if (initialGame != null) {
      _game = initialGame;
      _game!.addListener(_onGameChanged);
      _selectedCountry = initialGame.state.playerCountryId;
    }
    _controller.addListener(_onTransformChanged);
    AppSettings.instance.addListener(_onSettingsChanged);
    _load();
  }

  void _onSettingsChanged() {
    final data = _data;
    if (data != null) {
      _colors = MapColors(
        data.colorIndex,
        colorblind: AppSettings.instance.colorblind,
      );
    }
    if (AppSettings.instance.reduceMotion) {
      _warPulse.stop();
      _warPulse.value = 0;
      _territoryPulse.stop();
      _territoryPulse.value = 1;
      _changedOwners = const {};
    }
    _syncWarPulse();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _game?.removeListener(_onGameChanged);
    _game?.dispose();
    _controller.removeListener(_onTransformChanged);
    AppSettings.instance.removeListener(_onSettingsChanged);
    _warPulse.dispose();
    _territoryPulse.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _controller.value.getMaxScaleOnAxis();
    // Перерисовываем карту не на каждый пиксель жеста, а при заметном
    // изменении масштаба: подписи и слои не должны тормозить панораму.
    if ((scale - _cameraScale).abs() > 0.02) {
      setState(() => _cameraScale = scale);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = widget.initialData ?? await WorldMapData.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _colors = MapColors(
          data.colorIndex,
          colorblind: AppSettings.instance.colorblind,
        );
        _labelCountries = _pickLabelCountries(data);
      });
      if (_game != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusCountry(_game!.state.playerCountryId);
        });
      } else if (widget.continueGame || widget.loadSlot != null) {
        await _loadFromSlot(widget.loadSlot ?? SaveRepository.autosaveSlot);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_fitted) _fitWorld();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Не удалось загрузить карту: $error';
      });
    }
  }

  Future<void> _loadFromSlot(int slot) async {
    var state = await _saves.load(slot);
    if (!mounted) return;
    if (state == null) {
      setState(() => _loading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_fitted) _fitWorld();
      });
      final error = _saves.lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Сохранение не найдено'),
          duration: Duration(seconds: error == null ? 3 : 7),
        ),
      );
      return;
    }

    final data = _data;
    var loaded = data == null
        ? state
        : WorldFactory.attachNeighbors(state, data);
    if (data != null) {
      loaded = WorldFactory.attachCountryMetadata(loaded, data);
    }
    loaded = WorldFactory.ensureArmies(loaded);

    final game = GameController(loaded);
    game.addListener(_onGameChanged);
    setState(() {
      _game = game;
      _selectedCountry = loaded.playerCountryId;
      _selectedRegion = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusCountry(loaded.playerCountryId);
    });
    _scheduleOverlays();
  }

  void _onGameChanged() {
    if (!mounted) return;
    final game = _game;
    if (game == null) return;
    if (_childScreenOpen) {
      _pendingGameRefresh = true;
      return;
    }
    _syncGameState(game);
  }

  void _syncGameState(GameController game) {
    _updateTerritoryTransition(game.state);
    setState(() {
      _sanitizeWarSelection();
      _sanitizeConflict();
    });
    _syncWarPulse();
    _scheduleOverlays();
    _maybeShowContextHint();
  }

  void _syncAfterChild() {
    final game = _game;
    if (game == null) return;
    _pendingGameRefresh = false;
    _syncGameState(game);
  }

  void _syncWarPulse() {
    final active =
        _warSourceId != null &&
        (_warTargetId != null || _redeployTargetId != null);
    if (active && !AppSettings.instance.reduceMotion) {
      if (!_warPulse.isAnimating) _warPulse.repeat();
    } else {
      if (_warPulse.isAnimating) _warPulse.stop();
      _warPulse.value = 0;
    }
  }

  void _updateTerritoryTransition(sim.WorldState state) {
    final current = <String, String>{
      for (final region in state.regions.values) region.id: region.ownerId,
    };
    if (!_territoryInitialized) {
      _lastOwners = current;
      _territoryInitialized = true;
      return;
    }
    final changed = <String, String>{};
    for (final entry in current.entries) {
      final oldOwner = _lastOwners[entry.key];
      if (oldOwner != null && oldOwner != entry.value) {
        changed[entry.key] = oldOwner;
      }
    }
    _lastOwners = current;
    if (changed.isEmpty) return;
    if (AppSettings.instance.reduceMotion) {
      _changedOwners = const {};
      _territoryPulse.value = 1;
      return;
    }
    _changedOwners = changed;
    _territoryPulse.forward(from: 0);
  }

  void _maybeShowContextHint() {
    final game = _game;
    if (game == null ||
        !game.state.tutorialDone ||
        _hintShowing ||
        _modalOpen ||
        _daySummaryOpen) {
      return;
    }
    final hint = _pickContextHint(game);
    if (hint == null) return;
    _hintShowing = true;
    game.markHintSeen(hint.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hintShowing = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          elevation: 6,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 76),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.25)),
          ),
          duration: const Duration(seconds: 10),
          content: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      hint.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      hint.body,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.65),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            textColor: AppColors.primary,
            label: switch (hint.id) {
              'war' => 'Штаб',
              'alliance' => 'Союзы',
              'intel' => 'Разведка',
              'embargo' => 'Дипломатия',
              'crisis' => 'Мир',
              _ => 'Открыть',
            },
            onPressed: () => _openHintAction(hint.id),
          ),
        ),
      );
    });
  }

  void _openHintAction(String id) {
    switch (id) {
      case 'war':
        _openWar();
        return;
      case 'alliance':
      case 'crisis':
        _openWorld();
        return;
      case 'intel':
        _openIntel();
        return;
      case 'embargo':
        _openDiplomacy();
        return;
    }
  }

  _ContextHint? _pickContextHint(GameController game) {
    final state = game.state;
    final playerId = state.playerCountryId;
    if (state.wars.any((war) => war.involves(playerId)) &&
        !game.hasSeenHint('war')) {
      return const _ContextHint(
        id: 'war',
        title: 'Первая война',
        body:
            'Выбери свою область, затем цель на карте. Следи за гарнизонами '
            'и снабжением — одного числа армии мало.',
      );
    }
    if (state.alliances.any((alliance) => alliance.involves(playerId)) &&
        !game.hasSeenHint('alliance')) {
      return const _ContextHint(
        id: 'alliance',
        title: 'Союз',
        body:
            'Союзники голосуют, помогают в войне и дают торговлю. '
            'Следи за их интересами и обязательствами.',
      );
    }
    if (state.intelMissions.any((mission) => mission.actorId == playerId) &&
        !game.hasSeenHint('intel')) {
      return const _ContextHint(
        id: 'intel',
        title: 'Разведка',
        body:
            'Разведданные живут 30 дней. Контрразведка цели снижает шанс '
            'операции, а провал раскрывает исполнителя.',
      );
    }
    if (state.embargoes.any((embargo) => embargo.senderId == playerId) &&
        !game.hasSeenHint('embargo')) {
      return const _ContextHint(
        id: 'embargo',
        title: 'Эмбарго',
        body:
            'Эмбарго бьёт по снабжению цели, но рвёт торговлю. '
            'Проверь, зависит ли цель от твоих ресурсов.',
      );
    }
    if (state.crises.isNotEmpty && !game.hasSeenHint('crisis')) {
      return const _ContextHint(
        id: 'crisis',
        title: 'Кризисы мира',
        body:
            'Политические кризисы ИИ видны в новостях и на вкладке «Мир». '
            'Они ослабляют страну и делают её уязвимее.',
      );
    }
    return null;
  }

  void _sanitizeConflict() {
    final game = _game;
    if (game == null) {
      _clearConflictState();
      return;
    }
    final warId = _conflictWarId;
    if (warId != null && game.state.wars.every((war) => war.id != warId)) {
      _clearConflictState();
      return;
    }
    final allianceId = _focusAllianceId;
    if (allianceId != null &&
        game.state.alliances.every((alliance) => alliance.id != allianceId)) {
      _clearConflictState();
    }
  }

  void _scheduleOverlays() {
    if (_overlayScheduled || _overlayBusy) return;
    _overlayScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _overlayScheduled = false;
      if (!mounted) return;
      await _showOverlays();
    });
  }

  Future<void> _showOverlays() async {
    if (_overlayBusy) return;
    _overlayBusy = true;
    try {
      final game = _game;
      if (game == null || !mounted) return;
      final tutorial = _tutorialPending;
      _tutorialPending = false;
      final snapshot = game.state;
      await showGameOverlays(
        context,
        controller: game,
        saves: _saves,
        tutorialPending: tutorial,
        onReplayWorld: () => _replayWorld(snapshot),
        onOpenCountry: _showForeignCountry,
        onOpenWar: _openWarWithId,
      );
    } finally {
      _overlayBusy = false;
    }
  }

  void _sanitizeWarSelection() {
    final game = _game;
    if (game == null) {
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
      return;
    }
    final playerId = game.state.playerCountryId;
    final source = _warSourceId == null
        ? null
        : game.state.regions[_warSourceId];
    if (source == null || source.controllerId != playerId) {
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
    }
    if (_warTargetId != null && !game.state.regions.containsKey(_warTargetId)) {
      _warTargetId = null;
    }
    if (_warSourceId != null &&
        _warTargetId != null &&
        game.warForAttack(_warSourceId!, _warTargetId!) == null) {
      _warTargetId = null;
    }
    final redeploy = _redeployTargetId == null
        ? null
        : game.state.regions[_redeployTargetId];
    if (redeploy == null || redeploy.controllerId != playerId) {
      _redeployTargetId = null;
    }
    _frontSelection = _frontSelection
        .where((id) => game.state.regions[id]?.controllerId == playerId)
        .toSet();
  }

  void _handleWarTap(MapRegion? mapRegion, GameController game) {
    if (mapRegion == null) {
      setState(() {
        _warSourceId = null;
        _warTargetId = null;
        _redeployTargetId = null;
      });
      return;
    }
    final region = game.state.regions[mapRegion.id];
    if (region == null) return;
    final playerId = game.state.playerCountryId;

    if (_warAction == _WarAction.front) {
      if (region.controllerId != playerId) {
        _showSnack('Для фронта выбирай свои регионы');
        return;
      }
      setState(() {
        if (!_frontSelection.add(region.id)) {
          _frontSelection.remove(region.id);
        }
        _selectedRegion = mapRegion;
      });
      return;
    }

    if (_warAction == _WarAction.redeploy && _warSourceId != null) {
      if (region.controllerId != playerId || region.id == _warSourceId) {
        _showSnack('Выбери другую свою область для передислокации');
        return;
      }
      final source = game.state.regions[_warSourceId!];
      final maxMove = math.min(source?.troops ?? 0, game.armyMovementRemaining);
      setState(() {
        _redeployTargetId = region.id;
        _redeployAmount = maxMove;
        _selectedRegion = mapRegion;
      });
      return;
    }

    if (_warSourceId == null) {
      if (region.controllerId != playerId) {
        _showSnack('Сначала выбери свою область');
        return;
      }
      setState(() {
        _warSourceId = region.id;
        _warTargetId = null;
        _redeployTargetId = null;
        _warAction = _warAction == _WarAction.redeploy
            ? _WarAction.redeploy
            : _WarAction.attack;
        _selectedRegion = mapRegion;
      });
      return;
    }

    if (region.id == _warSourceId) {
      setState(() {
        _warSourceId = null;
        _warTargetId = null;
        _redeployTargetId = null;
      });
      return;
    }

    if (region.controllerId == playerId) {
      setState(() {
        _warSourceId = region.id;
        _warTargetId = null;
        _redeployTargetId = null;
        _warAction = _warAction == _WarAction.redeploy
            ? _WarAction.redeploy
            : _WarAction.attack;
        _selectedRegion = mapRegion;
      });
      return;
    }

    final war = game.warForAttack(_warSourceId!, region.id);
    if (war == null) {
      _showSnack('Нет общей границы или войны с этой областью');
      return;
    }
    setState(() {
      _warTargetId = region.id;
      _redeployTargetId = null;
      _selectedRegion = mapRegion;
      _attackTroops = game.state.regions[_warSourceId!]?.troops ?? 0;
    });
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Марши, которые игрок имеет право видеть: свои всегда, чужие — после
  /// успешной разведки по стране.
  List<sim.ArmyMovement> _visibleMovements(GameController game) {
    return visibleMovementsFor(
      movements: game.movements,
      playerCountryId: game.state.playerCountryId,
      isIntelRevealed: game.isIntelRevealed,
    );
  }

  Future<void> _showMovementsDialog(GameController game) async {
    final movements = [..._visibleMovements(game)]..sort(_sortMovements(game));
    if (movements.isEmpty) {
      _showSnack('Сейчас никто не перемещает войска');
      return;
    }
    await _showMovementList(
      game,
      movements,
      title: 'Марши · ${movements.length}',
    );
  }

  Future<void> _showMovementMarker(
    GameController game,
    MovementMarker marker,
  ) async {
    final movements = [...marker.movements]..sort(_sortMovements(game));
    await _showMovementList(
      game,
      movements,
      title: movements.length == 1
          ? 'Марш'
          : 'Колонны рядом · ${movements.length}',
    );
  }

  int Function(sim.ArmyMovement, sim.ArmyMovement) _sortMovements(
    GameController game,
  ) {
    final playerId = game.state.playerCountryId;
    return (a, b) {
      final byPlayer =
          (a.countryId == playerId ? 0 : 1) - (b.countryId == playerId ? 0 : 1);
      if (byPlayer != 0) return byPlayer;
      final byDays = a.remainingDays.compareTo(b.remainingDays);
      if (byDays != 0) return byDays;
      return a.id.compareTo(b.id);
    };
  }

  Future<void> _showMovementList(
    GameController game,
    List<sim.ArmyMovement> movements, {
    required String title,
  }) async {
    final playerId = game.state.playerCountryId;
    await showDialog<void>(
      context: context,
      builder: (context) {
        var current = movements;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(title),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520, maxHeight: 460),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: current.length,
                separatorBuilder: (_, _) => const Divider(height: 10),
                itemBuilder: (context, index) {
                  final movement = current[index];
                  final country = game.state.countries[movement.countryId];
                  final own = movement.countryId == playerId;
                  final total = movement.totalDays;
                  final destination = movement.toReserve
                      ? 'резерв'
                      : game.regionName(movement.destinationRegionId);
                  return Semantics(
                    container: true,
                    label:
                        '${country?.name ?? movement.countryId}, '
                        '${game.regionName(movement.originRegionId)} в '
                        '$destination, ${_num(movement.troops, 1)} тыс., '
                        'осталось ${movement.remainingDays} дн.',
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CountryFlag(
                          countryId: movement.countryId,
                          width: 24,
                          height: 15,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${country?.name ?? movement.countryId}'
                                '${own ? ' · ваши' : ''}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${game.regionName(movement.originRegionId)} → '
                                '$destination',
                                style: const TextStyle(fontSize: 11),
                              ),
                              Text(
                                '${_num(movement.troops, 1)} тыс. · '
                                '${movement.mode.label} · '
                                '${movement.remainingDays} из $total дн.',
                                style: TextStyle(
                                  color: AppColors.text.withValues(alpha: 0.72),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (own)
                          IconButton(
                            onPressed: () {
                              final outcome = game.cancelMovement(movement.id);
                              if (outcome.ok) {
                                setDialogState(() {
                                  current = current
                                      .where((item) => item.id != movement.id)
                                      .toList(growable: false);
                                });
                                FeedbackService.success();
                              } else {
                                FeedbackService.warning();
                              }
                              _showSnack(outcome.message);
                            },
                            tooltip: 'Отменить марш',
                            icon: const Icon(Icons.close, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Закрыть'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _quickSave() async {
    final game = _game;
    if (game == null) return;
    await _saves.autosave(game.state);
    game.markSaved();
    if (mounted) _showSnack('Сохранено');
  }

  void _toggleWarMode() {
    FeedbackService.tap();
    setState(() {
      _warMode = !_warMode;
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
      _warAction = _WarAction.attack;
      _frontSelection = {};
      _frontShare = 1.0;
      _selectedRegion = null;
      _clearConflictState();
    });
    _syncWarPulse();
  }

  void _clearConflictState() {
    _conflictCountryIds = const {};
    _conflictSideColors = const {};
    _conflictTitle = '';
    _conflictWarId = null;
    _focusAllianceId = null;
    _focusIsAlliance = false;
    _focusSubtitle = 'Конфликт на карте';
    _focusFounderName = '';
  }

  void _clearConflict() {
    if (_conflictCountryIds.isEmpty) return;
    setState(_clearConflictState);
  }

  Matrix4 _cameraMatrix(double scale, double dx, double dy) {
    return Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, dx)
      ..setEntry(1, 3, dy);
  }

  void _fitWorld() {
    final data = _data;
    if (data == null || _viewport.width <= 0 || _viewport.height <= 0) return;

    final bounds = data.bounds;
    final worldWidth = bounds.width * _mapSize;
    final worldHeight = bounds.height * _mapSize;
    if (worldWidth <= 0 || worldHeight <= 0) return;

    final fit = math.min(
      _viewport.width / worldWidth,
      _viewport.height / worldHeight,
    );
    final scale = (fit * 0.96).clamp(0.05, 4.0);
    final center = Offset(
      bounds.center.dx * _mapSize,
      bounds.center.dy * _mapSize,
    );
    final dx = _viewport.width / 2 - center.dx * scale;
    final dy = _viewport.height / 2 - center.dy * scale;

    _controller.value = _cameraMatrix(scale, dx, dy);

    setState(() {
      _cameraScale = scale;
      _fitted = true;
      _loading = false;
      _selectedRegion = null;
      _selectedCountry = null;
      _clearConflictState();
    });
  }

  void _focusCountry(String countryId) {
    final country = _data?.country(countryId);
    if (country == null || _viewport.width <= 0 || _viewport.height <= 0) {
      return;
    }

    final bounds = country.bounds;
    if (bounds.width <= 0 || bounds.height <= 0) return;

    final target = math.min(
      _viewport.width / (bounds.width * _mapSize),
      _viewport.height / (bounds.height * _mapSize),
    );
    // Крупные страны (Россия, США) не помещаются на экран целиком:
    // при фокусе важно показать регионы, а не весь контур.
    final scale = (target * 0.8).clamp(1.0, 10.0);
    final label = country.label == Offset.zero ? bounds.center : country.label;
    final center = Offset(label.dx * _mapSize, label.dy * _mapSize);
    final dx = _viewport.width / 2 - center.dx * scale;
    final dy = _viewport.height / 2 - center.dy * scale;

    _controller.value = _cameraMatrix(scale, dx, dy);

    setState(() {
      _selectedCountry = countryId;
      _selectedRegion = null;
      _cameraScale = scale;
      _fitted = true;
      _loading = false;
    });
  }

  void _zoomBy(double factor) {
    if (_viewport.width <= 0 || _viewport.height <= 0) return;
    final center = _viewport.center(Offset.zero);
    final scene = _controller.toScene(center);
    final current = _controller.value.getMaxScaleOnAxis();
    final scale = (current * factor).clamp(0.05, 12.0);

    final dx = _viewport.width / 2 - scene.dx * scale;
    final dy = _viewport.height / 2 - scene.dy * scale;

    _controller.value = _cameraMatrix(scale, dx, dy);
  }

  void _handleTap(TapUpDetails details) {
    final data = _data;
    if (data == null) return;

    final scene = _controller.toScene(details.localPosition);
    final point = Offset(scene.dx / _mapSize, scene.dy / _mapSize);
    final region = data.regionAt(point);
    final game = _game;

    if (game == null) {
      setState(() {
        _selectedRegion = region;
        _selectedCountry = region?.country;
      });
      return;
    }

    if (_warMode) {
      final movementMarker = movementMarkerAt(
        data: data,
        movements: _visibleMovements(game),
        point: point,
        cameraScale: _cameraScale,
        mapSize: _mapSize,
      );
      if (movementMarker != null) {
        _showMovementMarker(game, movementMarker);
        return;
      }
      _handleWarTap(region, game);
      _syncWarPulse();
      return;
    }

    if (region == null) {
      setState(() => _selectedCountry = game.state.playerCountryId);
      return;
    }

    // На карте важна текущая политическая принадлежность, а не исходная
    // страна региона из Natural Earth.
    final countryId =
        game.state.regions[region.id]?.controllerId ?? region.country;

    if (countryId == game.state.playerCountryId) {
      setState(() {
        _selectedCountry = game.state.playerCountryId;
        _selectedRegion = null;
      });
      _showRegionInspector(region.id);
    } else {
      setState(() {
        _selectedCountry = countryId;
        _selectedRegion = null;
      });
      _showForeignCountry(countryId);
    }
  }

  Set<String> _controlledRegionIds(String? countryId) {
    final game = _game;
    if (game == null || countryId == null) return const {};
    _refreshTerritoryCache();
    return _controlledCache[countryId] ?? const {};
  }

  bool _hasChangedTerritory(String? countryId) {
    if (countryId == null) return false;
    _refreshTerritoryCache();
    return _changedTerritoryCache.contains(countryId);
  }

  Future<void> _showRegionInspector(String regionId) async {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    setState(() => _modalOpen = true);
    try {
      await showRegionInspector(
        context,
        controller: game,
        data: data,
        regionId: regionId,
        onOpenEconomy: _openEconomy,
      );
    } finally {
      if (mounted) setState(() => _modalOpen = false);
    }
  }

  Future<void> _openEconomy({int initialTab = 0, String? initialSheet}) async {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    _childScreenOpen = true;
    try {
      final focus = await Navigator.of(context).push<MapFocusRequest>(
        MaterialPageRoute<MapFocusRequest>(
          builder: (_) => GameScreen(
            mapData: data,
            controller: game,
            repository: _saves,
            initialTab: initialTab,
            initialSheet: initialSheet,
          ),
        ),
      );
      if (focus != null && mounted) _applyMapFocus(focus);
    } finally {
      _childScreenOpen = false;
    }
    if (mounted && _pendingGameRefresh) _syncAfterChild();
  }

  void _openDiplomacy() {
    final game = _game;
    if (game == null) return;
    showDiplomacyDesk(
      context,
      controller: game,
      onOpenCountry: (countryId) => _showForeignCountry(countryId),
      onOpenIntel: _openIntel,
    );
  }

  void _openIntel() {
    final game = _game;
    if (game == null) return;
    showFullScreenPage<void>(
      context,
      (context) => IntelOverviewSheet(controller: game),
    );
  }

  Future<void> _openWar() async {
    final game = _game;
    if (game == null) return;
    // Штаб войны — это и есть военный режим карты. Иначе после закрытия
    // шторки марши и конвои остаются невидимыми.
    if (!_warMode) {
      setState(() => _warMode = true);
      _syncWarPulse();
    }
    final focus = await showFullScreenPage<MapFocusRequest>(
      context,
      (context) => WarRoomSheet(
        controller: game,
        mapEnabled: true,
        initialWarId: game.activeWars.isEmpty ? null : game.activeWars.first.id,
      ),
    );
    if (focus != null && mounted) _applyMapFocus(focus);
  }

  Future<void> _openWarWithId(String warId) async {
    final game = _game;
    if (game == null) return;
    if (!_warMode) {
      setState(() => _warMode = true);
      _syncWarPulse();
    }
    await showFullScreenPage<void>(
      context,
      (_) =>
          WarRoomSheet(controller: game, mapEnabled: true, initialWarId: warId),
    );
  }

  Future<void> _openWorld() async {
    final game = _game;
    if (game == null) return;
    final focus = await showFullScreenPage<MapFocusRequest>(
      context,
      (context) => WarSheet(
        controller: game,
        mapEnabled: true,
        worldOnly: true,
        initialIndex: 0,
        onOpenCountry: _showForeignCountry,
      ),
    );
    if (focus != null && mounted) _applyMapFocus(focus);
  }

  Future<void> _openInbox() async {
    final game = _game;
    if (game == null) return;
    await showInboxSheet(context, controller: game, onSection: _onSection);
  }

  void _openHelp() {
    showHelpReference(context, controller: _game);
  }

  void _onSection(GameSection section) {
    switch (section) {
      case GameSection.map:
        if (_warMode) _toggleWarMode();
        return;
      case GameSection.country:
        _openEconomy();
        return;
      case GameSection.diplomacy:
        _openDiplomacy();
        return;
      case GameSection.war:
        if (!_warMode) {
          setState(() => _warMode = true);
          _syncWarPulse();
        }
        return;
      case GameSection.world:
        _openWorld();
        return;
    }
  }

  void _applyMapFocus(MapFocusRequest focus) {
    final war = focus.war;
    if (war != null) {
      _focusConflict(war);
      return;
    }
    final alliance = focus.alliance;
    if (alliance != null) _focusAlliance(alliance);
  }

  void _focusAlliance(sim.Alliance alliance) {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;

    final base = alliance.type == sim.AllianceType.military
        ? const Color(0xFFFF6B6B)
        : const Color(0xFF4FD1A5);
    final colors = <String, Color>{
      for (final id in alliance.members)
        if (game.state.countries.containsKey(id))
          id: id == alliance.founderId
              ? base
              : Color.lerp(base, AppColors.text, 0.35)!,
    };
    if (colors.isEmpty) return;

    Rect? bounds;
    for (final id in colors.keys) {
      final country = data.country(id);
      if (country == null || country.bounds.isEmpty) continue;
      bounds = bounds == null
          ? country.bounds
          : bounds.expandToInclude(country.bounds);
    }

    var scale = _cameraScale;
    if (bounds != null && _viewport.width > 0 && _viewport.height > 0) {
      final target = math.min(
        _viewport.width / (bounds.width * _mapSize),
        _viewport.height / (bounds.height * _mapSize),
      );
      scale = (target * 0.82).clamp(0.12, 8.0);
      final dx = _viewport.width / 2 - bounds.center.dx * _mapSize * scale;
      final dy = _viewport.height / 2 - bounds.center.dy * _mapSize * scale;
      _controller.value = _cameraMatrix(scale, dx, dy);
    }

    final founder =
        game.state.countries[alliance.founderId]?.name ?? alliance.founderId;
    setState(() {
      _warMode = false;
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
      _selectedRegion = null;
      _selectedCountry = null;
      _conflictCountryIds = colors.keys.toSet();
      _conflictSideColors = colors;
      _conflictTitle = alliance.name;
      _conflictWarId = null;
      _focusAllianceId = alliance.id;
      _focusIsAlliance = true;
      _focusSubtitle = alliance.type.label;
      _focusFounderName = founder;
      _cameraScale = scale;
      _fitted = true;
      _loading = false;
    });
  }

  void _focusConflict(sim.War war) {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;

    final colorblind = AppSettings.instance.colorblind;
    final attackerLeaderColor = colorblind
        ? const Color(0xFFF28E2B)
        : const Color(0xFFFF6B6B);
    final attackerAllyColor = colorblind
        ? const Color(0xFFFFC078)
        : const Color(0xFFFFB199);
    const defenderLeaderColor = Color(0xFF6BA8FF);
    const defenderAllyColor = Color(0xFFA9C7FF);

    final colors = <String, Color>{};
    for (final id in war.attackerSide) {
      if (!game.state.countries.containsKey(id)) continue;
      colors[id] = id == war.attackerId
          ? attackerLeaderColor
          : attackerAllyColor;
    }
    for (final id in war.defenderSide) {
      if (!game.state.countries.containsKey(id)) continue;
      colors[id] = id == war.defenderId
          ? defenderLeaderColor
          : defenderAllyColor;
    }
    if (colors.isEmpty) return;

    Rect? bounds;
    for (final id in colors.keys) {
      final country = data.country(id);
      if (country == null || country.bounds.isEmpty) continue;
      bounds = bounds == null
          ? country.bounds
          : bounds.expandToInclude(country.bounds);
    }

    var scale = _cameraScale;
    if (bounds != null && _viewport.width > 0 && _viewport.height > 0) {
      final target = math.min(
        _viewport.width / (bounds.width * _mapSize),
        _viewport.height / (bounds.height * _mapSize),
      );
      scale = (target * 0.82).clamp(0.12, 8.0);
      final dx = _viewport.width / 2 - bounds.center.dx * _mapSize * scale;
      final dy = _viewport.height / 2 - bounds.center.dy * _mapSize * scale;
      _controller.value = _cameraMatrix(scale, dx, dy);
    }

    final attackerName =
        game.state.countries[war.attackerId]?.name ?? war.attackerId;
    final defenderName =
        game.state.countries[war.defenderId]?.name ?? war.defenderId;

    setState(() {
      _warMode = false;
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
      _selectedRegion = null;
      _selectedCountry = null;
      _conflictCountryIds = colors.keys.toSet();
      _conflictSideColors = colors;
      _conflictTitle = '$attackerName ↔ $defenderName';
      _conflictWarId = war.id;
      _focusAllianceId = null;
      _focusIsAlliance = false;
      _focusSubtitle = 'Конфликт на карте';
      _focusFounderName = '';
      _cameraScale = scale;
      _fitted = true;
      _loading = false;
    });
  }

  Future<void> _showForeignCountry(String countryId) async {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    setState(() => _modalOpen = true);
    try {
      await showFullScreenPage<void>(
        context,
        (context) =>
            ForeignCountrySheet(game: game, data: data, countryId: countryId),
      );
    } finally {
      if (mounted) setState(() => _modalOpen = false);
    }
  }

  void _refreshTerritoryCache() {
    final game = _game;
    if (game == null) {
      _territoryState = null;
      _occupationsCache = const {};
      _ownersCache = const {};
      _controlledCache = const {};
      _changedTerritoryCache = const {};
      _ownerBorderCache = const {};
      return;
    }
    if (identical(_territoryState, game.state)) return;
    // Две независимые подписи: владение (аннексии) и оккупация (контроль).
    // Оккупация не должна пересобирать базовую карту и Path.combine.
    var ownership = 17;
    var occupation = 17;
    for (final region in game.state.regions.values) {
      ownership = ownership * 31 + region.ownerId.hashCode;
      occupation = occupation * 31 + region.occupierId.hashCode;
    }
    final ownershipChanged = ownership != _ownershipSignature;
    final occupationChanged = occupation != _occupationSignature;
    if (!ownershipChanged && !occupationChanged) {
      _territoryState = game.state;
      return;
    }
    _ownershipSignature = ownership;
    _occupationSignature = occupation;
    _territoryState = game.state;
    final occupations = <String, String>{};
    final owners = <String, String>{};
    final controlled = <String, Set<String>>{};
    final changed = <String>{};
    final regionsByOwner = <String, List<sim.RegionState>>{};
    for (final region in game.state.regions.values) {
      if (region.isOccupied) occupations[region.id] = region.occupierId;
      owners[region.id] = region.ownerId;
      controlled
          .putIfAbsent(region.controllerId, () => <String>{})
          .add(region.id);
      regionsByOwner
          .putIfAbsent(region.ownerId, () => <sim.RegionState>[])
          .add(region);
      // Пересобираем контуры только при реальной смене владельца.
      // Оккупация не меняет ownerId и не требует дорогого Path.combine.
      final previousOwner = _ownersCache[region.id];
      if (previousOwner != null && previousOwner != region.ownerId) {
        changed
          ..add(region.ownerId)
          ..add(previousOwner);
      } else if (previousOwner == null && region.ownerId != region.countryId) {
        changed
          ..add(region.ownerId)
          ..add(region.countryId);
      }
    }
    final borderPaths = <String, ui.Path>{};
    final data = _data;
    if (data != null && changed.isNotEmpty) {
      for (final ownerId in changed) {
        ui.Path? merged;
        for (final region
            in regionsByOwner[ownerId] ?? const <sim.RegionState>[]) {
          final mapRegion = data.regionsById[region.id];
          if (mapRegion == null) continue;
          merged = merged == null
              ? ui.Path.from(mapRegion.path)
              : ui.Path.combine(ui.PathOperation.union, merged, mapRegion.path);
        }
        if (merged != null) {
          borderPaths[ownerId] = merged;
        }
      }
    }

    _occupationsCache = occupations;
    _ownersCache = owners;
    _controlledCache = controlled;
    if (changed.isNotEmpty) {
      // Сохраняем старые контуры для остальных стран и обновляем только
      // тех, у кого реально изменились владения.
      _ownerBorderCache = {..._ownerBorderCache, ...borderPaths};
      _changedTerritoryCache = changed;
    }
  }

  Map<String, String> _occupations() {
    _refreshTerritoryCache();
    return _occupationsCache;
  }

  Map<String, String> _owners() {
    _refreshTerritoryCache();
    return _ownersCache;
  }

  Set<String> _rebelRegionIds() {
    final game = _game;
    if (game == null) return const {};
    if (identical(_rebelState, game.state)) return _rebelCache;
    _rebelState = game.state;
    _rebelCache = {
      for (final region in game.state.regions.values)
        if (region.rebelControl) region.id,
    };
    return _rebelCache;
  }

  Set<String> _attackableRegionIds() {
    final game = _game;
    if (game == null ||
        !_warMode ||
        _warAction != _WarAction.attack ||
        _warSourceId == null) {
      return const {};
    }
    return {
      for (final option in game.attackOptionsFrom(_warSourceId!))
        option.region.id,
    };
  }

  Map<String, String> _troopLabels() {
    if (!_warMode) return const {};
    final game = _game;
    if (game == null) return const {};
    final playerId = game.state.playerCountryId;
    final labels = <String, String>{};

    for (final region in game.state.regions.values) {
      if (region.controllerId == playerId) {
        labels[region.id] = _troopText(region.troops, approximate: false);
      }
    }
    for (final region in game.state.regions.values) {
      if (region.controllerId == playerId) continue;
      final adjacent = region.neighbors.any(
        (id) => game.state.regions[id]?.controllerId == playerId,
      );
      if (adjacent) {
        labels[region.id] = _troopText(region.troops, approximate: true);
      }
    }
    return labels;
  }

  String _troopText(double troops, {required bool approximate}) {
    if (approximate) {
      if (troops <= 0) return '≈0';
      if (troops >= 1000) return '≈${(troops / 1000).round()}k';
      if (troops >= 100) return '≈${(troops / 100).round() * 100}';
      return '≈${troops.round()}';
    }
    if (troops >= 1000) {
      final text = (troops / 1000).toStringAsFixed(1);
      return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}k';
    }
    final text = troops.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  Future<void> _advanceDay() async {
    final game = _game;
    if (game == null || game.isAdvancing) return;
    FeedbackService.tap();
    try {
      final before = game.state;
      await game.advanceDayAsync();
      if (!mounted) return;
      final snapshot = game.state;
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        _saves.autosave(snapshot).then((_) {
          if (identical(game.state, snapshot)) game.markSaved();
        });
      });
      FeedbackService.success();
      final noPendingOverlay =
          game.state.pendingEvent == null &&
          game.state.pendingPeace == null &&
          game.state.pendingNote == null &&
          game.state.gameEnd == null &&
          game.newspaperIssue == null;
      if (noPendingOverlay && mounted) {
        _daySummaryOpen = true;
        try {
          await showDaySummary(context, controller: game, before: before);
        } finally {
          _daySummaryOpen = false;
        }
      }
    } catch (error) {
      if (!mounted) return;
      FeedbackService.warning();
      _showSnack('Не удалось завершить день: $error');
    }
  }

  Future<void> _pickCountry() async {
    final data = _data;
    if (data == null) return;

    final playable = data.countries.values
        .where((country) => country.sovereign)
        .where(
          (country) =>
              _challenge != sim.GameChallenge.smallPower ||
              country.gdpBillions < 100,
        )
        .toList(growable: false);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CountryPicker(
        data: data,
        countries: playable.isEmpty
            ? data.countries.values.toList(growable: false)
            : playable,
      ),
    );

    if (selected != null && mounted) {
      _focusCountry(selected);
    }
  }

  Future<void> _startGame(String countryId) async {
    final data = _data;
    if (data == null) return;
    final country = data.country(countryId);
    if (country == null || !country.sovereign) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Эта территория не является играбельной страной'),
        ),
      );
      return;
    }
    if (_challenge == sim.GameChallenge.smallPower &&
        country.gdpBillions >= 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Испытание «Малая держава»: выбери страну с ВВП меньше 100 млрд',
          ),
        ),
      );
      return;
    }

    if (_countryDifficultyFor(country) == _CountryDifficulty.hard) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Сложный старт'),
          content: Text(
            '${country.nameRu} — небольшая страна с ограниченными ресурсами. '
            'Начать всё равно?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Выбрать другую'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Начать'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }

    final ambition = await showAmbitionDialog(
      context,
      archetype: _countryArchetypeFor(data, country),
    );
    if (ambition == null || !mounted) return;
    if (!await _confirmAutosaveReplacement()) return;
    if (!mounted) return;

    final state = WorldFactory.create(
      data,
      countryId,
      difficulty: _difficulty,
      ambition: ambition,
      scenario: _scenario,
      challenge: _challenge,
      horizonDays: _horizonDays,
      seed: _seed ?? (DateTime.now().millisecondsSinceEpoch & 0x7fffffff),
    );
    _installGame(state);
  }

  Future<int?> _freeManualSlot() async {
    for (var slot = 1; slot <= SaveRepository.manualSlots; slot += 1) {
      final info = await _saves.info(slot);
      if (info == null) return slot;
    }
    return null;
  }

  /// Новая партия не должна молча затирать автосохранение.
  Future<bool> _confirmAutosaveReplacement() async {
    if (!await _saves.hasAutosave()) return true;
    if (!mounted) return false;
    final freeSlot = await _freeManualSlot();
    if (!mounted) return false;
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.saveOverwriteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.saveOverwriteBody),
            const SizedBox(height: 8),
            Text(
              freeSlot != null
                  ? AppStrings.text(
                      'Свободный слот: $freeSlot. Текущая партия будет '
                          'сохранена в него.',
                      'Free slot: $freeSlot. The current run will be saved '
                          'there.',
                    )
                  : AppStrings.noFreeSlot,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('cancel'),
            child: Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('discard'),
            child: Text(AppStrings.startWithoutSaving),
          ),
          if (freeSlot != null)
            FilledButton(
              onPressed: () => Navigator.of(context).pop('save'),
              child: Text(AppStrings.saveToSlotAndStart),
            ),
        ],
      ),
    );
    if (action == null || action == 'cancel') return false;
    if (action == 'save' && freeSlot != null) {
      final previous = await _saves.load(SaveRepository.autosaveSlot);
      if (previous != null) {
        await _saves.save(freeSlot, previous);
      }
    }
    return true;
  }

  void _installGame(sim.WorldState state) {
    final game = GameController(state);
    game.addListener(_onGameChanged);

    setState(() {
      _game?.removeListener(_onGameChanged);
      _game?.dispose();
      _game = game;
      _selectedCountry = state.playerCountryId;
      _selectedRegion = null;
      _advisorDismissedDay = -1;
    });
    _focusCountry(state.playerCountryId);
    _saves.autosave(state);
    game.markSaved();
    _tutorialPending = !state.tutorialDone;
    _scheduleOverlays();
  }

  Future<void> _replayWorld(sim.WorldState previous) async {
    final data = _data;
    if (data == null) return;
    final scenario = WorldScenario.values.firstWhere(
      (item) => item.name == previous.scenarioCode,
      orElse: () => _scenario,
    );
    final state = WorldFactory.create(
      data,
      previous.playerCountryId,
      difficulty: previous.aiDifficulty,
      ambition: previous.ambition,
      scenario: scenario,
      challenge: previous.challenge,
      horizonDays: previous.horizonDays,
      seed: previous.seed,
    );
    _installGame(state);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final game = _game;

    return PopScope(
      canPop: _allowPop || game == null || !game.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leave = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(AppStrings.exitTitle),
            content: Text(AppStrings.exitUnsaved),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, 'stay'),
                child: Text(AppStrings.exitStay),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'discard'),
                child: Text(AppStrings.exitDiscard),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, 'save'),
                child: Text(AppStrings.exitSave),
              ),
            ],
          ),
        );
        if (leave == 'discard') {
          setState(() => _allowPop = true);
          navigator.pop();
          return;
        }
        if (leave == 'save') {
          await _quickSave();
          if (!mounted) return;
          setState(() => _allowPop = true);
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            _viewport = constraints.biggest;
            if (!_fitted &&
                data != null &&
                _game == null &&
                !widget.continueGame) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_fitted) _fitWorld();
              });
            }

            return Stack(
              children: [
                if (data != null) _buildMap(data),
                if (data == null || _loading) _buildLoading(),
                if (data != null && !_loading) ...[
                  if (game != null) ...[
                    _buildGameTopBar(data, game),
                    if (_conflictCountryIds.isNotEmpty) _buildConflictBanner(),
                    if (_warMode &&
                        (!_warHelpCollapsed || _warSourceId != null))
                      _buildWarPanel(data, game),
                    if (_warMode && _warHelpCollapsed && _warSourceId == null)
                      _buildWarHelpButton(),
                    if (!_warMode && !_modalOpen) _buildAdvisorCard(game),
                    _buildGameBottomBar(game),
                  ] else ...[
                    _buildTopBar(data),
                    if (_selectedRegion != null) _buildRegionPanel(data),
                  ],
                  if (game != null &&
                      _mapLayer != MapLayer.political &&
                      _conflictCountryIds.isEmpty)
                    _buildLayerLegend(),
                  _buildZoomControls(),
                  if (game != null && game.isAdvancing)
                    Positioned.fill(
                      child: AbsorbPointer(
                        child: Container(
                          color: AppColors.surfaceAlt,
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
              ],
            );
          },
        ),
      ),
    );
  }

  List<MapCountry> _pickLabelCountries(WorldMapData data) {
    final countries =
        data.countries.values
            .where(
              (country) =>
                  country.sovereign &&
                  !country.bounds.isEmpty &&
                  country.bounds.width * country.bounds.height > 0,
            )
            .toList(growable: false)
          ..sort((a, b) {
            final areaA = a.bounds.width * a.bounds.height;
            final areaB = b.bounds.width * b.bounds.height;
            return areaB.compareTo(areaA);
          });
    return countries.take(64).toList(growable: false);
  }

  Widget _buildMap(WorldMapData data) {
    _refreshTerritoryCache();
    _rebelRegionIds();
    final revision = Object.hashAll([
      _ownershipSignature,
      _mapLayer,
      _selectedCountry,
      _selectedRegion?.index,
      _warSourceId,
      _warTargetId,
      _redeployTargetId,
      _warMode,
      _warAction,
      _conflictWarId,
      _conflictCountryIds.length,
      _focusAllianceId,
      _rebelCache.join('|'),
      AppColors.isDark,
      AppSettings.instance.colorblind,
      _mapLayer == MapLayer.political ? 0 : _game?.state.day,
    ]);
    final occupationRevision = Object.hashAll([
      _occupationSignature,
      AppColors.isDark,
      AppSettings.instance.colorblind,
    ]);
    final troopLabels = _troopLabels();
    final attackableIds = _attackableRegionIds();
    final playerRegionIds = _hasChangedTerritory(_game?.state.playerCountryId)
        ? _controlledRegionIds(_game?.state.playerCountryId)
        : const <String>{};
    final selectedRegionIds = _hasChangedTerritory(_selectedCountry)
        ? _controlledRegionIds(_selectedCountry)
        : const <String>{};
    final layerVisuals = _layerVisuals(_game?.state);
    return Semantics(
      container: true,
      label:
          'Карта мира. Для выбора страны используйте кнопку «Страна» '
          'или список стран.',
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _handleTap,
            child: InteractiveViewer(
              transformationController: _controller,
              constrained: false,
              minScale: 0.05,
              maxScale: 12,
              boundaryMargin: const EdgeInsets.all(900),
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: _mapSize,
                height: _mapSize,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedSwitcher(
                        duration: AppSettings.instance.reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: RepaintBoundary(
                          key: ValueKey(_mapLayer),
                          child: SizedBox.expand(
                            child: CustomPaint(
                              painter: WorldMapPainter(
                                data: data,
                                cameraScale: _cameraScale,
                                colors: _colors!,
                                revision: revision,
                                selectedCountry: _selectedCountry,
                                selectedRegion: _selectedRegion?.index,
                                playerCountryId: _game?.state.playerCountryId,
                                selectedRegionIds: selectedRegionIds,
                                playerRegionIds: playerRegionIds,
                                owners: _owners(),
                                ownerBorderPaths: _ownerBorderCache,
                                attackableRegionIds: attackableIds,
                                warSourceRegionId: _warSourceId,
                                warTargetRegionId: _warTargetId,
                                redeployTargetRegionId: _redeployTargetId,
                                focusCountryIds: _conflictCountryIds,
                                focusCountryColors: _conflictSideColors,
                                layer: _mapLayer,
                                layerCountryColors: layerVisuals.countryColors,
                                layerRegionColors: layerVisuals.regionColors,
                                rebelRegionIds: _rebelRegionIds(),
                                drawWarArrows: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: OccupationPainter(
                            data: data,
                            colors: _colors!,
                            occupations: _occupations(),
                            cameraScale: _cameraScale,
                            revision: occupationRevision,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _territoryPulse,
                          builder: (context, _) => SizedBox.expand(
                            child: CustomPaint(
                              painter: TerritoryChangePainter(
                                data: data,
                                changedOwners: _changedOwners,
                                colors: _colors!,
                                progress: _territoryPulse.value,
                                cameraScale: _cameraScale,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!_modalOpen)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _warPulse,
                            builder: (context, _) {
                              final targetId =
                                  _warTargetId ?? _redeployTargetId;
                              return SizedBox.expand(
                                child: CustomPaint(
                                  painter: WarArrowPainter(
                                    data: data,
                                    sourceRegionId: _warSourceId,
                                    targetRegionId: targetId,
                                    color: _warTargetId != null
                                        ? const Color(0xFFFF5252)
                                        : const Color(0xFF66D9A8),
                                    cameraScale: _cameraScale,
                                    phase: _warPulse.value,
                                    animated:
                                        !AppSettings.instance.reduceMotion,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    if (_warMode && _game != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: FrontPainter(
                              data: data,
                              selectionIds: _frontSelection,
                              declaredIds: _game!.frontRegionIds.toSet(),
                              cameraScale: _cameraScale,
                            ),
                          ),
                        ),
                      ),
                    if (_warMode && _game != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: MovementPainter(
                              data: data,
                              movements: _visibleMovements(_game!),
                              colors: _colors!,
                              playerCountryId: _game!.state.playerCountryId,
                              cameraScale: _cameraScale,
                              animated: !AppSettings.instance.reduceMotion,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (!_modalOpen)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => _buildTroopLabelsOverlay(
                    data,
                    troopLabels,
                    attackableIds,
                  ),
                ),
              ),
            ),
          if (!_modalOpen)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => _buildCountryLabelsOverlay(),
                ),
              ),
            ),
          if (_game != null && !_warMode && !_advisorCardVisible(_game!))
            Positioned(
              right: 16,
              bottom: 78,
              child: SafeArea(
                top: false,
                child: IgnorePointer(child: _buildScaleBar()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScaleBar() {
    final km = (80 / math.max(0.05, _cameraScale)) * 19.57;
    final label = km >= 1000
        ? '${(km / 1000).toStringAsFixed(1)} тыс. км'
        : '${km.round()} км';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.text.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  _MapLayerVisuals _layerVisuals(sim.WorldState? state) {
    if (state == null || _mapLayer == MapLayer.political) {
      return const _MapLayerVisuals();
    }
    final playerId = state.playerCountryId;
    final colorblind = AppSettings.instance.colorblind;
    final countryColors = <String, Color>{};
    final regionColors = <String, Color>{};

    for (final country in state.countries.values) {
      if (!country.sovereign || country.collapsed) {
        countryColors[country.id] = mapNeutralColor;
      }
    }

    switch (_mapLayer) {
      case MapLayer.political:
        break;
      case MapLayer.relations:
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          if (country.id == playerId) {
            countryColors[country.id] = mapPlayerColor;
            continue;
          }
          countryColors[country.id] = _relationColor(
            sim.relationBetween(state, playerId, country.id),
            colorblind: colorblind,
          );
        }
      case MapLayer.alliances:
        final military = sim.militaryAllianceOf(state, playerId);
        final tradeAlliances = state.alliances
            .where(
              (alliance) =>
                  alliance.type == sim.AllianceType.trade &&
                  alliance.involves(playerId),
            )
            .toList(growable: false);
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          if (country.id == playerId) {
            countryColors[country.id] = mapPlayerColor;
          } else if (military?.members.contains(country.id) == true) {
            countryColors[country.id] = mapAllyColor;
          } else if (tradeAlliances.any(
            (alliance) => alliance.members.contains(country.id),
          )) {
            countryColors[country.id] = mapTradeColor;
          } else if (state.alliances.any(
            (alliance) => alliance.involves(country.id),
          )) {
            countryColors[country.id] = mapBlocColor;
          } else {
            countryColors[country.id] = mapNeutralColor;
          }
        }
      case MapLayer.wars:
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          countryColors[country.id] = mapNeutralColor;
        }
        final attackerColor = colorblind
            ? const Color(0xFFF28E2B)
            : mapAttackerColor;
        final defenderColor = colorblind
            ? const Color(0xFF4E79A7)
            : mapDefenderColor;
        for (final war in state.wars) {
          for (final id in war.attackerSide) {
            countryColors.putIfAbsent(id, () => attackerColor);
          }
          for (final id in war.defenderSide) {
            countryColors.putIfAbsent(id, () => defenderColor);
          }
        }
      case MapLayer.tension:
        final picture = sim.borderPicture(state);
        final levels = <String, int>{};
        final seenPairs = <String>{};
        for (final region in state.regions.values) {
          for (final neighborId in region.neighbors) {
            final neighbor = state.regions[neighborId];
            if (neighbor == null) continue;
            if (neighbor.controllerId == region.controllerId) continue;
            final a = region.controllerId;
            final b = neighbor.controllerId;
            final key = a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
            if (!seenPairs.add(key)) continue;
            final tension = sim.borderTension(state, a, b, picture: picture);
            levels[a] = math.max(levels[a] ?? 0, tension.level);
            levels[b] = math.max(levels[b] ?? 0, tension.level);
          }
        }
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          countryColors[country.id] = _tensionColor(
            levels[country.id] ?? 0,
            colorblind: colorblind,
          );
        }
        for (final region in state.regions.values) {
          regionColors[region.id] = _tensionColor(
            levels[region.controllerId] ?? 0,
            colorblind: colorblind,
          );
        }
      case MapLayer.unrest:
        final totals = <String, double>{};
        final counts = <String, int>{};
        for (final region in state.regions.values) {
          regionColors[region.id] = _unrestColor(
            region.unrest,
            colorblind: colorblind,
          );
          totals[region.ownerId] =
              (totals[region.ownerId] ?? 0) + region.unrest;
          counts[region.ownerId] = (counts[region.ownerId] ?? 0) + 1;
        }
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          final count = counts[country.id] ?? 0;
          final average = count == 0 ? 50.0 : totals[country.id]! / count;
          countryColors[country.id] = _unrestColor(
            average,
            colorblind: colorblind,
          );
        }
      case MapLayer.control:
        for (final region in state.regions.values) {
          regionColors[region.id] = region.isOccupied
              ? _controlColor(region.control, colorblind: colorblind)
              : mapNeutralColor;
        }
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          countryColors[country.id] = mapNeutralColor;
        }
      case MapLayer.intentions:
        final levels = <String, int>{};
        for (final posture in state.postures) {
          final index = posture.stage.index;
          if (index > (levels[posture.countryId] ?? -1)) {
            levels[posture.countryId] = index;
          }
        }
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          final level = levels[country.id] ?? 0;
          countryColors[country.id] = _intentColor(
            level,
            colorblind: colorblind,
          );
        }
      case MapLayer.economy:
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          countryColors[country.id] = _economyColor(
            country.gdpPerCapita,
            colorblind: colorblind,
          );
        }
      case MapLayer.damage:
        final totals = <String, double>{};
        final counts = <String, int>{};
        for (final region in state.regions.values) {
          regionColors[region.id] = _damageColor(
            region.destruction,
            colorblind: colorblind,
          );
          totals[region.ownerId] =
              (totals[region.ownerId] ?? 0) + region.destruction;
          counts[region.ownerId] = (counts[region.ownerId] ?? 0) + 1;
        }
        for (final country in state.countries.values) {
          if (!country.sovereign || country.collapsed) continue;
          final count = counts[country.id] ?? 0;
          final average = count == 0 ? 0.0 : totals[country.id]! / count;
          countryColors[country.id] = _damageColor(
            average,
            colorblind: colorblind,
          );
        }
    }

    return _MapLayerVisuals(
      countryColors: countryColors,
      regionColors: regionColors,
    );
  }

  Widget _buildCountryLabelsOverlay() {
    if (_cameraScale < 0.2 || _cameraScale > 1.05) {
      return const SizedBox.shrink();
    }
    if (_labelCountries.isEmpty) return const SizedBox.shrink();

    final matrix = _controller.value;
    final rects = <Rect>[];
    final children = <Widget>[];

    for (final country in _labelCountries) {
      if (_game?.state.countries[country.id]?.collapsed == true) continue;
      final label = country.label == Offset.zero
          ? country.bounds.center
          : country.label;
      final point = MatrixUtils.transformPoint(
        matrix,
        Offset(label.dx * _mapSize, label.dy * _mapSize),
      );
      if (point.dx < -40 ||
          point.dy < -20 ||
          point.dx > _viewport.width + 40 ||
          point.dy > _viewport.height + 20) {
        continue;
      }

      final onScreen = Size(
        country.bounds.width * _mapSize * _cameraScale,
        country.bounds.height * _mapSize * _cameraScale,
      );
      if (onScreen.width < 30 || onScreen.height < 16) continue;

      final text = country.nameRu;
      final width = (text.length * 6.2 + 10).clamp(28.0, 130.0);
      final rect = Rect.fromCenter(center: point, width: width, height: 16);
      if (rects.any((other) => other.overlaps(rect.inflate(3)))) continue;
      rects.add(rect);

      children.add(
        Positioned(
          left: point.dx,
          top: point.dy,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(4),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                    shadows: [Shadow(color: Color(0xCC000000), blurRadius: 3)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(clipBehavior: Clip.hardEdge, children: children);
  }

  Widget _buildTroopLabelsOverlay(
    WorldMapData data,
    Map<String, String> labels,
    Set<String> attackable,
  ) {
    final game = _game;
    if (game == null || !_warMode) return const SizedBox.shrink();
    if (labels.isEmpty) return const SizedBox.shrink();

    final matrix = _controller.value;
    final playerId = game.state.playerCountryId;
    final entries = labels.entries.toList(growable: false)
      ..sort((a, b) {
        int priority(String id) {
          if (id == _warTargetId) return 0;
          if (id == _warSourceId) return 1;
          if (attackable.contains(id)) return 2;
          return 3;
        }

        return priority(a.key).compareTo(priority(b.key));
      });
    final rects = <Rect>[];
    final children = <Widget>[];

    for (final entry in entries) {
      final mapRegion = data.regionsById[entry.key];
      final region = game.state.regions[entry.key];
      if (mapRegion == null || region == null) continue;

      final point = MatrixUtils.transformPoint(
        matrix,
        Offset(
          mapRegion.centroid.dx * _mapSize,
          mapRegion.centroid.dy * _mapSize,
        ),
      );
      if (point.dx < -40 ||
          point.dy < -40 ||
          point.dx > _viewport.width + 40 ||
          point.dy > _viewport.height + 40) {
        continue;
      }

      final own = region.controllerId == playerId;
      final estimatedWidth = 16 + entry.value.length * 7.0;
      final rect = Rect.fromCenter(
        center: point,
        width: estimatedWidth,
        height: 20,
      );
      if (rects.any((other) => other.overlaps(rect.inflate(2)))) {
        continue;
      }
      rects.add(rect);

      children.add(
        Positioned(
          left: point.dx,
          top: point.dy,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: own
                    ? AppColors.positive.withValues(alpha: 0.16)
                    : AppColors.danger.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: own ? AppColors.positive : AppColors.danger,
                ),
              ),
              child: Text(
                entry.value,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(clipBehavior: Clip.hardEdge, children: children);
  }

  Widget _buildLoading() {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error == null)
              const CircularProgressIndicator()
            else
              Icon(
                Icons.public_off,
                size: 48,
                color: AppColors.text.withValues(alpha: 0.72),
              ),
            const SizedBox(height: 18),
            Text(
              _error ?? 'Загружаю карту регионов…',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.text.withValues(alpha: 0.7)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Повторить')),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGameTopBar(WorldMapData data, GameController game) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: GameTopBar(
        controller: game,
        compact: true,
        onBack: () => Navigator.of(context).pop(),
        onOpenGoal: () => showGoalProgress(context, controller: game),
        subtitle:
            '${_formatDate(game.state.date)} · день ${game.state.day + 1} · '
            '${difficultyLabel(game.state.aiDifficulty)}',
        menuItems: [
          GameTopBarItem(
            label: AppStrings.menuQuickSave,
            icon: Icons.save_outlined,
            onSelected: _quickSave,
          ),
          GameTopBarItem(
            label: AppStrings.menuSaveSlots,
            icon: Icons.save_as_outlined,
            onSelected: () => _openEconomy(initialSheet: 'save'),
          ),
          GameTopBarItem(
            label: AppStrings.menuMapLayers,
            icon: Icons.layers_outlined,
            onSelected: _openLayerPicker,
          ),
          GameTopBarItem(
            label: AppStrings.menuChronicle,
            icon: Icons.history,
            onSelected: _openChronicle,
          ),
          GameTopBarItem(
            label: AppStrings.menuDaySummary,
            icon: Icons.insights_outlined,
            onSelected: _openDaySummary,
          ),
          GameTopBarItem(
            label: AppStrings.menuAdvisor,
            icon: Icons.tips_and_updates_outlined,
            onSelected: _openAdvisor,
          ),
          GameTopBarItem(
            label: AppStrings.menuVoiceOverview,
            icon: Icons.record_voice_over_outlined,
            onSelected: () {
              announceGameOverview(context, game);
              _showSnack('Обзор мира озвучен');
            },
          ),
          GameTopBarItem(
            label: AppStrings.menuSettings,
            icon: Icons.tune,
            onSelected: () => showSettingsDialog(context),
          ),
          GameTopBarItem(
            label: AppStrings.menuHelp,
            icon: Icons.school_outlined,
            onSelected: _openHelp,
          ),
          GameTopBarItem(
            label: AppStrings.menuAbout,
            icon: Icons.info_outline,
            onSelected: () => showAboutGame(context),
          ),
          GameTopBarItem(
            label:
                '${AppStrings.menuWorldCode}: ${SeedCode.encode(game.state.seed)}'
                ' · нажми, чтобы скопировать',
            icon: Icons.copy,
            onSelected: () {
              Clipboard.setData(
                ClipboardData(text: SeedCode.encode(game.state.seed)),
              );
              _showSnack('Код мира скопирован');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildConflictBanner() {
    return Positioned(
      top: 84,
      left: 16,
      right: 16,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.text.withValues(alpha: 0.1)),
            ),
            child: Row(
              children: [
                Icon(
                  _focusIsAlliance
                      ? Icons.diversity_3
                      : Icons.local_fire_department_outlined,
                  color: _focusIsAlliance
                      ? (_conflictSideColors.values.isEmpty
                            ? const Color(0xFFB26A00)
                            : _conflictSideColors.values.first)
                      : const Color(0xFFFF6B6B),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _focusSubtitle,
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.72),
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        _conflictTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (_focusIsAlliance)
                        Wrap(
                          spacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _LegendDot(
                              color: _conflictSideColors.values.isEmpty
                                  ? const Color(0xFFB26A00)
                                  : _conflictSideColors.values.first,
                              text: 'участники',
                            ),
                            Text(
                              'основатель: $_focusFounderName',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.72),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _LegendDot(
                              color: Color(0xFFFF6B6B),
                              text: 'нападавшие',
                            ),
                            _LegendDot(
                              color: Color(0xFF6BA8FF),
                              text: 'оборона',
                            ),
                            Text(
                              'остальные приглушены',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.72),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _clearConflict,
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Снять подсветку',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayerLegend() {
    final items = mapLegendFor(
      _mapLayer,
      colorblind: AppSettings.instance.colorblind,
    );
    if (items.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 16,
      top: 92,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _mapLayer.label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        item.label,
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.65),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChronicle() async {
    final game = _game;
    if (game == null) return;
    await showWorldChronicle(
      context,
      controller: game,
      onOpenCountry: _showForeignCountry,
      onOpenWar: _openWarWithId,
    );
  }

  Future<void> _openDaySummary() async {
    final game = _game;
    if (game == null) return;
    if (game.lastSummary == null && game.state.day == 0) {
      _showSnack('Сначала сделайте ход');
      return;
    }
    await showDaySummary(
      context,
      controller: game,
      before: game.previousState ?? game.state,
    );
  }

  Future<void> _openAdvisor() async {
    final game = _game;
    if (game == null) return;
    await showAdvisorSheet(
      context,
      controller: game,
      onAction: (hint) => _runAdvisorAction(hint.action),
    );
  }

  bool _advisorCardVisible(GameController game) {
    if (_advisorDismissedDay == game.state.day) return false;
    final hints = game.advisorHints;
    if (hints.isEmpty) return false;
    if (game.hasSeenHint('advisor:${hints.first.title}')) return false;
    return true;
  }

  Widget _buildAdvisorCard(GameController game) {
    if (!_advisorCardVisible(game)) {
      return const SizedBox.shrink();
    }
    final hint = game.advisorHints.first;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 74,
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: GameAdvisorCard(
              title: hint.title,
              body: hint.body,
              actionLabel: hint.actionLabel,
              accentColor: switch (hint.severity) {
                AdvisorSeverity.critical => AppColors.danger,
                AdvisorSeverity.warning => AppColors.warning,
                AdvisorSeverity.advice => AppColors.primary,
                AdvisorSeverity.positive => AppColors.positive,
              },
              checklist: game.state.day < 7 && !game.onboardingComplete
                  ? 'Первая неделя: ${game.onboardingCompletedCount}/'
                        '${GameController.onboardingStepIds.length}'
                  : null,
              onAction: () {
                game.markHintSeen('advisor:${hint.title}');
                _runAdvisorAction(hint.action);
              },
              onOpenAll: _openAdvisor,
              onDismiss: () {
                // Закрытая рекомендация больше не возвращается на карте;
                // полный список всегда доступен через «Советник».
                game.markHintSeen('advisor:${hint.title}');
                setState(() => _advisorDismissedDay = game.state.day);
              },
            ),
          ),
        ),
      ),
    );
  }

  void _runAdvisorAction(AdvisorAction action) {
    switch (action) {
      case AdvisorAction.inbox:
        _openInbox();
        return;
      case AdvisorAction.budget:
        _openEconomy(initialTab: 1);
        return;
      case AdvisorAction.politics:
        _openEconomy(initialSheet: 'politics');
        return;
      case AdvisorAction.resources:
        _openEconomy(initialSheet: 'resources');
        return;
      case AdvisorAction.finishGame:
        _openEconomy(initialSheet: 'finish');
        return;
      case AdvisorAction.diplomacy:
        _openDiplomacy();
        return;
      case AdvisorAction.war:
        _openWar();
        return;
    }
  }

  Future<void> _openLayerPicker() async {
    final selected = await showModalBottomSheet<MapLayer>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Text(
              'Слои карты',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final layer in MapLayer.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  layer.icon,
                  color: _mapLayer == layer
                      ? const Color(0xFF3D5AFE)
                      : AppColors.text.withValues(alpha: 0.6),
                ),
                title: Text(layer.label),
                subtitle: Text(
                  layer.description,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
                trailing: _mapLayer == layer
                    ? const Icon(Icons.check, color: Color(0xFF3D5AFE))
                    : null,
                onTap: () => Navigator.of(context).pop(layer),
              ),
            const Divider(height: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.tune),
              title: const Text('Настройки отображения'),
              subtitle: Text(
                'Цветобезопасная карта и уменьшение движения',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
              onTap: () {
                Navigator.of(context).pop();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) showSettingsDialog(context);
                });
              },
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _mapLayer = selected);
    }
  }

  Widget _buildGameBottomBar(GameController game) {
    return Positioned(
      left: 12,
      right: 12,
      bottom: 10,
      child: SafeArea(
        top: false,
        child: CommandCenterBar(
          active: _warMode ? GameSection.war : GameSection.map,
          compact: true,
          onSelect: _onSection,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InboxButton(count: game.inboxActionCount, onPressed: _openInbox),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: game.isAdvancing ? null : _advanceDay,
                icon: game.isAdvancing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.skip_next, size: 20),
                label: Text(game.isAdvancing ? '…' : 'День'),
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
      ),
    );
  }

  Widget _buildWarHelpButton() {
    return Positioned(
      left: 16,
      bottom: 88,
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: 'Показать подсказку режима войны',
              child: FloatingActionButton.small(
                heroTag: 'war-help',
                onPressed: () => setState(() => _warHelpCollapsed = false),
                backgroundColor: AppColors.surfaceAlt,
                foregroundColor: AppColors.text,
                child: const Icon(Icons.info_outline, size: 20),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Штаб войны',
              child: FloatingActionButton.small(
                heroTag: 'war-hq',
                onPressed: _openWar,
                backgroundColor: AppColors.surfaceAlt,
                foregroundColor: AppColors.text,
                child: const Icon(Icons.dashboard_customize_outlined, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarPanel(WorldMapData data, GameController game) {
    final source = _warSourceId == null
        ? null
        : game.state.regions[_warSourceId];
    final target = _warTargetId == null
        ? null
        : game.state.regions[_warTargetId];
    final redeployTarget = _redeployTargetId == null
        ? null
        : game.state.regions[_redeployTargetId];
    final reserve = game.armyReserve;
    final known = target != null && game.isIntelRevealed(target.controllerId);

    final width = math.min(380.0, _viewport.width * 0.48);
    // Панель не должна накрывать верхнюю шапку с кнопкой «Назад».
    final maxHeight = math.max(160.0, _viewport.height - 152);

    return Positioned(
      left: 16,
      bottom: 88,
      width: width,
      child: SafeArea(
        top: false,
        child: RepaintBoundary(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Container(
              constraints: BoxConstraints(maxHeight: maxHeight),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _warAction == _WarAction.redeploy
                      ? const Color(0x5566D9A8)
                      : const Color(0x55FFB74D),
                ),
              ),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: _buildWarPanelBody(
                  game,
                  source,
                  target,
                  redeployTarget,
                  reserve,
                  known,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFrontPanel(GameController game, double reserve) {
    final playerId = game.state.playerCountryId;
    final selected = _frontSelection.toList()..sort();
    final army = game.armyOf(playerId);
    final selectedTroops = selected.fold<double>(
      0,
      (sum, id) => sum + (game.state.regions[id]?.troops ?? 0),
    );
    final incoming = game.movements
        .where(
          (movement) =>
              movement.countryId == playerId &&
              selected.contains(movement.destinationRegionId),
        )
        .fold<double>(0, (sum, movement) => sum + movement.troops);
    final share = _frontShare.clamp(0.05, 1.0).toDouble();
    final planned = army * share;
    final outside = math.max(0.0, army - planned);
    final perTarget = selected.isEmpty ? 0.0 : planned / selected.length;
    final names = selected.map(game.regionName).join(', ');
    final declared = game.frontRegionIds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Фронт',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              onPressed: () => setState(() {
                _warAction = _WarAction.attack;
                _frontSelection = {};
                _frontShare = 1.0;
                _selectedRegion = null;
              }),
              icon: const Icon(Icons.close, size: 18),
              tooltip: 'Выйти из режима фронта',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Выбери свои регионы для фронта. Армия пойдёт туда колоннами '
          'по соседним регионам. Если регион отрезан, но у него есть '
          'берег или порт, войска пойдут морем.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.6),
            fontSize: 11,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Выбрано: ${selected.length} · армия: ${_num(army, 0)} тыс. · '
          'в гарнизонах: ${_num(selectedTroops, 0)} · '
          'в пути: ${_num(incoming, 0)} · резерв: ${_num(reserve, 0)}',
          style: const TextStyle(fontSize: 11, height: 1.35),
        ),
        if (selected.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Доля армии на фронт: ${(share * 100).round()}% · '
            '${_num(planned, 1)} тыс.',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          Slider(
            value: share,
            min: 0.05,
            max: 1.0,
            divisions: 19,
            label: '${(share * 100).round()}%',
            onChanged: (value) => setState(() => _frontShare = value),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final value in const [0.25, 0.5, 0.75, 1.0])
                TextButton(
                  onPressed: () => setState(() => _frontShare = value),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(44, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: Text('${(value * 100).round()}%'),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Цель: по ${_num(perTarget, 1)} тыс. на регион. '
            'Вне фронта останется ${_num(outside, 1)} тыс. — их можно '
            'отправить на второй фронт.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            names,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
        ],
        if (declared.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Объявленный фронт: '
            '${declared.map(game.regionName).join(', ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: const Color(0xFF66D9A8).withValues(alpha: 0.9),
              fontSize: 11,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => setState(() => _frontSelection = {}),
              child: const Text('Очистить'),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: selected.isEmpty
                  ? null
                  : () => _confirmFront(game, selected, share),
              icon: const Icon(Icons.flag, size: 17),
              label: const Text('Сформировать фронт'),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Нажми на свои регионы на карте, чтобы добавить или убрать их.',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmFront(
    GameController game,
    List<String> selected,
    double share,
  ) async {
    final names = selected.map(game.regionName).join(', ');
    final percent = (share * 100).round();
    final army = game.armyOf(game.state.playerCountryId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сформировать фронт?'),
        content: Text(
          'Регионы: $names.\n\n'
          'На фронт пойдёт $percent% армии '
          '(≈${_num(army * share, 1)} тыс.). Войска выйдут колоннами и '
          'прибудут через несколько дней. Остальные '
          '${_num(army * (1 - share), 1)} тыс. останутся вне фронта — '
          'их можно отправить на второй фронт. Отрезанные регионы '
          'получат войска морем, если у них есть порт или берег.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Сформировать'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final outcome = game.formFront(selected, share: share);
    _showSnack(outcome.message);
    if (outcome.ok) {
      setState(() {
        _warAction = _WarAction.attack;
        _frontSelection = {};
        _frontShare = 1.0;
        _selectedRegion = null;
      });
    }
  }

  Widget _buildWarPanelBody(
    GameController game,
    sim.RegionState? source,
    sim.RegionState? target,
    sim.RegionState? redeployTarget,
    double reserve,
    bool known,
  ) {
    final playerId = game.state.playerCountryId;

    if (_warAction == _WarAction.front) {
      return _buildFrontPanel(game, reserve);
    }

    if (source == null) {
      final movements = [..._visibleMovements(game)]
        ..sort((a, b) {
          final byPlayer =
              (a.countryId == playerId ? 0 : 1) -
              (b.countryId == playerId ? 0 : 1);
          if (byPlayer != 0) return byPlayer;
          return a.remainingDays.compareTo(b.remainingDays);
        });
      final mine = movements
          .where((movement) => movement.countryId == playerId)
          .take(3)
          .toList(growable: false);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Режим войны',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: _openWar,
                icon: const Icon(Icons.dashboard_customize_outlined, size: 16),
                label: const Text('Штаб', style: TextStyle(fontSize: 11)),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _warHelpCollapsed = true),
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Скрыть подсказку',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Армия: ${_num(game.armyOf(playerId), 0)} тыс. · '
            'резерв: ${_num(reserve, 0)} тыс.',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => setState(() {
                _warAction = _WarAction.front;
                _frontSelection = {};
                _frontShare = 1.0;
                _warSourceId = null;
                _warTargetId = null;
                _redeployTargetId = null;
                _selectedRegion = null;
              }),
              icon: const Icon(Icons.flag_outlined, size: 16),
              label: const Text('Фронт', style: TextStyle(fontSize: 11)),
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          if (movements.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Колонны в пути: ${movements.length}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            for (final movement in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${game.regionName(movement.originRegionId)} → '
                  '${movement.toReserve ? 'резерв' : game.regionName(movement.destinationRegionId)} · '
                  '${_num(movement.troops, 1)} тыс. · '
                  '${movement.remainingDays} дн.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _showMovementsDialog(game),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: const Text('Все марши', style: TextStyle(fontSize: 11)),
              ),
            ),
          ],
        ],
      );
    }

    if (redeployTarget != null && _warAction == _WarAction.redeploy) {
      final maxAmount = math.min(source.troops, game.armyMovementRemaining);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Передислокация',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            '${source.name} → ${redeployTarget.name}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Text(
            'Перебросить: ${_num(_redeployAmount, 1)} из '
            '${_num(maxAmount, 1)} тыс.',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            'Доступно за день: ${_num(game.armyMovementRemaining, 1)} тыс.',
            style: TextStyle(
              color: game.armyMovementRemaining > 0
                  ? AppColors.text.withValues(alpha: 0.72)
                  : const Color(0xFFC0392B),
              fontSize: 11,
            ),
          ),
          Slider(
            value: _redeployAmount.clamp(0, math.max(1, maxAmount)),
            max: math.max(1, maxAmount),
            divisions: maxAmount <= 0 ? null : 20,
            label: '${_num(_redeployAmount, 1)} тыс.',
            onChanged: maxAmount > 0
                ? (value) {
                    setState(() => _redeployAmount = value);
                  }
                : null,
          ),
          Row(
            children: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _redeployTargetId = null;
                    _redeployAmount = 0;
                  });
                },
                child: const Text('Отмена'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: maxAmount <= 0
                    ? null
                    : () {
                        final outcome = game.redeployTroops(
                          source.id,
                          redeployTarget.id,
                          _redeployAmount,
                        );
                        _showSnack(outcome.message);
                        setState(() {
                          _redeployTargetId = null;
                          _redeployAmount = 0;
                          if (outcome.ok) {
                            _warSourceId = null;
                            _warTargetId = null;
                            _warAction = _WarAction.attack;
                            _selectedRegion = null;
                          }
                        });
                      },
                child: const Text('Перебросить'),
              ),
            ],
          ),
        ],
      );
    }

    if (target != null && _warAction == _WarAction.attack) {
      final war = game.warForAttack(source.id, target.id);
      final maxTroops = source.troops;
      final selectedTroops = _attackTroops <= 0
          ? maxTroops
          : _attackTroops.clamp(0.0, maxTroops).toDouble();
      final estimate = war == null
          ? null
          : game.battleEstimate(
              war.id,
              target.id,
              sourceRegionId: source.id,
              troops: selectedTroops,
            );
      final targetCountryId = target.controllerId;
      final targetName =
          game.state.countries[targetCountryId]?.name ?? targetCountryId;
      final canAttack = estimate?.canAttack ?? false;
      final chance = estimate?.winChance ?? 0;
      final displayChance = known
          ? '$chance%'
          : '≈${((chance / 10).round() * 10).clamp(0, 100)}%';
      final enemyTroops = _troopText(target.troops, approximate: !known);
      final attackerLoss = estimate?.attackerLossEstimate ?? 0;
      final defenderLoss = estimate?.defenderLossEstimate ?? 0;
      final attackFactors = estimate?.attackFactors ?? const [];
      final defenseFactors = estimate?.defenseFactors ?? const [];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Атака: ${target.name}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            targetName,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
          if (target.isOccupied && target.ownerId != target.controllerId)
            Text(
              'Оккупирован: ${game.state.countries[target.ownerId]?.name ?? target.ownerId}',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'В атаку: ${_num(selectedTroops, 1)} из ${_num(maxTroops, 1)} тыс.',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          Slider(
            value: selectedTroops.clamp(0.0, math.max(0.1, maxTroops)),
            min: 0,
            max: math.max(0.1, maxTroops),
            onChanged: maxTroops <= 0
                ? null
                : (value) => setState(() => _attackTroops = value),
          ),
          Row(
            children: [
              TextButton(
                onPressed: maxTroops <= 0
                    ? null
                    : () => setState(() => _attackTroops = maxTroops * 0.5),
                child: const Text('50%'),
              ),
              TextButton(
                onPressed: maxTroops <= 0
                    ? null
                    : () => setState(() => _attackTroops = maxTroops),
                child: const Text('Все'),
              ),
            ],
          ),
          _WarInfoRow(
            label: 'Ваши войска',
            value: '${_num(selectedTroops, 1)} тыс.',
          ),
          _WarInfoRow(
            label: known ? 'Войска врага' : 'Войска врага (оценка)',
            value: enemyTroops,
          ),
          _WarInfoRow(label: 'Шанс победы', value: displayChance),
          _WarInfoRow(
            label: 'Ожидаемые потери',
            value: '~${_num(attackerLoss, 1)} / ~${_num(defenderLoss, 1)} тыс.',
          ),
          if (attackFactors.isNotEmpty || defenseFactors.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Почему так:',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Ваши: ${attackFactors.map((f) => '${f.label} ${f.text}').join(' · ')}',
              style: const TextStyle(fontSize: 11, height: 1.35),
            ),
            Text(
              'Враг: ${defenseFactors.map((f) => '${f.label} ${f.text}').join(' · ')}',
              style: const TextStyle(fontSize: 11, height: 1.35),
            ),
          ],
          if (!known)
            Text(
              'Точные силы врага скрыты. Разведка покажет их точно.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          if (estimate?.reason != null) ...[
            const SizedBox(height: 4),
            Text(
              estimate!.reason!,
              style: const TextStyle(color: Color(0xFFC0392B), fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _warTargetId = null),
                child: const Text('Отмена'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: canAttack
                    ? () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Начать бой?'),
                            content: Text(
                              'В атаку пойдёт ${_num(selectedTroops, 1)} тыс. '
                              'из ${_num(maxTroops, 1)}. '
                              'Шанс победы: $displayChance. '
                              'Потери оцениваются в '
                              '~${_num(attackerLoss, 1)} тыс.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('Отмена'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Атаковать'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !mounted) return;
                        final outcome = game.attackRegion(
                          war!.id,
                          target.id,
                          sourceRegionId: source.id,
                          troops: selectedTroops,
                        );
                        _showSnack(outcome.message);
                        final remaining =
                            outcome.state.regions[source.id]?.troops ?? 0;
                        setState(() {
                          _warTargetId = null;
                          _attackTroops = 0;
                          if (remaining <= 0) {
                            _warSourceId = null;
                            _warAction = _WarAction.attack;
                            _selectedRegion = null;
                          }
                        });
                      }
                    : null,
                icon: const Icon(Icons.gps_fixed, size: 18),
                label: const Text('Атаковать'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB03A3A),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final remaining = game.armyMovementRemaining;
    final capacity = game.armyMovementCapacity;
    final attackable = game.attackOptionsFrom(source.id).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          source.name,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 3),
        Text(
          'Гарнизон: ${_num(source.troops, 1)} тыс. · '
          'резерв: ${_num(reserve, 1)} тыс. · '
          'ход: ${_num(remaining, 1)} / ${_num(capacity, 1)} тыс. · '
          'недовольство: ${source.unrest.toStringAsFixed(0)}%',
          style: TextStyle(
            color: remaining > 0
                ? AppColors.text.withValues(alpha: 0.72)
                : const Color(0xFFC0392B),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => showGarrisonDialog(
                  context,
                  controller: game,
                  regionId: source.id,
                ),
                icon: const Icon(Icons.groups_outlined, size: 16),
                label: const Text(
                  'Гарнизон',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Атака',
              child: FilledButton.tonal(
                onPressed: () {
                  setState(() {
                    _warAction = _WarAction.attack;
                    _warTargetId = null;
                    _redeployTargetId = null;
                  });
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(44, 40),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: _warAction == _WarAction.attack
                        ? const Color(0x9966D9A8)
                        : Colors.transparent,
                  ),
                ),
                child: const Icon(Icons.gps_fixed, size: 19),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Передислокация',
              child: FilledButton.tonal(
                onPressed: () {
                  setState(() {
                    _warAction = _WarAction.redeploy;
                    _warTargetId = null;
                    _redeployTargetId = null;
                  });
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(44, 40),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: _warAction == _WarAction.redeploy
                        ? const Color(0x9966D9A8)
                        : Colors.transparent,
                  ),
                ),
                child: const Icon(Icons.swap_horiz, size: 19),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Фронт',
              child: FilledButton.tonal(
                onPressed: () {
                  setState(() {
                    _warAction = _WarAction.front;
                    _frontSelection = {};
                    _frontShare = 1.0;
                    _warSourceId = null;
                    _warTargetId = null;
                    _redeployTargetId = null;
                    _selectedRegion = null;
                  });
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(44, 40),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.flag_outlined, size: 19),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                'Укрепления: ${source.fortification.toStringAsFixed(0)} / '
                '${sim.maxFortification.toStringAsFixed(0)}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
            ),
            TextButton.icon(
              onPressed:
                  source.fortification >= sim.maxFortification ||
                      game.country.treasury < game.fortificationCost(source.id)
                  ? null
                  : () {
                      final outcome = game.buildFortification(source.id);
                      _showSnack(outcome.message);
                    },
              icon: const Icon(Icons.shield_outlined, size: 15),
              label: Text(
                'Укрепить +2 · ${_money(game.fortificationCost(source.id))}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Развитие: ${source.development.toStringAsFixed(0)} / 100',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
            ),
            TextButton.icon(
              onPressed:
                  source.development >= 100 ||
                      game.country.treasury <
                          game.regionalInvestmentCost(source.id)
                  ? null
                  : () {
                      final outcome = game.investInRegion(source.id);
                      _showSnack(outcome.message);
                    },
              icon: const Icon(Icons.trending_up, size: 15),
              label: Text(
                'Развитие +5 · ${_money(game.regionalInvestmentCost(source.id))}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
        if (_warAction == _WarAction.redeploy)
          Text(
            'Выбери свою область для переброски.',
            style: TextStyle(
              color: const Color(0xFF66D9A8).withValues(alpha: 0.9),
              fontSize: 11,
              height: 1.25,
            ),
          )
        else
          Text(
            attackable > 0
                ? 'Целей рядом: $attackable. Выбери область врага.'
                : 'Рядом нет целей: нужна общая граница и война.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
              height: 1.25,
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildTopBar(WorldMapData data) {
    final country = _selectedCountry == null
        ? null
        : data.country(_selectedCountry!);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.surface,
                AppColors.surface.withValues(alpha: 0),
              ],
            ),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Назад',
              ),
              const SizedBox(width: 4),
              if (country != null) ...[
                CountryFlag(countryId: country.id, width: 32, height: 20),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.newGame != null
                          ? AppStrings.newGameTitle
                          : 'Карта мира',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      country?.nameRu ??
                          (widget.newGame != null
                              ? AppStrings.newGameMapHint
                              : 'Выбери страну или регион'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    ),
                    if (widget.newGame != null)
                      Text(
                        '${difficultyLabel(_difficulty)} · '
                        '${scenarioLabel(_scenario)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primary.withValues(alpha: 0.85),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (_challenge != sim.GameChallenge.none)
                      Text(
                        'Испытание: ${challengeLabel(_challenge)} · '
                        '$_horizonDays дн.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primary.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              if (_selectedCountry != null) ...[
                FilledButton.icon(
                  onPressed: () => _startGame(_selectedCountry!),
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('Играть'),
                ),
                const SizedBox(width: 6),
              ],
              FilledButton.tonalIcon(
                onPressed: _pickCountry,
                icon: const Icon(Icons.public, size: 18),
                label: const Text('Страна'),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _fitWorld,
                icon: const Icon(Icons.center_focus_strong),
                tooltip: 'Весь мир',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegionPanel(WorldMapData data) {
    final region = _selectedRegion!;
    final country = data.country(region.country);
    final archetype = country == null
        ? null
        : _countryArchetypeFor(data, country);

    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: SafeArea(
        top: false,
        child: RepaintBoundary(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.text.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0x33FFD166),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.place, color: Color(0xFFB26A00)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          region.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${country?.nameRu ?? region.country} · '
                          '${archetype?.title ?? 'страна'} · '
                          'соседей: ${region.neighbors.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _startGame(region.country),
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Играть'),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: () => _focusCountry(region.country),
                    child: const Text('К стране'),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _selectedRegion = null;
                      _selectedCountry = null;
                    }),
                    icon: const Icon(Icons.close),
                    tooltip: 'Закрыть',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildZoomControls() {
    return Positioned(
      right: 16,
      bottom: _game != null ? 96 : (_selectedRegion == null ? 28 : 112),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MapControlButton(
              icon: Icons.add,
              tooltip: 'Приблизить',
              onPressed: () => _zoomBy(1.4),
            ),
            const SizedBox(height: 8),
            _MapControlButton(
              icon: Icons.remove,
              tooltip: 'Отдалить',
              onPressed: () => _zoomBy(1 / 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarInfoRow extends StatelessWidget {
  const _WarInfoRow({required this.label, required this.value});

  final String label;
  final String value;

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
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

enum _WarAction { attack, redeploy, front }

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        tooltip: tooltip,
        color: AppColors.text,
      ),
    );
  }
}

class _CountryPicker extends StatefulWidget {
  const _CountryPicker({required this.data, required this.countries});

  final WorldMapData data;
  final List<MapCountry> countries;

  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
      ],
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

class _CountryPickerState extends State<_CountryPicker> {
  final TextEditingController _search = TextEditingController();
  late final List<MapCountry> _sorted;
  String _query = '';
  _CountryDifficulty? _filter;

  @override
  void initState() {
    super.initState();
    _sorted = widget.countries.toList()
      ..sort(
        (a, b) => a.nameRu.toLowerCase().compareTo(b.nameRu.toLowerCase()),
      );
    _search.addListener(() {
      setState(() => _query = _search.text);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<MapCountry> get _filtered {
    final query = _query.trim().toLowerCase();
    var result = query.isEmpty
        ? _sorted
        : _sorted
              .where(
                (country) =>
                    country.nameRu.toLowerCase().contains(query) ||
                    country.nameEn.toLowerCase().contains(query) ||
                    country.id.toLowerCase().contains(query),
              )
              .toList(growable: false);
    if (_filter != null) {
      result = result
          .where((country) => _countryDifficultyFor(country) == _filter)
          .toList(growable: false);
    }
    return result;
  }

  Widget _buildRecommended() {
    // Рекомендуем не первые по алфавиту, а разные по географии и типу
    // крупные/средние страны, с которыми новичку проще познакомиться.
    final picked = <MapCountry>[];
    final usedContinents = <String>{};
    for (final country in _sorted) {
      if (_countryDifficultyFor(country) != _CountryDifficulty.easy) continue;
      if (country.regionCount < 6) continue;
      if (!usedContinents.add(country.continent)) continue;
      picked.add(country);
      if (picked.length == 4) break;
    }
    if (picked.length < 4) {
      for (final country in _sorted) {
        if (picked.contains(country)) continue;
        if (_countryDifficultyFor(country) != _CountryDifficulty.easy) {
          continue;
        }
        picked.add(country);
        if (picked.length == 4) break;
      }
    }
    final list = picked.isEmpty ? _sorted.take(4).toList() : picked;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final country = list[index];
          final difficulty = _countryDifficultyFor(country);
          final archetype = _countryArchetypeFor(widget.data, country);
          return Semantics(
            button: true,
            label:
                '${country.nameRu}. ${archetype.title}. '
                '${_difficultyLabel(difficulty)}. '
                'ВВП ${formatMoney(country.gdpBillions)}.',
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).pop(country.id),
              child: Container(
                width: 170,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF3D5AFE).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    CountryFlag(
                      countryId: country.id,
                      width: 26,
                      height: 17,
                      borderRadius: 3,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            country.nameRu,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${archetype.title} · ${_difficultyLabel(difficulty)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countries = _filtered;

    return FractionallySizedBox(
      heightFactor: 0.9,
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
                    const Expanded(
                      child: Text(
                        'Выбери страну',
                        style: TextStyle(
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
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRecommended(),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _search,
                      autofocus: false,
                      decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Название или код (RUS, USA…)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Все'),
                      selected: _filter == null,
                      onSelected: (_) => setState(() => _filter = null),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    for (final difficulty in _CountryDifficulty.values) ...[
                      ChoiceChip(
                        label: Text(_difficultyLabel(difficulty)),
                        selected: _filter == difficulty,
                        onSelected: (_) => setState(() => _filter = difficulty),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: countries.isEmpty
                    ? const Center(child: Text('Ничего не найдено'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                        itemCount: countries.length,
                        itemBuilder: (context, index) {
                          final country = countries[index];
                          final archetype = _countryArchetypeFor(
                            widget.data,
                            country,
                          );
                          final profile = widget.data.countryProfiles
                              ?.profileOf(country.id);
                          final profileNote = profile == null
                              ? ''
                              : ' · стаб. ${profile.stability.round()}'
                                    ' · налог ${(profile.taxRate * 100).round()}%';
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: CountryFlag(
                              countryId: country.id,
                              width: 36,
                              height: 23,
                            ),
                            title: Text(country.nameRu),
                            subtitle: Text(
                              '${archetype.title} · '
                              '${_difficultyLabel(_countryDifficultyFor(country))} · '
                              'ВВП ${formatMoney(country.gdpBillions)} · '
                              '${country.populationMillions.toStringAsFixed(0)} млн'
                              ' · регионов: ${country.regionCount}'
                              '$profileNote',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).pop(country.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapLayerVisuals {
  const _MapLayerVisuals({
    this.countryColors = const {},
    this.regionColors = const {},
  });

  final Map<String, Color> countryColors;
  final Map<String, Color> regionColors;
}

class _ContextHint {
  const _ContextHint({
    required this.id,
    required this.title,
    required this.body,
  });

  final String id;
  final String title;
  final String body;
}

enum _CountryDifficulty { easy, medium, hard }

CountryArchetype _countryArchetypeFor(
  WorldMapData data,
  MapCountry country,
) {
  final profile = data.countryProfiles?.profileOf(country.id);
  return CountryArchetype.of(
    id: country.id,
    gdp: country.gdpBillions,
    population: country.populationMillions,
    continent: country.continent,
    regions: country.regionCount,
    government: profile?.government ?? '',
  );
}

_CountryDifficulty _countryDifficultyFor(MapCountry country) {
  if (country.gdpBillions >= 2000 ||
      country.population >= 100000000 ||
      country.regionCount >= 20) {
    return _CountryDifficulty.easy;
  }
  if (country.gdpBillions >= 300 ||
      country.population >= 30000000 ||
      country.regionCount >= 5) {
    return _CountryDifficulty.medium;
  }
  return _CountryDifficulty.hard;
}

String _difficultyLabel(_CountryDifficulty difficulty) {
  return switch (difficulty) {
    _CountryDifficulty.easy => 'Легко',
    _CountryDifficulty.medium => 'Средне',
    _CountryDifficulty.hard => 'Сложно',
  };
}

Color _relationColor(int relation, {bool colorblind = false}) {
  if (colorblind) {
    if (relation >= 40) return const Color(0xFF4E79A7);
    if (relation >= 10) return const Color(0xFF76B7B2);
    if (relation > -10) return const Color(0xFFEDC948);
    if (relation > -40) return const Color(0xFFF28E2B);
    return const Color(0xFFB07AA1);
  }
  if (relation >= 40) return mapPositiveColor;
  if (relation >= 10) return const Color(0xFF9CCC65);
  if (relation > -10) return mapWarmColor;
  if (relation > -40) return const Color(0xFFFFB74D);
  return mapNegativeColor;
}

Color _economyColor(double gdpPerCapita, {bool colorblind = false}) {
  // gdpPerCapita приходит в долларах, поэтому пороги — 5/15/30/60 тысяч.
  if (colorblind) {
    if (gdpPerCapita < 5000) return const Color(0xFFF28E2B);
    if (gdpPerCapita < 15000) return const Color(0xFFEDC948);
    if (gdpPerCapita < 30000) return const Color(0xFF76B7B2);
    if (gdpPerCapita < 60000) return const Color(0xFF4E79A7);
    return const Color(0xFF59A14F);
  }
  if (gdpPerCapita < 5000) return mapNegativeColor;
  if (gdpPerCapita < 15000) return const Color(0xFFFFB74D);
  if (gdpPerCapita < 30000) return mapWarmColor;
  if (gdpPerCapita < 60000) return const Color(0xFF9CCC65);
  return mapPositiveColor;
}

Color _tensionColor(int level, {bool colorblind = false}) {
  if (colorblind) {
    if (level < 28) return const Color(0xFF4E79A7);
    if (level < 60) return const Color(0xFFEDC948);
    return const Color(0xFFF28E2B);
  }
  if (level < 28) return mapPositiveColor;
  if (level < 60) return mapWarmColor;
  return mapNegativeColor;
}

Color _unrestColor(double unrest, {bool colorblind = false}) {
  if (colorblind) {
    if (unrest < 30) return const Color(0xFF4E79A7);
    if (unrest < 60) return const Color(0xFFEDC948);
    return const Color(0xFFF28E2B);
  }
  if (unrest < 30) return mapPositiveColor;
  if (unrest < 60) return mapWarmColor;
  return mapNegativeColor;
}

Color _intentColor(int stage, {bool colorblind = false}) {
  if (colorblind) {
    if (stage <= 0) return const Color(0xFF4E79A7);
    if (stage <= 2) return const Color(0xFFEDC948);
    return const Color(0xFFF28E2B);
  }
  if (stage <= 0) return mapPositiveColor;
  if (stage <= 2) return mapWarmColor;
  return mapNegativeColor;
}

Color _controlColor(double control, {bool colorblind = false}) {
  if (colorblind) {
    if (control >= 60) return const Color(0xFF4E79A7);
    if (control >= 30) return const Color(0xFFEDC948);
    return const Color(0xFFF28E2B);
  }
  if (control >= 60) return mapPositiveColor;
  if (control >= 30) return mapWarmColor;
  return mapNegativeColor;
}

Color _damageColor(double destruction, {bool colorblind = false}) {
  if (colorblind) {
    if (destruction < 20) return const Color(0xFF4E79A7);
    if (destruction < 55) return const Color(0xFFEDC948);
    return const Color(0xFFF28E2B);
  }
  if (destruction < 20) return mapPositiveColor;
  if (destruction < 55) return mapWarmColor;
  return mapNegativeColor;
}
