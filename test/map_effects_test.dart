import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/map/map_data.dart';
import 'package:geopolitica/features/map/map_effects_painter.dart';
import 'package:geopolitica/features/map/map_painter.dart';
import 'package:geopolitica/services/settings/app_settings.dart';
import 'package:geopolitica/services/settings/feedback_service.dart';
import 'package:material_ui/material_ui.dart';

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
        'label': [0.25, 0.25],
        'regions': 1,
        'rings': [],
        'bbox': [0, 0, 0.5, 0.5],
        'centroid': [0.25, 0.25],
      },
      'BBB': {
        'nameRu': 'Соседия',
        'nameEn': 'Neighbor',
        'continent': 'Test',
        'population': 5000000,
        'gdp': 30000,
        'sovereign': true,
        'label': [0.75, 0.75],
        'regions': 1,
        'rings': [],
        'bbox': [0.5, 0.5, 1, 1],
        'centroid': [0.75, 0.75],
      },
    },
    'regions': [
      {
        'id': 'AAA-1',
        'country': 'AAA',
        'name': 'Север',
        'rings': [
          [0, 0, 0.5, 0, 0.5, 0.5, 0, 0.5, 0, 0],
        ],
        'bbox': [0, 0, 0.5, 0.5],
        'centroid': [0.25, 0.25],
        'neighbors': [1],
      },
      {
        'id': 'BBB-1',
        'country': 'BBB',
        'name': 'Юг',
        'rings': [
          [0.5, 0.5, 1, 0.5, 1, 1, 0.5, 1, 0.5, 0.5],
        ],
        'bbox': [0.5, 0.5, 1, 1],
        'centroid': [0.75, 0.75],
        'neighbors': [0],
      },
    ],
  });
}

void main() {
  testWidgets('анимированная стрелка и смена владельца рисуются без ошибок', (
    tester,
  ) async {
    final map = testMap();
    final colors = MapColors(map.colorIndex);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 300,
            child: Stack(
              children: [
                CustomPaint(
                  size: const Size(300, 300),
                  painter: WarArrowPainter(
                    data: map,
                    sourceRegionId: 'AAA-1',
                    targetRegionId: 'BBB-1',
                    color: Colors.red,
                    cameraScale: 0.5,
                    phase: 0.4,
                    animated: true,
                  ),
                ),
                CustomPaint(
                  size: const Size(300, 300),
                  painter: TerritoryChangePainter(
                    data: map,
                    changedOwners: const {'AAA-1': 'BBB'},
                    colors: colors,
                    progress: 0.4,
                    cameraScale: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('звук и вибрация не роняют приложение при любых настройках', (
    tester,
  ) async {
    AppSettings.instance.soundEnabled = false;
    AppSettings.instance.vibrationEnabled = false;
    FeedbackService.tap();
    FeedbackService.success();
    FeedbackService.war();

    AppSettings.instance.soundEnabled = true;
    AppSettings.instance.vibrationEnabled = true;
    FeedbackService.tap();
    FeedbackService.success();

    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
