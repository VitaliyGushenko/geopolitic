/// Короткий код мира для повторного запуска и обмена seed.
class SeedCode {
  const SeedCode._();

  static const String _alphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  static String encode(int seed) {
    var value = seed & 0x7fffffff;
    if (value == 0) value = 1;
    final buffer = StringBuffer();
    while (value > 0) {
      buffer.write(_alphabet[value % _alphabet.length]);
      value ~/= _alphabet.length;
    }
    final text = buffer.toString().split('').reversed.join();
    return text.padLeft(6, '0');
  }

  static int? decode(String code) {
    final normalized = code.trim().toUpperCase().replaceAll(
      RegExp(r'[^0-9A-Z]'),
      '',
    );
    if (normalized.isEmpty || normalized.length > 8) return null;
    var value = 0;
    for (final rune in normalized.runes) {
      final index = _alphabet.indexOf(String.fromCharCode(rune));
      if (index < 0) return null;
      value = value * _alphabet.length + index;
      if (value > 0x7fffffff) return null;
    }
    return value == 0 ? null : value;
  }
}
