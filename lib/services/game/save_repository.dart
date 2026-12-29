import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import 'save_slot_info.dart';

export 'save_slot_info.dart';

String _encodeWorldState(sim.WorldState state) =>
    jsonEncode(sim.SaveCodec.encode(state));

List<int> _gzipEncoded(String text) =>
    GZipCodec().encode(utf8.encode(text));

class SaveRepository {
  static const int autosaveSlot = 0;
  static const int manualSlots = 3;
  static const MethodChannel _channel = MethodChannel('geopolitica/updater');

  String? _lastError;
  Future<void> _writeChain = Future<void>.value();

  /// Все доступные слоты: автосейв и ручные.
  static List<int> get slots =>
      List<int>.generate(manualSlots + 1, (index) => index);

  /// Причина последней неудачной загрузки; null — ошибки не было.
  String? get lastError => _lastError;

  Future<Directory> _directory() async {
    String? files;
    try {
      files = await _channel.invokeMethod<String>('getFilesDir');
    } on PlatformException {
      files = null;
    } on MissingPluginException {
      files = null;
    }
    final base = files ?? Directory.systemTemp.path;
    final directory = Directory('$base${Platform.pathSeparator}saves');
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> _file(int slot) async {
    final directory = await _directory();
    final name = slot == autosaveSlot
        ? 'autosave.json.gz'
        : 'slot_$slot.json.gz';
    return File('${directory.path}${Platform.pathSeparator}$name');
  }

  Future<File> _metaFile(int slot) async {
    final directory = await _directory();
    final name = slot == autosaveSlot
        ? 'autosave.meta.json'
        : 'slot_$slot.meta.json';
    return File('${directory.path}${Platform.pathSeparator}$name');
  }

  Future<void> save(int slot, sim.WorldState state) async {
    // Сериализация в JSON быстрее, чем передача всего графа WorldState
    // в isolate. В isolate отправляем уже готовую строку и сжимаем там:
    // это убирает многомесячную задержку на больших мирах.
    final encoded = _encodeWorldState(state);
    final meta = _infoFromState(slot, state, DateTime.now());
    final bytes = await compute(_gzipEncoded, encoded);
    // Записи в один слот выполняются строго по очереди: иначе автосейв,
    // запущенный во время ручного сохранения, может перетереть `.tmp`.
    final task = _writeChain.then((_) async {
      await _writeBytes(slot, bytes);
      await _writeMeta(slot, meta);
    });
    _writeChain = task.catchError((_) {});
    return task;
  }

  Future<void> _writeBytes(int slot, List<int> bytes) async {
    final file = await _file(slot);
    final temp = File('${file.path}.$pid.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    if (await file.exists()) {
      await file.copy('${file.path}.bak');
    }
    await temp.rename(file.path);
  }

  Future<void> _writeMeta(int slot, SaveSlotInfo info) async {
    try {
      final file = await _metaFile(slot);
      final temp = File('${file.path}.$pid.tmp');
      await temp.writeAsString(jsonEncode(info.toJson()), flush: true);
      if (await file.exists()) {
        await file.copy('${file.path}.bak');
      }
      await temp.rename(file.path);
    } catch (_) {
      // Метаданные — ускорение и подсказки. Если их не удалось записать,
      // слот всё равно читается через fallback-декодирование сохранения.
    }
  }

  Future<void> delete(int slot) async {
    final file = await _file(slot);
    final meta = await _metaFile(slot);
    for (final path in [
      file.path,
      '${file.path}.bak',
      meta.path,
      '${meta.path}.bak',
    ]) {
      final target = File(path);
      if (await target.exists()) await target.delete();
    }
  }

  Future<void> autosave(sim.WorldState state) => save(autosaveSlot, state);

  Future<sim.WorldState?> load(int slot) async {
    _lastError = null;
    final file = await _file(slot);
    final candidates = [file, File('${file.path}.bak')];
    for (final candidate in candidates) {
      if (!await candidate.exists()) continue;
      try {
        final bytes = await candidate.readAsBytes();
        final text = utf8.decode(GZipCodec().decode(bytes));
        final json = jsonDecode(text) as Map<String, dynamic>;
        final state = sim.SaveCodec.decode(json);
        if (!identical(candidate, file)) {
          _lastError = 'Основной сейв повреждён, загружена резервная копия.';
        }
        return state;
      } catch (error) {
        _lastError = 'Не удалось прочитать сохранение: $error';
        // Если основной файл повреждён, пробуем предыдущую копию.
      }
    }
    return null;
  }

  Future<sim.WorldState?> loadAutosave() => load(autosaveSlot);

  Future<bool> hasAutosave() async => (await _file(autosaveSlot)).exists();

  SaveSlotInfo _infoFromState(
    int slot,
    sim.WorldState state,
    DateTime? savedAt,
  ) {
    return SaveSlotInfo(
      slot: slot,
      countryName: state.player.name,
      day: state.day,
      date: state.date,
      isAutosave: slot == autosaveSlot,
      difficulty: state.aiDifficulty.code,
      scenario: state.scenarioCode,
      challenge: state.challenge.code,
      savedAt: savedAt,
    );
  }

  Future<SaveSlotInfo?> _readMeta(int slot) async {
    try {
      final file = await _metaFile(slot);
      if (!await file.exists()) return null;
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, dynamic>) return null;
      return SaveSlotInfo.fromJson(json, slot: slot);
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> _modifiedTime(int slot) async {
    try {
      final file = await _file(slot);
      if (await file.exists()) return (await file.stat()).modified;
      final backup = File('${file.path}.bak');
      if (await backup.exists()) return (await backup.stat()).modified;
    } catch (_) {
      // Время модификации — только подсказка для сортировки.
    }
    return null;
  }

  Future<SaveSlotInfo?> info(int slot) async {
    final file = await _file(slot);
    final backup = File('${file.path}.bak');
    final exists = await file.exists() || await backup.exists();
    if (exists) {
      final meta = await _readMeta(slot);
      if (meta != null) return meta;
    }
    // Старый сейв без метаданных (или тестовый репозиторий в памяти):
    // декодируем состояние и для настоящего файла сохраняем метаданные.
    final state = await load(slot);
    if (state == null) return null;
    final savedAt = exists ? await _modifiedTime(slot) : null;
    final info = _infoFromState(slot, state, savedAt);
    if (exists) await _writeMeta(slot, info);
    return info;
  }

  /// Информация по всем слотам для главного экрана.
  Future<List<SaveSlotInfo?>> listInfos() async {
    final result = <SaveSlotInfo?>[];
    for (final slot in slots) {
      result.add(await info(slot));
    }
    return result;
  }

  /// Самый свежий слот для кнопки «Продолжить».
  ///
  /// Старые сейвы без `savedAt` получают время модификации файла; если
  /// и его нет, приоритет остаётся у первого найденного слота (автосейв).
  Future<int?> latestSlot() async {
    int? bestSlot;
    DateTime? bestTime;
    for (final slot in slots) {
      final item = await info(slot);
      if (item == null) continue;
      final time = item.savedAt;
      if (bestSlot == null) {
        bestSlot = slot;
        bestTime = time;
        continue;
      }
      if (time != null && (bestTime == null || time.isAfter(bestTime))) {
        bestSlot = slot;
        bestTime = time;
      }
    }
    return bestSlot;
  }
}
