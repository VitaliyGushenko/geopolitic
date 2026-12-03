import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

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

  Future<Directory> _directory() async {
    String? files;
    try {
      files = await _channel.invokeMethod<String>('getFilesDir');
    } on PlatformException {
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
    final file = await _file(slot);
    final encoded = jsonEncode(sim.SaveCodec.encode(state));
    final bytes = GZipCodec().encode(utf8.encode(encoded));
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

  Future<void> autosave(sim.WorldState state) => save(autosaveSlot, state);

  Future<sim.WorldState?> load(int slot) async {
    final file = await _file(slot);
    if (!await file.exists()) return null;

    try {
      final bytes = await file.readAsBytes();
      final text = utf8.decode(GZipCodec().decode(bytes));
      final json = jsonDecode(text) as Map<String, dynamic>;
      return sim.SaveCodec.decode(json);
    } catch (_) {
      return null;
    }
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
}
