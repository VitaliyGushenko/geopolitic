import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/app_settings.dart';
import '../common/app_colors.dart';
import '../map/map_data.dart';
import '../map/map_painter.dart' show MapColors;

/// Результат выбора территорий на карте.
class TerritoryTradeSelection {
  const TerritoryTradeSelection({required this.demand, required this.give});

  final List<String> demand;
  final List<String> give;
}

/// Открывает карту для торга территориями.
///
/// Игрок отмечает территории, которые хочет получить, и территории,
/// которые готов уступить. Цвет обводки показывает, насколько охотно ИИ
/// расстанется с регионом.
Future<TerritoryTradeSelection?> showTerritoryTradeMap(
  BuildContext context, {
  required GameController controller,
  String warId = '',
  String otherId = '',
  Set<String> initialDemand = const {},
  Set<String> initialGive = const {},
}) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<TerritoryTradeSelection>(
    MaterialPageRoute<TerritoryTradeSelection>(
      fullscreenDialog: true,
      builder: (_) => TerritoryTradeMapScreen(
        controller: controller,
        warId: warId,
        otherId: otherId,
        initialDemand: initialDemand,
        initialGive: initialGive,
      ),
    ),
  );
}

class TerritoryTradeMapScreen extends StatefulWidget {
  const TerritoryTradeMapScreen({
    super.key,
    required this.controller,
    this.warId = '',
    this.otherId = '',
    this.initialDemand = const {},
    this.initialGive = const {},
  });

  final GameController controller;
  final String warId;
  final String otherId;
  final Set<String> initialDemand;
  final Set<String> initialGive;

  @override
  State<TerritoryTradeMapScreen> createState() =>
      _TerritoryTradeMapScreenState();
}

class _TerritoryTradeMapScreenState extends State<TerritoryTradeMapScreen> {
  static const double _mapSize = 2048;

  final TransformationController _transform = TransformationController();
  final Set<String> _demand = {};
  final Set<String> _give = {};

  WorldMapData? _data;
  MapColors? _colors;
  String? _error;
  String? _focusedRegionId;
  double _cameraScale = 1;
  Size _viewport = Size.zero;
  bool _loading = true;
  bool _fitted = false;

