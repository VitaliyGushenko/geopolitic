import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_painter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

WorldMapData testMap() {
  return WorldMapData.fromJson({
    'version': 1,
    'bounds': [0, 0, 1, 1],
    'countries': {
      'AAA': {
        'nameRu': 'Тестландия',
        'nameEn': 'Testland',
        'continent': 'Test',
        'population': 10000000,
        'gdp': 100000,
        'sovereign': true,
        'label': [0.5, 0.5],
        'regions': 1,
        'rings': [
          [0, 0, 1, 0, 1, 1, 0, 1, 0, 0],
        ],
        'bbox': [0, 0, 1, 1],
        'centroid': [0.5, 0.5],
      },
    },
    'regions': [
      {
        'id': 'AAA-1',
        'country': 'AAA',
        'name': 'Регион',
        'rings': [
          [0, 0, 1, 0, 1, 1, 0, 1, 0, 0],
        ],
        'bbox': [0, 0, 1, 1],
        'centroid': [0.5, 0.5],
        'neighbors': [],
      },
    ],
  });
}

void main() {
  testWidgets('текст подписи центрирован в плашке', (tester) async {
    final data = testMap();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 400,
              height: 400,
              child: CustomPaint(
                size: const Size(400, 400),
                painter: WorldMapPainter(
                  data: data,
                  cameraScale: 1,
                  colors: MapColors(data.colorIndex),
                  playerCountryId: 'AAA',
                  owners: const {'AAA-1': 'AAA'},
                  troopLabels: const {'AAA-1': '2.7'},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage());
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final dataBytes = bytes!.buffer.asUint8List();

    var minX = image!.width;
    var maxX = -1;
    var minY = image.height;
    var maxY = -1;
    for (var y = 0; y < image.height; y += 1) {
      for (var x = 0; x < image.width; x += 1) {
        final offset = (y * image.width + x) * 4;
        final r = dataBytes[offset];
        final g = dataBytes[offset + 1];
        final b = dataBytes[offset + 2];
        final a = dataBytes[offset + 3];
        if (a > 200 && r > 220 && g > 220 && b > 220) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }

    expect(maxX, greaterThanOrEqualTo(0));
    expect((minX + maxX) / 2, closeTo(200, 2));
    expect((minY + maxY) / 2, closeTo(200, 2));
  });
}
