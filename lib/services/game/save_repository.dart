import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

String _encodeWorldState(sim.WorldState state) =>
    jsonEncode(sim.SaveCodec.encode(state));

List<int> _gzipEncoded(String text) =>
    GZipCodec().encode(utf8.encode(text));

class SaveSlotInfo {
  const SaveSlotInfo({
    required this.slot,
    required this.countryName,
    required this.day,
    required this.date,
    required this.isAutosave,
  });

  final int slot;
  final String countryName;
  final int day;
  final DateTime date;
  final bool isAutosave;
}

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

  Future<void> save(int slot, sim.WorldState state) async {
    // Сериализация в JSON быстрее, чем передача всего графа WorldState
    // в isolate. В isolate отправляем уже готовую строку и сжимаем там:
    // это убирает многомесячную задержку на больших мирах.
    final encoded = _encodeWorldState(state);
    final bytes = await compute(_gzipEncoded, encoded);
    // Записи в один слот выполняются строго по очереди: иначе автосейв,
    // запущенный во время ручного сохранения, может перетереть `.tmp`.
    final task = _writeChain.then((_) => _writeBytes(slot, bytes));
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

  Future<void> delete(int slot) async {
    final file = await _file(slot);
    for (final path in [file.path, '${file.path}.bak']) {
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

  Future<SaveSlotInfo?> info(int slot) async {
    final state = await load(slot);
    if (state == null) return null;
    return SaveSlotInfo(
      slot: slot,
      countryName: state.player.name,
      day: state.day,
      date: state.date,
      isAutosave: slot == autosaveSlot,
    );
  }

  /// Информация по всем слотам для главного экрана.
  Future<List<SaveSlotInfo?>> listInfos() async {
    final result = <SaveSlotInfo?>[];
    for (final slot in slots) {
      result.add(await info(slot));
    }
    return result;
  }
}
