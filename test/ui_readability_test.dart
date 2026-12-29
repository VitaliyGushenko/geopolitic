import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/common/app_colors.dart';
import 'package:material_ui/material_ui.dart';

double _channel(double value) {
  final normalized = value / 255;
  return normalized <= 0.03928
      ? normalized / 12.92
      : math.pow((normalized + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(Color color) =>
    0.2126 * _channel(color.r * 255) +
    0.7152 * _channel(color.g * 255) +
    0.0722 * _channel(color.b * 255);

double _contrast(Color a, Color b) {
  final first = _luminance(a);
  final second = _luminance(b);
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

void _expectAa(Color fg, Color bg, String label) {
  final ratio = _contrast(fg, bg);
  expect(
    ratio,
    greaterThanOrEqualTo(4.5),
    reason: '$label: контраст ${ratio.toStringAsFixed(2)}:1 ниже AA',
  );
}

void main() {
  test('в интерфейсе нет fontSize 8–10', () {
    final pattern = RegExp(r'fontSize:\s*(8|9|10)(?!\d)');
    final violations = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var index = 0; index < lines.length; index += 1) {
        if (pattern.hasMatch(lines[index])) {
          violations.add('${entity.path}:${index + 1}: ${lines[index].trim()}');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('основные цвета проходят контраст AA в светлой теме', () {
    AppColors.setDark(false);
    _expectAa(AppColors.text, AppColors.surface, 'text/surface');
    _expectAa(AppColors.text, AppColors.surfaceAlt, 'text/surfaceAlt');
    _expectAa(AppColors.text, AppColors.background, 'text/background');
    _expectAa(AppColors.primary, AppColors.surface, 'primary/surface');
    _expectAa(AppColors.primary, AppColors.background, 'primary/background');
    _expectAa(AppColors.positive, AppColors.surface, 'positive/surface');
    _expectAa(AppColors.warning, AppColors.surface, 'warning/surface');
    _expectAa(AppColors.danger, AppColors.surface, 'danger/surface');
  });

  test('основные цвета проходят контраст AA в тёмной теме', () {
    AppColors.setDark(true);
    _expectAa(AppColors.text, AppColors.surface, 'text/surface');
    _expectAa(AppColors.text, AppColors.surfaceAlt, 'text/surfaceAlt');
    _expectAa(AppColors.text, AppColors.background, 'text/background');
    _expectAa(AppColors.primary, AppColors.surface, 'primary/surface');
    _expectAa(AppColors.primary, AppColors.background, 'primary/background');
    _expectAa(AppColors.positive, AppColors.surface, 'positive/surface');
    _expectAa(AppColors.warning, AppColors.surface, 'warning/surface');
    _expectAa(AppColors.danger, AppColors.surface, 'danger/surface');
  });

  test('вторичный текст с alpha 0.72 проходит контраст AA', () {
    Color blended(Color fg, Color bg, double alpha) =>
        Color.alphaBlend(fg.withValues(alpha: alpha), bg);
    for (final dark in [false, true]) {
      AppColors.setDark(dark);
      final label = dark ? 'тёмная' : 'светлая';
      _expectAa(
        blended(AppColors.text, AppColors.surface, 0.72),
        AppColors.surface,
        '$label: muted/surface',
      );
      _expectAa(
        blended(AppColors.text, AppColors.background, 0.72),
        AppColors.background,
        '$label: muted/background',
      );
      _expectAa(
        blended(AppColors.primary, AppColors.surface, 0.72),
        AppColors.surface,
        '$label: primary muted/surface',
      );
    }
    AppColors.setDark(false);
  });
}
