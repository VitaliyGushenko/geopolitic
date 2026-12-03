import 'models.dart';

class SaveFormatException implements Exception {
  const SaveFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SaveCodec {
  static const int currentSchemaVersion = currentSaveSchemaVersion;

  static Map<String, dynamic> encode(WorldState state) => state.toJson();

  static WorldState decode(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version != currentSchemaVersion) {
      throw SaveFormatException(
        'Несовместимая версия сохранения: $version, ожидается $currentSchemaVersion',
      );
    }

    final state = WorldState.fromJson(json);
    if (state.playerCountryId.isEmpty ||
        !state.countries.containsKey(state.playerCountryId)) {
      throw const SaveFormatException('В сохранении нет страны игрока');
    }
    return state;
  }
}
