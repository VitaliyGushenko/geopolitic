/// Детерминированный RNG без сохраняемого состояния.
///
/// Одинаковый seed, день и ключ всегда дают одно и то же число.
/// Этого достаточно для воспроизводимых событий, ИИ и боёв.
int mixSeed(int seed, int day, String key) {
  var hash = 0x811c9dc5 ^ (seed & 0x7fffffff);
  hash = (hash * 0x01000193) ^ (day & 0x7fffffff);
  for (final code in key.codeUnits) {
    hash = (hash * 0x01000193) ^ code;
  }
  hash ^= hash >> 16;
  hash = (hash * 0x85ebca6b) & 0x7fffffff;
  hash ^= hash >> 13;
  return hash;
}

double random01(int seed, int day, String key) {
  return mixSeed(seed, day, key) / 0x7fffffff;
}

int randomInt(int seed, int day, String key, int min, int max) {
  if (max <= min) return min;
  return min + (mixSeed(seed, day, key) % (max - min + 1));
}
