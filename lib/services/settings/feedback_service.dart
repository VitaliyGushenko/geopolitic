import 'dart:async';

import 'package:flutter/services.dart';

import 'app_settings.dart';

/// Единая точка звуков и вибрации. Ошибки платформы намеренно игнорируются:
/// на эмуляторе или в тестах системные каналы могут быть недоступны.
class FeedbackService {
  const FeedbackService._();

  static void tap() {
    _sound(SystemSoundType.click);
    _vibrate(HapticFeedback.selectionClick);
  }

  static void success() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.lightImpact);
  }

  static void warning() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.heavyImpact);
  }

  static void war() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.heavyImpact);
  }

  static void newspaper() {
    _sound(SystemSoundType.click);
    _vibrate(HapticFeedback.lightImpact);
  }

  static void event() {
    _sound(SystemSoundType.click);
    _vibrate(HapticFeedback.selectionClick);
  }

  static void peace() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.mediumImpact);
  }

  static void victory() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.mediumImpact);
  }

  static void defeat() {
    _sound(SystemSoundType.alert);
    _vibrate(HapticFeedback.heavyImpact);
  }

  static void _sound(SystemSoundType type) {
    if (!AppSettings.instance.soundEnabled) return;
    unawaited(_guard(() => SystemSound.play(type)));
  }

  static void _vibrate(Future<void> Function() action) {
    if (!AppSettings.instance.vibrationEnabled) return;
    unawaited(_guard(action));
  }

  static Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Системный звук/вибрация не критичны для игры.
    }
  }
}