  String _playerId = '';
  String _enemyId = '';
  Set<String> _demandIds = const {};
  Set<String> _giveIds = const {};
  Set<String> _blockedIds = const {};
  Map<String, sim.RegionTradeAssessment> _assessments = const {};

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformChanged);
    _load();
  }

  @override
  void dispose() {
    _transform.removeListener(_onTransformChanged);
    _transform.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _transform.value.getMaxScaleOnAxis();
    if ((scale - _cameraScale).abs() > 0.02) {
      setState(() => _cameraScale = scale);
    }
  }

  Future<void> _load() async {
    try {
      final data = await WorldMapData.loadCached();
      final state = controller.state;
      final war = widget.warId.isEmpty
          ? null
          : controller.warById(widget.warId);
      if (widget.warId.isNotEmpty && war == null) {
        if (!mounted) return;
        setState(() {
          _error = 'Война уже завершена';
          _loading = false;
        });
        return;
      }
      final playerId = state.playerCountryId;
      final enemyId = war?.opponentLeaderOf(playerId) ?? widget.otherId;
      final demandRegions = war == null
          ? controller.exchangeableRegionsWith(enemyId)
          : controller.exchangeableRegions(widget.warId);
      final giveRegions = war == null
          ? controller.exchangeableOwnRegionsWith(enemyId)
          : controller.exchangeableOwnRegions(widget.warId);
      final blockedRegions = war == null
          ? const <sim.RegionState>[]
          : controller.blockedExchangeRegions(widget.warId);
      final assessments = <String, sim.RegionTradeAssessment>{
        for (final region in demandRegions)
          region.id: sim.assessRegionConcession(
            state,
            regionId: region.id,
            giverId: enemyId,
            claimantId: playerId,
            warId: widget.warId,
          ),
      };
      if (!mounted) return;
      setState(() {
        _data = data;
        _colors = MapColors(
          data.colorIndex,
          colorblind: AppSettings.instance.colorblind,
        );
        _playerId = playerId;
        _enemyId = enemyId;
        _demandIds = demandRegions.map((region) => region.id).toSet();
        _giveIds = giveRegions.map((region) => region.id).toSet();
        _blockedIds = blockedRegions.map((region) => region.id).toSet();
        _assessments = assessments;
        _demand
          ..clear()
          ..addAll(widget.initialDemand.where(_demandIds.contains));
        _give
          ..clear()
          ..addAll(widget.initialGive.where(_giveIds.contains));
        _loading = false;
      });
      _scheduleFit();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось загрузить карту';
        _loading = false;
      });
    }
  }

  void _scheduleFit() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_fitted) _fitToWar();
    });
  }

  Matrix4 _cameraMatrix(double scale, double dx, double dy) {
    return Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, dx)
      ..setEntry(1, 3, dy);
  }

  void _fitToWar() {
    final data = _data;
    if (data == null || _viewport.width <= 0 || _viewport.height <= 0) return;
    final focus = _focusRegions(data);
    var bounds = data.bounds;
    if (focus.isNotEmpty) {
      var left = 1.0;
      var top = 1.0;
      var right = 0.0;
      var bottom = 0.0;
      for (final region in focus) {
        left = math.min(left, region.bounds.left);
        top = math.min(top, region.bounds.top);
        right = math.max(right, region.bounds.right);
        bottom = math.max(bottom, region.bounds.bottom);
      }
      if (right > left && bottom > top) {
        bounds = ui.Rect.fromLTRB(left, top, right, bottom).inflate(0.02);
      }
    }
    final worldWidth = bounds.width * _mapSize;
    final worldHeight = bounds.height * _mapSize;
    if (worldWidth <= 0 || worldHeight <= 0) return;
    final fit = math.min(
      _viewport.width / worldWidth,
      _viewport.height / worldHeight,
    );
    final scale = (fit * 0.88).clamp(0.30, 4.5);
    final center = Offset(
      bounds.center.dx * _mapSize,
      bounds.center.dy * _mapSize,
    );
    final dx = _viewport.width / 2 - center.dx * scale;
    final dy = _viewport.height / 2 - center.dy * scale;
    _transform.value = _cameraMatrix(scale, dx, dy);
    setState(() {
      _cameraScale = scale;
      _fitted = true;
    });
  }

  List<MapRegion> _focusRegions(WorldMapData data) {
    final state = controller.state;
    final result = <MapRegion>[];
    for (final entry in state.regions.entries) {
      if (!_demandIds.contains(entry.key) && !_blockedIds.contains(entry.key)) {
        continue;
      }
      final region = entry.value;
      if (region.controllerId == _playerId) {
        final mapRegion = data.regionsById[entry.key];
        if (mapRegion != null) result.add(mapRegion);
      }
    }
    if (result.isEmpty) {
      final enemyCapital = state.countries[_enemyId]?.capitalRegionId;
      final playerCapital = state.countries[_playerId]?.capitalRegionId;
      for (final id in [enemyCapital, playerCapital]) {
        if (id == null || id.isEmpty) continue;
        final mapRegion = data.regionsById[id];
        if (mapRegion != null) result.add(mapRegion);
      }
    }
    return result;
  }

  void _toggleRegion(String regionId) {
    if (_blockedIds.contains(regionId)) {
      setState(() => _focusedRegionId = regionId);
      return;
    }
    if (_demandIds.contains(regionId)) {
      setState(() {
        _focusedRegionId = regionId;
        if (!_demand.remove(regionId)) {
          _demand.add(regionId);
        }
      });
      return;
    }
    if (_giveIds.contains(regionId)) {
      setState(() {
        _focusedRegionId = regionId;
        if (!_give.remove(regionId)) {
          _give.add(regionId);
        }
      });
      return;
    }
    setState(() => _focusedRegionId = regionId);
  }

  void _handleTap(TapUpDetails details) {
    final data = _data;
    if (data == null) return;
    final scene = _transform.toScene(details.localPosition);
    final point = Offset(scene.dx / _mapSize, scene.dy / _mapSize);
    final region = data.regionAt(point);
    if (region == null) return;
    _toggleRegion(region.id);
  }

  void _reset() {
    setState(() {
      _demand.clear();
      _give.clear();
      _focusedRegionId = null;
    });
  }

  void _done() {
    Navigator.of(context).pop(
      TerritoryTradeSelection(
        demand: _demand.toList(growable: false),
        give: _give.toList(growable: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Торг территориями'),
        actions: [
          TextButton(
            onPressed: _demand.isEmpty && _give.isEmpty ? null : _reset,
            child: const Text('Сбросить'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _errorState(_error!)
          : LayoutBuilder(
              builder: (context, constraints) {
                if (_viewport != constraints.biggest) {
                  _viewport = constraints.biggest;
                  _scheduleFit();
                }
                return _buildMap(constraints.biggest);
              },
            ),
    );
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 40, color: AppColors.text),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(Size size) {
    final data = _data!;
    final state = controller.state;
    final revision = Object.hashAll([
      _demand.length,
      _give.length,
      _blockedIds.length,
      _focusedRegionId,
      AppColors.isDark,
      AppSettings.instance.colorblind,
    ]);
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _handleTap,
          child: InteractiveViewer(
            transformationController: _transform,
            constrained: false,
            minScale: 0.15,
            maxScale: 14,
            boundaryMargin: const EdgeInsets.all(900),
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: _mapSize,
              height: _mapSize,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _TerritoryTradePainter(
                    data: data,
                    state: state,
                    colors: _colors!,
                    cameraScale: _cameraScale,
                    revision: revision,
                    playerId: _playerId,
                    enemyId: _enemyId,
                    demandIds: _demandIds,
                    giveIds: _giveIds,
                    blockedIds: _blockedIds,
                    selectedDemand: _demand,
                    selectedGive: _give,
                    assessments: _assessments,
                    focusedRegionId: _focusedRegionId,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(left: 12, right: 12, top: 10, child: _legend()),
        Positioned(left: 12, right: 12, bottom: 12, child: _bottomPanel(state)),
      ],
    );
  }

  Widget _legend() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 12)],
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _legendDot(AppColors.positive, 'ИИ отдаст легко'),
          _legendDot(AppColors.warning, 'Будет торговаться'),
          _legendDot(AppColors.danger, 'Откажется'),
          _legendDot(AppColors.primary, 'Уступаем мы'),
          _legendDot(
            AppColors.text.withValues(alpha: 0.55),
            'Крест — не закреплён, нельзя',
          ),
          Text(
            'Нажмите на территорию, чтобы выбрать или снять выбор',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _bottomPanel(sim.WorldState state) {
    final focused = _focusedRegionId == null
        ? null
        : state.regions[_focusedRegionId];
    final assessment = focused == null ? null : _assessments[focused.id];
    final isBlocked = focused != null && _blockedIds.contains(focused.id);
    final demandValue = _demand.fold<double>(
      0,
      (sum, id) => sum + (_assessments[id]?.value ?? 0),
    );
    final giveValue = _give.fold<double>(
      0,
      (sum, id) =>
          sum +
          sim
              .assessRegionConcession(
                state,
                regionId: id,
                giverId: _playerId,
                claimantId: _enemyId,
                warId: widget.warId,
              )
              .value,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 16)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (focused != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    focused.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                _pill(
                  _demandIds.contains(focused.id)
                      ? 'Получаем'
                      : _giveIds.contains(focused.id)
                      ? 'Уступаем'
                      : isBlocked
                      ? 'Нельзя выбрать'
                      : 'Недоступно',
                  _demandIds.contains(focused.id)
                      ? AppColors.primary
                      : _giveIds.contains(focused.id)
                      ? AppColors.warning
                      : isBlocked
                      ? AppColors.danger
                      : AppColors.text,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _regionDetails(state, focused, assessment),
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 11,
                height: 1.3,
              ),
            ),
            if (isBlocked) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'Нельзя включить в сделку: регион занят, но ещё не закреплён. '
                  'Контроль ${focused.control.toStringAsFixed(0)}% из '
                  '${sim.RegionState.consolidationThreshold.toStringAsFixed(0)}%. '
                  'Держите в нём гарнизон, пока контроль не достигнет порога.',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  'Получаем: ${_demand.length} · Уступаем: ${_give.length}'
                  '${_blockedIds.isEmpty ? '' : ' · Нельзя: ${_blockedIds.length}'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                _balanceLabel(demandValue, giveValue),
                style: TextStyle(
                  color: _balanceColor(demandValue, giveValue),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Отмена'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _demand.isEmpty && _give.isEmpty ? null : _done,
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Готово'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _regionDetails(
    sim.WorldState state,
    sim.RegionState region,
    sim.RegionTradeAssessment? assessment,
  ) {
    final owner = state.countries[region.ownerId]?.name ?? region.ownerId;
    final controller =
        state.countries[region.controllerId]?.name ?? region.controllerId;
    final parts = <String>[
      'ВВП ${region.gdp.toStringAsFixed(1)} млрд',
      'гарнизон ${region.troops.toStringAsFixed(1)} тыс.',
      'контроль ${region.control.toStringAsFixed(0)}%',
      if (region.controllerId != region.ownerId) 'оккупирован: $controller',
      'владелец: $owner',
    ];
    if (assessment != null) {
      parts.add(
        'ИИ: ${_readinessLabel(assessment.readiness)} — ${assessment.reason}',
      );
    }
    return parts.join(' · ');
  }

  String _readinessLabel(double readiness) {
    if (readiness >= 0.6) return 'отдаст легко';
    if (readiness >= 0.3) return 'будет торговаться';
    return 'будет сопротивляться';
  }

  String _balanceLabel(double demandValue, double giveValue) {
    if (demandValue <= 0 && giveValue <= 0) return 'Сделка пустая';
    final balance = giveValue - demandValue;
    if (balance >= -5 && balance <= 5) return 'Примерный баланс';
    return balance > 0 ? 'Выгодно противнику' : 'Противник потребует доплату';
  }

  Color _balanceColor(double demandValue, double giveValue) {
    if (demandValue <= 0 && giveValue <= 0) return AppColors.text;
    final balance = giveValue - demandValue;
    if (balance >= -5 && balance <= 5) return AppColors.positive;
    return balance > 0 ? AppColors.positive : AppColors.danger;
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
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
}

class _TerritoryTradePainter extends CustomPainter {
  _TerritoryTradePainter({
    required this.data,
    required this.state,
    required this.colors,
    required this.cameraScale,
    required this.revision,
    required this.playerId,
    required this.enemyId,
    required this.demandIds,
    required this.giveIds,
    required this.blockedIds,
    required this.selectedDemand,
    required this.selectedGive,
    required this.assessments,
    required this.focusedRegionId,
  });

  final WorldMapData data;
  final sim.WorldState state;
  final MapColors colors;
  final double cameraScale;
  final int revision;
  final String playerId;
  final String enemyId;
  final Set<String> demandIds;
  final Set<String> giveIds;
  final Set<String> blockedIds;
  final Set<String> selectedDemand;
  final Set<String> selectedGive;
  final Map<String, sim.RegionTradeAssessment> assessments;
  final String? focusedRegionId;

  final Paint _fill = Paint()..style = PaintingStyle.fill;
  final Paint _border = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    if (side <= 0 || cameraScale <= 0) return;
    final clip = canvas.getLocalClipBounds();
    final visible = clip.isEmpty || !clip.isFinite
        ? const Rect.fromLTRB(0, 0, 1, 1)
        : Rect.fromLTRB(
            clip.left / side,
            clip.top / side,
            clip.right / side,
            clip.bottom / side,
          );

    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.ocean);
    canvas.save();
    canvas.scale(side);

    final pixelsPerUnit = cameraScale * side;
    final borderWidth = (0.55 / pixelsPerUnit).clamp(0.00001, 0.008);
    final fineWidth = (1.6 / pixelsPerUnit).clamp(0.00001, 0.03);
    final selectedWidth = (2.6 / pixelsPerUnit).clamp(0.00001, 0.05);

    for (final region in data.regions) {
      if (!region.bounds.overlaps(visible)) continue;
      final simRegion = state.regions[region.id];
      final controllerId = simRegion?.controllerId ?? region.country;
      var color = colors.forCountry(controllerId);
      final isDemand = demandIds.contains(region.id);
      final isGive = giveIds.contains(region.id);
      if (!isDemand && !isGive) {
        color = Color.lerp(color, AppColors.background, 0.52)!;
      }
      _fill.color = color;
      canvas.drawPath(region.path, _fill);
      _border
        ..color = AppColors.mapBorder.withValues(alpha: 0.32)
        ..strokeWidth = borderWidth;
      canvas.drawPath(region.path, _border);
    }

    // Обводка доступных регионов: цвет говорит о готовности ИИ.
    for (final regionId in demandIds) {
      final region = data.regionsById[regionId];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      final readiness = assessments[regionId]?.readiness ?? 0;
      _outline
        ..color = _readinessColor(readiness).withValues(alpha: 0.9)
        ..strokeWidth = fineWidth;
      canvas.drawPath(region.path, _outline);
    }
    for (final regionId in giveIds) {
      final region = data.regionsById[regionId];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      _outline
        ..color = AppColors.primary.withValues(alpha: 0.85)
        ..strokeWidth = fineWidth;
      canvas.drawPath(region.path, _outline);
    }

    // Занятые, но незакреплённые регионы: показываем, но выбрать нельзя.
    for (final regionId in blockedIds) {
      final region = data.regionsById[regionId];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      _fill.color = AppColors.text.withValues(alpha: 0.16);
      canvas.drawPath(region.path, _fill);
      _outline
        ..color = AppColors.text.withValues(alpha: 0.65)
        ..strokeWidth = fineWidth;
      canvas.drawPath(region.path, _outline);
      final center = Offset(region.centroid.dx, region.centroid.dy);
      final crossRadius = (3.6 / pixelsPerUnit).clamp(0.00001, 0.025);
      _outline
        ..color = AppColors.text.withValues(alpha: 0.85)
        ..strokeWidth = (1.4 / pixelsPerUnit).clamp(0.00001, 0.012);
      canvas.drawLine(
        center + Offset(-crossRadius, -crossRadius),
        center + Offset(crossRadius, crossRadius),
        _outline,
      );
      canvas.drawLine(
        center + Offset(-crossRadius, crossRadius),
        center + Offset(crossRadius, -crossRadius),
        _outline,
      );
    }

    // Заливка выбранных регионов.
    for (final regionId in selectedDemand) {
      final region = data.regionsById[regionId];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      final color = _readinessColor(assessments[regionId]?.readiness ?? 0);
      _fill.color = color.withValues(alpha: 0.42);
      canvas.drawPath(region.path, _fill);
      _outline
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = selectedWidth;
      canvas.drawPath(region.path, _outline);
      _outline
        ..color = color
        ..strokeWidth = fineWidth;
      canvas.drawPath(region.path, _outline);
    }
    for (final regionId in selectedGive) {
      final region = data.regionsById[regionId];
      if (region == null || !region.bounds.overlaps(visible)) continue;
      _fill.color = AppColors.primary.withValues(alpha: 0.38);
      canvas.drawPath(region.path, _fill);
      _outline
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = selectedWidth;
      canvas.drawPath(region.path, _outline);
      _outline
        ..color = AppColors.primary
        ..strokeWidth = fineWidth;
      canvas.drawPath(region.path, _outline);
    }

    // Метка выбранного региона и точки гарнизонов.
    final focused = focusedRegionId == null
        ? null
        : data.regionsById[focusedRegionId];
    if (focused != null) {
      _outline
        ..color = Colors.white
        ..strokeWidth = selectedWidth;
      canvas.drawPath(focused.path, _outline);
    }
    if (cameraScale >= 0.55) {
      for (final regionId in [...demandIds, ...giveIds, ...blockedIds]) {
        final mapRegion = data.regionsById[regionId];
        final simRegion = state.regions[regionId];
        if (mapRegion == null || simRegion == null) continue;
        if (!mapRegion.bounds.overlaps(visible)) continue;
        final radius = (2.4 / pixelsPerUnit).clamp(0.00001, 0.02);
        final point = Offset(mapRegion.centroid.dx, mapRegion.centroid.dy);
        if (simRegion.controllerId == playerId) {
          _fill.color = const Color(0xFF2F6BFF);
          canvas.drawCircle(point, radius, _fill);
          _outline
            ..color = Colors.white
            ..strokeWidth = radius * 0.6;
          canvas.drawCircle(point, radius, _outline);
        } else if (simRegion.controllerId == enemyId) {
          _outline
            ..color = Colors.white.withValues(alpha: 0.85)
            ..strokeWidth = radius * 0.7;
          canvas.drawCircle(point, radius, _outline);
        }
      }
    }
    canvas.restore();
  }

  Color _readinessColor(double readiness) {
    if (readiness >= 0.6) return AppColors.positive;
    if (readiness >= 0.3) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  bool shouldRepaint(covariant _TerritoryTradePainter oldDelegate) {
    return oldDelegate.revision != revision ||
        oldDelegate.cameraScale != cameraScale ||
        oldDelegate.playerId != playerId ||
        oldDelegate.enemyId != enemyId;
  }
}
