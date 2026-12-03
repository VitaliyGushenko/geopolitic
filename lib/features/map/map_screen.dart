import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/game/save_repository.dart';
import '../../services/game/world_factory.dart';
import '../game/game_screen.dart';
import 'map_data.dart';
import 'map_painter.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.continueGame = false,
    this.repository,
    this.initialData,
    this.initialGame,
  });

  final bool continueGame;
  final SaveRepository? repository;
  final WorldMapData? initialData;
  final GameController? initialGame;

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
    final state = await _saves.loadAutosave();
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

    final game = GameController(state);
    game.addListener(_onGameChanged);
    setState(() {
      _game = game;
      _selectedCountry = state.playerCountryId;
      _selectedRegion = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusCountry(state.playerCountryId);
    });
  }

  void _onGameChanged() {
    if (mounted) setState(() {});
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

  void _openEconomy() {
    final game = _game;
    final data = _data;
    if (game == null || data == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            GameScreen(mapData: data, controller: game, repository: _saves),
      ),
    );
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
          _ForeignCountrySheet(game: game, data: data, countryId: countryId),
    );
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

  void _startGame(String countryId) {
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

    final state = WorldFactory.create(data, countryId);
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
    return GestureDetector(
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
              ),
            ),
          ),
        ),
      ),
    );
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
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'В меню',
              ),
              const SizedBox(width: 4),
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
                      '${_formatDate(game.state.date)} · день ${game.state.day + 1}',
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
              const SizedBox(width: 8),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    children: [
                      _GameChip(label: 'ВВП', value: _money(player.gdp)),
                      const SizedBox(width: 6),
                      _GameChip(label: 'Казна', value: _money(player.treasury)),
                      const SizedBox(width: 6),
                      _GameChip(
                        label: 'Стабильность',
                        value: player.stability.toStringAsFixed(0),
                      ),
                      const SizedBox(width: 6),
                      _GameChip(
                        label: 'Влияние',
                        value:
                            '${game.state.influence}/${sim.WorldState.maxInfluence}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                onPressed: _openEconomy,
                icon: const Icon(Icons.account_balance_outlined),
                tooltip: 'Экономика',
              ),
            ],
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
                'Своя страна — экономика · чужая — дипломатия',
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
            const SizedBox(width: 12),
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

class _ForeignCountrySheet extends StatelessWidget {
  const _ForeignCountrySheet({
    required this.game,
    required this.data,
    required this.countryId,
  });

  final GameController game;
  final WorldMapData data;
  final String countryId;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.62,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF111A2D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) {
              final meta = data.country(countryId);
              final country = game.state.countries[countryId];
              if (country == null) {
                return const Center(child: Text('Страна не найдена'));
              }

              final relation = game.relationWith(countryId);
              final influence = game.influence;
              final relationColor = relation > 20
                  ? const Color(0xFF9FE3B0)
                  : relation < -20
                  ? const Color(0xFFFF9A9A)
                  : Colors.white70;

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              meta?.nameRu ?? country.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${country.id} · ${meta?.continent ?? ''}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: relationColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Отношения: ${relation > 0 ? '+' : ''}$relation',
                          style: TextStyle(
                            color: relationColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 24,
                    runSpacing: 10,
                    children: [
                      _SheetMetric(label: 'ВВП', value: _money(country.gdp)),
                      _SheetMetric(
                        label: 'Население',
                        value: '${_num(country.population)} млн',
                      ),
                      _SheetMetric(
                        label: 'Стабильность',
                        value: country.stability.toStringAsFixed(0),
                      ),
                      _SheetMetric(
                        label: 'Технологии',
                        value: country.tech.toStringAsFixed(1),
                      ),
                      _SheetMetric(
                        label: 'Влияние',
                        value: '$influence / ${game.maxInfluence}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: influence > 0
                        ? () => game.improveRelations(countryId)
                        : null,
                    icon: const Icon(Icons.handshake_outlined),
                    label: const Text('Улучшить отношения (−1)'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: influence > 0
                        ? () => game.worsenRelations(countryId)
                        : null,
                    icon: const Icon(Icons.trending_down),
                    label: const Text('Ухудшить отношения (−1)'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    influence > 0
                        ? 'Очки влияния восстанавливаются каждый день. '
                              'Базовая дипломатия; союзы и санкции — следующий этап.'
                        : 'Очки влияния закончились. Заверши день, чтобы восстановить их.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SheetMetric extends StatelessWidget {
  const _SheetMetric({required this.label, required this.value});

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
              color: Colors.white.withValues(alpha: 0.45),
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

String _money(double value) => '${_num(value)} млрд';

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
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF223052),
                              child: Text(
                                country.id,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(country.nameRu),
                            subtitle: Text(
                              '${country.nameEn} · регионов: ${country.regionCount}',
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
