import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../localization/app_strings.dart';

/// Глобальные настройки отображения.
///
/// Настройки сохраняются в приватном каталоге приложения, чтобы доступность
/// и звук не сбрасывались после перезапуска.
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();
  static const MethodChannel _channel = MethodChannel('geopolitica/updater');
  static const String _fileName = 'settings.json';

  bool _colorblind = false;
  bool _reduceMotion = false;
  bool _darkTheme = false;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  double _textScale = 1.0;
  AppLanguage _language = AppLanguage.ru;
  Future<void> _writeChain = Future<void>.value();

  bool get colorblind => _colorblind;
  AppLanguage get language => _language;

  set language(AppLanguage value) {
    if (_language == value) return;
    _language = value;
    AppStrings.language = value;
    notifyListeners();
    _persist();
  }
  bool get reduceMotion => _reduceMotion;
  bool get darkTheme => _darkTheme;
  bool get soundEnabled => _soundEnabled;
  bool get vibrationEnabled => _vibrationEnabled;
  double get textScale => _textScale;

  set textScale(double value) {
    final clamped = value.clamp(1.0, 2.0);
    if ((_textScale - clamped).abs() < 0.001) return;
    _textScale = clamped;
    notifyListeners();
    _persist();
  }

  set colorblind(bool value) {
    if (_colorblind == value) return;
    _colorblind = value;
    notifyListeners();
    _persist();
  }

  set reduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    notifyListeners();
    _persist();
  }

  set darkTheme(bool value) {
    if (_darkTheme == value) return;
    _darkTheme = value;
    notifyListeners();
    _persist();
  }

  set soundEnabled(bool value) {
    if (_soundEnabled == value) return;
    _soundEnabled = value;
    notifyListeners();
    _persist();
  }

  set vibrationEnabled(bool value) {
    if (_vibrationEnabled == value) return;
    _vibrationEnabled = value;
    notifyListeners();
    _persist();
  }

  Future<void> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, dynamic>) return;
      _colorblind = json['colorblind'] == true;
      _reduceMotion = json['reduceMotion'] == true;
      _darkTheme = json['darkTheme'] == true;
      _soundEnabled = json['soundEnabled'] != false;
      _vibrationEnabled = json['vibrationEnabled'] != false;
      _textScale =
          (json['textScale'] as num?)?.toDouble().clamp(1.0, 2.0) ?? 1.0;
      _language = json['language'] == 'en'
          ? AppLanguage.en
          : AppLanguage.ru;
      AppStrings.language = _language;
      notifyListeners();
    } catch (_) {
      // Повреждённые настройки не должны мешать запуску игры.
    }
  }

  void _persist() {
    final snapshot = {
      'colorblind': _colorblind,
      'reduceMotion': _reduceMotion,
      'darkTheme': _darkTheme,
      'soundEnabled': _soundEnabled,
      'vibrationEnabled': _vibrationEnabled,
      'textScale': _textScale,
      'language': _language.code,
    };
    _writeChain = _writeChain.then((_) async {
      try {
        final file = await _file();
        await file.writeAsString(jsonEncode(snapshot), flush: true);
      } catch (_) {
        // Настройки не критичны для игры.
      }
    });
  }

  Future<File> _file() async {
    String? files;
    try {
      files = await _channel.invokeMethod<String>('getFilesDir');
    } on PlatformException {
      files = null;
    }
    final base = files ?? Directory.systemTemp.path;
    final directory = Directory('$base${Platform.pathSeparator}settings');
    await directory.create(recursive: true);
    return File('${directory.path}${Platform.pathSeparator}$_fileName');
  }
}
