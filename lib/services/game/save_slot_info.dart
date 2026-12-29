/// Метаданные слота сохранения для стартовой страницы и списка загрузки.
///
/// Хранятся в лёгком sidecar-файле рядом с сейвом, чтобы не декодировать
/// всё состояние мира при каждом открытии стартовой страницы.
class SaveSlotInfo {
  const SaveSlotInfo({
    required this.slot,
    required this.countryName,
    required this.day,
    required this.date,
    required this.isAutosave,
    this.difficulty = '',
    this.scenario = '',
    this.challenge = '',
    this.savedAt,
  });

  final int slot;
  final String countryName;
  final int day;
  final DateTime date;
  final bool isAutosave;

  /// Код сложности (`easy` / `normal` / `hard`), если известен.
  final String difficulty;

  /// Код сценария мира (`standard`, `regionalCrisis`, ...).
  final String scenario;

  /// Код испытания (`none`, `smallPower`, ...).
  final String challenge;

  /// Когда слот был сохранён (для кнопки «Продолжить» и сортировки).
  final DateTime? savedAt;

  Map<String, dynamic> toJson() => {
    'slot': slot,
    'countryName': countryName,
    'day': day,
    'date': date.toIso8601String(),
    'isAutosave': isAutosave,
    'difficulty': difficulty,
    'scenario': scenario,
    'challenge': challenge,
    if (savedAt != null) 'savedAt': savedAt!.toIso8601String(),
  };

  factory SaveSlotInfo.fromJson(Map<String, dynamic> json, {int? slot}) {
    final resolvedSlot =
        slot ?? (json['slot'] as num?)?.toInt() ?? 0;
    return SaveSlotInfo(
      slot: resolvedSlot,
      countryName: json['countryName']?.toString() ?? '',
      day: (json['day'] as num?)?.toInt() ?? 0,
      date:
          DateTime.tryParse(json['date']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isAutosave:
          json['isAutosave'] == true ||
          resolvedSlot == 0,
      difficulty: json['difficulty']?.toString() ?? '',
      scenario: json['scenario']?.toString() ?? '',
      challenge: json['challenge']?.toString() ?? '',
      savedAt: DateTime.tryParse(json['savedAt']?.toString() ?? ''),
    );
  }
}
