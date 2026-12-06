import 'package:flutter/foundation.dart';

/// Глобальные настройки отображения.
///
/// Пока хранятся в памяти: этого достаточно, чтобы проверить режимы
/// доступности без добавления платформенных зависимостей.
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  bool _colorblind = false;
  bool _reduceMotion = false;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  bool get colorblind => _colorblind;
  bool get reduceMotion => _reduceMotion;
  bool get soundEnabled => _soundEnabled;
  bool get vibrationEnabled => _vibrationEnabled;

  set colorblind(bool value) {
    if (_colorblind == value) return;
    _colorblind = value;
    notifyListeners();
  }

  set reduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    notifyListeners();
  }

  set soundEnabled(bool value) {
    if (_soundEnabled == value) return;
    _soundEnabled = value;
    notifyListeners();
  }

  set vibrationEnabled(bool value) {
    if (_vibrationEnabled == value) return;
    _vibrationEnabled = value;
    notifyListeners();
  }
}
