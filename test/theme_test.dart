import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';

void main() {
  test('тёмная тема переключает палитру и возвращает светлую', () {
    AppColors.setDark(true);
    expect(AppColors.isDark, isTrue);
    expect(AppColors.background, const Color(0xFF0E1520));
    expect(AppColors.text, const Color(0xFFE7EEF8));

    AppColors.setDark(false);
    expect(AppColors.isDark, isFalse);
    expect(AppColors.background, const Color(0xFFF3F6FC));
    expect(AppColors.text, const Color(0xFF1C2638));
  });
}
