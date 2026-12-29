import 'package:material_ui/material_ui.dart';

/// Палитра приложения. Цвета переключаются между светлой и тёмной темой;
/// все виджеты читают их через `AppColors`, поэтому тема не требует
/// переписывать каждый экран.
class AppColors {
  const AppColors._();

  static bool _dark = false;

  static bool get isDark => _dark;

  static Color background = const Color(0xFFF3F6FC);
  static Color surface = const Color(0xFFFFFFFF);
  static Color surfaceAlt = const Color(0xFFEAF0F9);
  static Color surfaceSoft = const Color(0xFFF7F9FE);
  static Color text = const Color(0xFF1C2638);
  static Color border = const Color(0xFFD5DDEA);
  static Color primary = const Color(0xFF3D5AFE);
  static Color positive = const Color(0xFF157347);
  static Color warning = const Color(0xFF8A5200);
  static Color danger = const Color(0xFFC0392B);
  static Color info = const Color(0xFF1B6CA8);
  static Color ocean = const Color(0xFFCFE6F7);
  static Color mapBorder = const Color(0xFF6C8195);
  static Color shadow = const Color(0x1A1C2638);

  static void setDark(bool value) {
    _dark = value;
    if (value) {
      background = const Color(0xFF0E1520);
      surface = const Color(0xFF182231);
      surfaceAlt = const Color(0xFF202C3E);
      surfaceSoft = const Color(0xFF121A26);
      text = const Color(0xFFE7EEF8);
      border = const Color(0xFF2D3B4F);
      primary = const Color(0xFF7C93FF);
      positive = const Color(0xFF4FD18B);
      warning = const Color(0xFFE0A43A);
      danger = const Color(0xFFE06C5E);
      info = const Color(0xFF6FB3E0);
      ocean = const Color(0xFF0B1C2B);
      mapBorder = const Color(0xFF7D93AA);
      shadow = const Color(0x66000000);
    } else {
      background = const Color(0xFFF3F6FC);
      surface = const Color(0xFFFFFFFF);
      surfaceAlt = const Color(0xFFEAF0F9);
      surfaceSoft = const Color(0xFFF7F9FE);
      text = const Color(0xFF1C2638);
      border = const Color(0xFFD5DDEA);
      primary = const Color(0xFF3D5AFE);
      positive = const Color(0xFF157347);
      warning = const Color(0xFF8A5200);
      danger = const Color(0xFFC0392B);
      info = const Color(0xFF1B6CA8);
      ocean = const Color(0xFFCFE6F7);
      mapBorder = const Color(0xFF6C8195);
      shadow = const Color(0x1A1C2638);
    }
  }
}
