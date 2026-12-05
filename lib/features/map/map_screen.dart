import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/game/save_repository.dart';
import '../../services/game/world_factory.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../diplomacy/note_dialog.dart';
import '../events/event_dialog.dart';
import '../endgame/ambition_dialog.dart';
import '../endgame/game_end_dialog.dart';
import '../game/diplomacy_overview_sheet.dart';
import '../game/game_screen.dart';
import '../game/intel_overview_sheet.dart';
import '../game/war_sheet.dart';
import '../news/newspaper_dialog.dart';
import '../tutorial/tutorial_dialog.dart';
import '../war/peace_dialog.dart';
import 'diplomacy_sheet.dart';
import 'map_data.dart';
import 'map_focus.dart';
import 'map_painter.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.continueGame = false,
    this.repository,
    this.initialData,
    this.initialGame,
    this.aiDifficulty = sim.AiDifficulty.normal,
  });

  final bool continueGame;
  final SaveRepository? repository;
  final WorldMapData? initialData;
  final GameController? initialGame;
  final sim.AiDifficulty aiDifficulty;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const double _mapSize = 2048;

  final TransformationController _controller = TransformationController();
  late final SaveRepository _saves;
  MapColors? _colors;

  WorldMapData? _data;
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
  bool _tutorialPending = false;

  bool _warMode = false;
  bool _warHelpCollapsed = false;
  String? _warSourceId;
  String? _warTargetId;
  String? _redeployTargetId;
  _WarAction _warAction = _WarAction.attack;
  double _redeployAmount = 0;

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
    _saves = widget.repository ?? SaveRepository();
    final initialGame = widget.initialGame;
    if (initialGame != null) {
      _game = initialGame;
      _game!.addListener(_onGameChanged);
      _selectedCountry = initialGame.state.playerCountryId;
    }
    _controller.addListener(_onTransformChanged);
    _load();
  }

  @override
  void dispose() {
    _game?.removeListener(_onGameChanged);
    _game?.dispose();
    _controller.removeListener(_onTransformChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _controller.value.getMaxScaleOnAxis();
    if ((scale - _cameraScale).abs() > 0.004) {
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
        _colors = MapColors(data.colorIndex);
      });
      if (_game != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusCountry(_game!.state.playerCountryId);
        });
      } else if (widget.continueGame) {
        await _loadAutosave();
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

  Future<void> _loadAutosave() async {
    var state = await _saves.loadAutosave();
    if (!mounted) return;
    if (state == null) {
      setState(() => _loading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_fitted) _fitWorld();
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Сохранение не найдено')));
      return;
    }

    final data = _data;
    var loaded = data == null
        ? state
        : WorldFactory.attachNeighbors(state, data);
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
    setState(() {
      _sanitizeWarSelection();
      _sanitizeConflict();
    });
    _scheduleOverlays();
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

      if (game.state.gameEnd != null && !game.state.gameEndAcknowledged) {
        final newGame = await showGameEndDialog(context, game);
        if (!mounted) return;
        game.acknowledgeGameEnd();
        _saves.autosave(game.state);
        if (newGame) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }
      }

      if (game.state.pendingPeace != null) {
        await showPendingPeaceDialog(context, game);
        if (!mounted) return;
        _saves.autosave(game.state);
      }

      if (game.state.pendingNote != null) {
        final message = await showPendingNoteDialog(context, game);
        if (!mounted) return;
        _saves.autosave(game.state);
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      }

      if (game.state.pendingEvent != null) {
        await showPendingEventDialog(context, game);
        if (!mounted) return;
        _saves.autosave(game.state);
      }

      if (game.newspaperIssue != null) {
        await showNewspaperDialog(context, game);
        if (!mounted) return;
        _saves.autosave(game.state);
      }

      if (_tutorialPending && !game.state.tutorialDone) {
        _tutorialPending = false;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => TutorialDialog(
            onFinish: () {
              game.completeTutorial();
              _saves.autosave(game.state);
            },
          ),
        );
      } else {
        _tutorialPending = false;
      }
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
        _warAction = _WarAction.attack;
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
        _warAction = _WarAction.attack;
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
    });
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _toggleWarMode() {
    setState(() {
      _warMode = !_warMode;
      _warSourceId = null;
      _warTargetId = null;
      _redeployTargetId = null;
      _warAction = _WarAction.attack;
      _selectedRegion = null;
      _clearConflictState();
    });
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
      _handleWarTap(region, game);
      return;
    }

    if (region == null) {
      setState(() => _selectedCountry = game.state.playerCountryId);
      return;
    }

    if (region.country == game.state.playerCountryId) {
      setState(() {
        _selectedCountry = game.state.playerCountryId;
        _selectedRegion = null;
      });
      _openEconomy();
    } else {
      setState(() {
        _selectedCountry = region.country;
        _selectedRegion = null;
      });
      _showForeignCountry(region.country);
    }
  }

  Future<void> _openEconomy() async {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    final focus = await Navigator.of(context).push<MapFocusRequest>(
      MaterialPageRoute<MapFocusRequest>(
        builder: (_) =>
            GameScreen(mapData: data, controller: game, repository: _saves),
      ),
    );
    if (focus != null && mounted) _applyMapFocus(focus);
  }

  void _openDiplomacy() {
    final game = _game;
    if (game == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DiplomacyOverviewSheet(controller: game),
    );
  }

  void _openIntel() {
    final game = _game;
    if (game == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => IntelOverviewSheet(controller: game),
    );
  }

  Future<void> _openWar() async {
    final game = _game;
    if (game == null) return;
    final focus = await showModalBottomSheet<MapFocusRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => WarSheet(controller: game, mapEnabled: true),
    );
    if (focus != null && mounted) _applyMapFocus(focus);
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
              : Color.lerp(base, Colors.white, 0.35)!,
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

    const attackerLeaderColor = Color(0xFFFF6B6B);
    const attackerAllyColor = Color(0xFFFFB199);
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

  void _showForeignCountry(String countryId) {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          ForeignCountrySheet(game: game, data: data, countryId: countryId),
    );
  }

  Map<String, String> _occupations() {
    final game = _game;
    if (game == null) return const {};
    return {
      for (final region in game.state.regions.values)
        if (region.isOccupied) region.id: region.occupierId,
    };
  }

  Map<String, String> _owners() {
    final game = _game;
    if (game == null) return const {};
    return {
      for (final region in game.state.regions.values) region.id: region.ownerId,
    };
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

  void _advanceDay() {
    final game = _game;
    if (game == null) return;
    game.advanceDay();
    _saves.autosave(game.state);
  }

  Future<void> _pickCountry() async {
    final data = _data;
    if (data == null) return;

    final playable = data.countries.values
        .where((country) => country.sovereign)
        .toList(growable: false);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CountryPicker(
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

    final ambition = await showAmbitionDialog(context);
    if (ambition == null || !mounted) return;

    final state = WorldFactory.create(
      data,
      countryId,
      difficulty: widget.aiDifficulty,
      ambition: ambition,
    );
    final game = GameController(state);
    game.addListener(_onGameChanged);

    setState(() {
      _game?.removeListener(_onGameChanged);
      _game?.dispose();
      _game = game;
      _selectedCountry = countryId;
      _selectedRegion = null;
    });
    _focusCountry(countryId);
    _saves.autosave(state);
    _tutorialPending = true;
    _scheduleOverlays();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final game = _game;

    return Scaffold(
      backgroundColor: const Color(0xFF08111F),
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
                  if (_warMode && (!_warHelpCollapsed || _warSourceId != null))
                    _buildWarPanel(data, game),
                  if (_warMode && _warHelpCollapsed && _warSourceId == null)
                    _buildWarHelpButton(),
                  _buildGameBottomBar(),
                ] else ...[
                  _buildTopBar(data),
                  if (_selectedRegion != null) _buildRegionPanel(data),
                ],
                _buildZoomControls(),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildMap(WorldMapData data) {
    final troopLabels = _troopLabels();
    final attackableIds = _attackableRegionIds();
    return Stack(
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
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: WorldMapPainter(
                    data: data,
                    cameraScale: _cameraScale,
                    colors: _colors!,
                    selectedCountry: _selectedCountry,
                    selectedRegion: _selectedRegion?.index,
                    playerCountryId: _game?.state.playerCountryId,
                    occupations: _occupations(),
                    owners: _owners(),
                    attackableRegionIds: attackableIds,
                    warSourceRegionId: _warSourceId,
                    warTargetRegionId: _warTargetId,
                    redeployTargetRegionId: _redeployTargetId,
                    focusCountryIds: _conflictCountryIds,
                    focusCountryColors: _conflictSideColors,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) =>
                  _buildTroopLabelsOverlay(data, troopLabels, attackableIds),
            ),
          ),
        ),
      ],
    );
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
                color: own ? const Color(0xDD1F4D3D) : const Color(0xDD4D1F1F),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: own
                      ? const Color(0xFF66D9A8)
                      : const Color(0xFFFF7B7B),
                ),
              ),
              child: Text(
                entry.value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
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
      color: const Color(0xFF08111F),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error == null)
              const CircularProgressIndicator()
            else
              const Icon(Icons.public_off, size: 48, color: Colors.white54),
            const SizedBox(height: 18),
            Text(
              _error ?? 'Загружаю карту регионов…',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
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
    final player = game.state.player;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 14),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF208111F), Color(0x0008111F)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'В меню',
                  ),
                  const SizedBox(width: 4),
                  CountryFlag(countryId: player.id, width: 30, height: 19),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          player.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${_formatDate(game.state.date)} · день '
                          '${game.state.day + 1}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: _openDiplomacy,
                    icon: const Icon(Icons.handshake_outlined),
                    tooltip: 'Договоры и санкции',
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: _openIntel,
                    icon: const Icon(Icons.radar),
                    tooltip: 'Разведка',
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: _openWar,
                    icon: const Icon(Icons.military_tech_outlined),
                    tooltip: 'Войны и союзы',
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: _openEconomy,
                    icon: const Icon(Icons.account_balance_outlined),
                    tooltip: 'Экономика',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _GameChip(label: 'ВВП', value: _money(player.gdp)),
                  _GameChip(label: 'Казна', value: _money(player.treasury)),
                  _GameChip(
                    label: 'Стабильность',
                    value: player.stability.toStringAsFixed(0),
                  ),
                  _GameChip(
                    label: 'Армия / резерв',
                    value:
                        '${_num(player.army, 0)} / '
                        '${_num(game.armyReserve, 0)}',
                  ),
                  _GameChip(
                    label: 'Влияние',
                    value:
                        '${game.state.influence}/${sim.WorldState.maxInfluence}',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConflictBanner() {
    return Positioned(
      top: 124,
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
              color: const Color(0xF2161E33),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  _focusIsAlliance
                      ? Icons.diversity_3
                      : Icons.local_fire_department_outlined,
                  color: _focusIsAlliance
                      ? (_conflictSideColors.values.isEmpty
                            ? const Color(0xFFFFD166)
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
                          color: Colors.white.withValues(alpha: 0.45),
                          fontSize: 10,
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
                                  ? const Color(0xFFFFD166)
                                  : _conflictSideColors.values.first,
                              text: 'участники',
                            ),
                            Text(
                              'основатель: $_focusFounderName',
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        )
                      else
                        const Wrap(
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
                                color: Colors.white38,
                                fontSize: 10,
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

  Widget _buildGameBottomBar() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                _warMode
                    ? 'Режим войны: выбери свою область, затем цель на карте'
                    : 'Своя страна — экономика · чужая — дипломатия и война',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 11,
                  shadows: const [
                    Shadow(color: Color(0xCC000000), blurRadius: 4),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _toggleWarMode,
              icon: Icon(
                _warMode ? Icons.map_outlined : Icons.military_tech_outlined,
                size: 18,
              ),
              label: Text(_warMode ? 'Карта' : 'Война'),
            ),
            const SizedBox(width: 8),
            FloatingActionButton.extended(
              onPressed: _advanceDay,
              icon: const Icon(Icons.skip_next, size: 20),
              label: const Text('День'),
              tooltip: 'Следующий день',
              elevation: 3,
            ),
          ],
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
        child: Tooltip(
          message: 'Показать подсказку режима войны',
          child: FloatingActionButton.small(
            heroTag: 'war-help',
            onPressed: () => setState(() => _warHelpCollapsed = false),
            backgroundColor: const Color(0xFF1B2A46),
            foregroundColor: Colors.white,
            child: const Icon(Icons.info_outline, size: 20),
          ),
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
    final maxHeight = math.max(190.0, _viewport.height - 190);

    return Positioned(
      left: 16,
      bottom: 88,
      width: width,
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xF2161E33),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _warAction == _WarAction.redeploy
                  ? const Color(0x5566D9A8)
                  : const Color(0x55FFB74D),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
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
    );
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

    if (source == null) {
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
              IconButton(
                onPressed: () => setState(() => _warHelpCollapsed = true),
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Скрыть подсказку',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Армия: ${_num(game.armyOf(playerId), 0)} тыс. · '
            'резерв: ${_num(reserve, 0)} тыс.',
            style: const TextStyle(fontSize: 12),
          ),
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
                  ? Colors.white.withValues(alpha: 0.45)
                  : const Color(0xFFFFB4A9),
              fontSize: 10,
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
      final estimate = war == null
          ? null
          : game.battleEstimate(war.id, target.id, sourceRegionId: source.id);
      final targetName =
          game.state.countries[target.ownerId]?.name ?? target.ownerId;
      final canAttack = estimate?.canAttack ?? false;
      final chance = estimate?.winChance ?? 0;
      final displayChance = known
          ? '$chance%'
          : '≈${((chance / 10).round() * 10).clamp(0, 100)}%';
      final enemyTroops = _troopText(target.troops, approximate: !known);
      final attackerLoss = estimate?.attackerLossEstimate ?? 0;
      final defenderLoss = estimate?.defenderLossEstimate ?? 0;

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
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          _WarInfoRow(
            label: 'Ваши войска',
            value: '${_num(source.troops, 1)} тыс.',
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
          if (!known)
            Text(
              'Точные силы врага скрыты. Разведка покажет их точно.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
          if (estimate?.reason != null) ...[
            const SizedBox(height: 4),
            Text(
              estimate!.reason!,
              style: const TextStyle(color: Color(0xFFFFB4A9), fontSize: 11),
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
                    ? () {
                        final outcome = game.attackRegion(
                          war!.id,
                          target.id,
                          sourceRegionId: source.id,
                        );
                        _showSnack(outcome.message);
                        final remaining =
                            outcome.state.regions[source.id]?.troops ?? 0;
                        setState(() {
                          _warTargetId = null;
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
    final maxTroops = source.troops + math.min(reserve, remaining);
    final minTroops = math.max(0.0, source.troops - remaining);
    final sliderMax = math.max(maxTroops, minTroops + 0.001);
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
          'резерв: ${_num(reserve, 1)} тыс.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.55),
            fontSize: 11,
          ),
        ),
        Text(
          'Перемещение за день: ${_num(remaining, 1)} / '
          '${_num(capacity, 1)} тыс.',
          style: TextStyle(
            color: remaining > 0
                ? Colors.white.withValues(alpha: 0.45)
                : const Color(0xFFFFB4A9),
            fontSize: 10,
          ),
        ),
        Slider(
          value: source.troops.clamp(minTroops, sliderMax),
          min: minTroops,
          max: sliderMax,
          divisions: maxTroops <= minTroops ? null : 30,
          label: '${_num(source.troops, 1)} тыс.',
          onChanged: remaining > 0
              ? (value) {
                  game.setRegionTroops(source.id, value);
                }
              : null,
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
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              height: 1.25,
            ),
          ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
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
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: _warAction == _WarAction.attack
                        ? const Color(0x9966D9A8)
                        : Colors.transparent,
                  ),
                ),
                child: const Icon(Icons.gps_fixed, size: 20),
              ),
            ),
            const SizedBox(width: 8),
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
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: _warAction == _WarAction.redeploy
                        ? const Color(0x9966D9A8)
                        : Colors.transparent,
                  ),
                ),
                child: const Icon(Icons.swap_horiz, size: 20),
              ),
            ),
          ],
        ),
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
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF208111F), Color(0x0008111F)],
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
                    const Text(
                      'Карта мира',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      country?.nameRu ?? 'Выбери страну или регион',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12,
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

    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
          decoration: BoxDecoration(
            color: const Color(0xF2161E33),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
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
                child: const Icon(Icons.place, color: Color(0xFFFFD166)),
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
                      '${country?.nameRu ?? region.country} · соседей: ${region.neighbors.length}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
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
                color: Colors.white.withValues(alpha: 0.5),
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

enum _WarAction { attack, redeploy }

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
      color: const Color(0xE6161E33),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        tooltip: tooltip,
        color: Colors.white,
      ),
    );
  }
}

class _CountryPicker extends StatefulWidget {
  const _CountryPicker({required this.countries});

  final List<MapCountry> countries;

  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _GameChip extends StatelessWidget {
  const _GameChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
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
        Text(text, style: const TextStyle(color: Colors.white54, fontSize: 10)),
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
    if (query.isEmpty) return _sorted;
    return _sorted
        .where(
          (country) =>
              country.nameRu.toLowerCase().contains(query) ||
              country.nameEn.toLowerCase().contains(query) ||
              country.id.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final countries = _filtered;

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF111A2D),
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
                  color: Colors.white.withValues(alpha: 0.18),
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
                child: TextField(
                  controller: _search,
                  autofocus: false,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Название или код (RUS, USA…)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: countries.isEmpty
                    ? const Center(child: Text('Ничего не найдено'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                        itemCount: countries.length,
                        itemBuilder: (context, index) {
                          final country = countries[index];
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
                              '${country.id} · ${country.nameEn} · '
                              'регионов: ${country.regionCount}',
                              maxLines: 1,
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
