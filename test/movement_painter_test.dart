import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_painter.dart';
import 'package:geopolitica/features/map/movement_painter.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

WorldMapData _data() {
  return WorldMapData.fromJson(<String, dynamic>{
    'bounds': <num>[0, 0, 1, 1],
    'countries': <String, dynamic>{},
    'regions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'A',
        'country': 'AAA',
        'name': 'A',
        'rings': <List<num>>[
          <num>[0, 0, 0.2, 0, 0.2, 0.2, 0, 0.2],
        ],
        'bbox': <num>[0, 0, 0.2, 0.2],
        'centroid': <num>[0.1, 0.1],
        'neighbors': <int>[],
      },
      <String, dynamic>{
        'id': 'B',
        'country': 'BBB',
        'name': 'B',
        'rings': <List<num>>[
          <num>[0.4, 0.4, 0.6, 0.4, 0.6, 0.6, 0.4, 0.6],
        ],
        'bbox': <num>[0.4, 0.4, 0.6, 0.6],
        'centroid': <num>[0.5, 0.5],
        'neighbors': <int>[],
      },
    ],
  });
}

sim.ArmyMovement _movement({
  required String id,
  required double troops,
  double legProgress = 0,
  String countryId = 'AAA',
  sim.ArmyMoveMode mode = sim.ArmyMoveMode.land,
}) {
  return sim.ArmyMovement(
    id: id,
    countryId: countryId,
    troops: troops,
    originRegionId: 'A',
    destinationRegionId: 'B',
    path: const ['A', 'B'],
    legProgress: legProgress,
    mode: mode,
    startDay: 0,
    arrivalDay: 1,
  );
}

void main() {
  test('свои марши видны, чужие — только после разведки', () {
    final movements = [
      _movement(id: 'own', troops: 5),
      _movement(id: 'spied', troops: 6, countryId: 'BBB'),
      _movement(id: 'hidden', troops: 7, countryId: 'CCC'),
    ];

    final visible = visibleMovementsFor(
      movements: movements,
      playerCountryId: 'AAA',
      isIntelRevealed: (countryId) => countryId == 'BBB',
    );

    expect(visible.map((movement) => movement.id), ['own', 'spied']);
  });

  test('маркер стоит на прямой между регионами', () {
    final data = _data();
    final markers = buildMovementMarkers(
      data: data,
      movements: [_movement(id: 'm1', troops: 10)],
      cameraScale: 1,
      mapSize: 2048,
    );

    expect(markers, hasLength(1));
    expect(markers.single.position.dx, closeTo(0.1, 0.001));
    expect(markers.single.position.dy, closeTo(0.1, 0.001));
    expect(markers.single.troops, 10);
  });

  test('шлем едет по прямой по progressFraction', () {
    final data = _data();
    final markers = buildMovementMarkers(
      data: data,
      movements: [_movement(id: 'm1', troops: 10, legProgress: 0.5)],
      cameraScale: 1,
      mapSize: 2048,
    );

    expect(markers.single.position.dx, closeTo(0.3, 0.001));
    expect(markers.single.position.dy, closeTo(0.3, 0.001));
  });

  test('близкие колонны склеиваются в один маркер', () {
    final data = _data();
    final markers = buildMovementMarkers(
      data: data,
      movements: [
        _movement(id: 'm1', troops: 10),
        _movement(id: 'm2', troops: 5),
      ],
      cameraScale: 1,
      mapSize: 2048,
    );

    expect(markers, hasLength(1));
    expect(markers.single.movements, hasLength(2));
    expect(markers.single.troops, 15);
  });

  test('попадание в маркер и промах', () {
    final data = _data();
    final movements = [_movement(id: 'm1', troops: 10)];

    expect(
      movementMarkerAt(
        data: data,
        movements: movements,
        point: const ui.Offset(0.1, 0.1),
        cameraScale: 1,
        mapSize: 2048,
      ),
      isNotNull,
    );
    expect(
      movementMarkerAt(
        data: data,
        movements: movements,
        point: const ui.Offset(0.9, 0.9),
        cameraScale: 1,
        mapSize: 2048,
      ),
      isNull,
    );
  });

  test('painter рисует морской конвой', () {
    final data = _data();
    final colors = MapColors(const {});
    final movement = _movement(
      id: 'naval',
      troops: 8,
      mode: sim.ArmyMoveMode.naval,
    );
    final markers = buildMovementMarkers(
      data: data,
      movements: [movement],
      cameraScale: 1,
      mapSize: 2048,
    );
    expect(markers.single.movements.single.mode, sim.ArmyMoveMode.naval);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    MovementPainter(
      data: data,
      movements: [movement],
      colors: colors,
      playerCountryId: 'AAA',
      cameraScale: 1,
    ).paint(canvas, const ui.Size(2048, 2048));
    recorder.endRecording().dispose();
  });

  test('painter не падает на пустом и непустом списке', () {
    final data = _data();
    final colors = MapColors(const {});
    final empty = MovementPainter(
      data: data,
      movements: const [],
      colors: colors,
      playerCountryId: 'AAA',
      cameraScale: 1,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    empty.paint(canvas, const ui.Size(2048, 2048));

    final filled = MovementPainter(
      data: data,
      movements: [_movement(id: 'm1', troops: 10)],
      colors: colors,
      playerCountryId: 'AAA',
      cameraScale: 1,
    );
    filled.paint(canvas, const ui.Size(2048, 2048));
    recorder.endRecording().dispose();
  });
}
