import 'alliances.dart';
import 'economy.dart';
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
    if (version < 1 || version > currentSchemaVersion) {
      throw SaveFormatException(
        'Несовместимая версия сохранения: $version, ожидается $currentSchemaVersion',
      );
    }

    var state = WorldState.fromJson(json);
    if (version < currentSchemaVersion) {
      if (version < 12) {
        state = migrateLegacyTreaties(state);
      }
      // Старые схемы дополняются пустыми списками новых сущностей.
      state = state.copyWith(schemaVersion: currentSchemaVersion);
    }
    if (state.playerCountryId.isEmpty ||
        !state.countries.containsKey(state.playerCountryId)) {
      throw const SaveFormatException('В сохранении нет страны игрока');
    }
    // В старых сейвах регионы росли отдельно от страны. При загрузке
    // восстанавливаем согласованность, не меняя итоговый ВВП страны.
    return reconcileRegionalEconomy(state);
  }
}
