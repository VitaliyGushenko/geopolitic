import 'dart:convert';
import 'dart:io';

import 'package:geopolitica_sim/geopolitica_sim.dart';

/// Перенос сохранения через текст: удобно для резервной копии и обмена.
class SaveTransfer {
  static const String _prefix = 'GEO1:';

  static String exportState(WorldState state) {
    final json = jsonEncode(SaveCodec.encode(state));
    final packed = gzip.encode(utf8.encode(json));
    return '$_prefix${base64Encode(packed)}';
  }

  static WorldState importState(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith(_prefix)) {
      throw const FormatException('Это не сохранение «Геополитики»');
    }
    final payload = trimmed.substring(_prefix.length);
    final packed = base64Decode(payload);
    final json = utf8.decode(gzip.decode(packed));
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Повреждённое сохранение');
    }
    return SaveCodec.decode(decoded);
  }
}
