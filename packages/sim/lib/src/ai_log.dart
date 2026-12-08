import 'models.dart';

/// Сколько записей журнала храним на весь мир.
const int maxAiDecisionJournal = 2000;

/// Сколько последних решений храним в карточке страны.
const int maxRecentDecisionsPerCountry = 20;

/// Добавляет запись в журнал решений ИИ.
///
/// Функция живёт отдельно от `ai.dart`, чтобы её могли использовать союзы,
/// политика и другие подсистемы без циклических импортов.
///
/// Стратегические записи не вытесняются бытовыми: журнал сначала сохраняет
/// войны, мир, союзы и санкции, а уже потом добирает остальные записи.
WorldState recordAiDecision(
  WorldState state, {
  required String countryId,
  required String action,
  required String summary,
  String targetId = '',
  List<AiDecisionFactor> factors = const [],
  DecisionImportance? importance,
}) {
  final record = AiDecisionRecord(
    day: state.day,
    countryId: countryId,
    action: action,
    targetId: targetId,
    summary: summary,
    factors: factors,
    importance: importance ?? _importanceForAction(action),
  );
  final country = state.countries[countryId];
  final countries = country == null
      ? state.countries
      : {
          ...state.countries,
          countryId: country.copyWith(
            recentDecisions: _keepRecent([
              record,
              ...country.recentDecisions,
            ], maxRecentDecisionsPerCountry),
          ),
        };
  return state.copyWith(
    countries: countries,
    aiDecisions: _keepJournal([record, ...state.aiDecisions]),
  );
}

DecisionImportance _importanceForAction(String action) {
  return switch (action) {
    'war' ||
    'peace' ||
    'alliance' ||
    'treaty' ||
    'sanction' ||
    'embargo' ||
    'condemn' ||
    'buildup' ||
    'intel' ||
    'institution' ||
    'ultimatum' ||
    'coalition' ||
    'mediation' ||
    'ceasefire' => DecisionImportance.strategic,
    'fortification' || 'aid' || 'economy' => DecisionImportance.routine,
    _ => DecisionImportance.normal,
  };
}

/// Оставляет стратегические записи и добирает свежие обычные до лимита.
List<AiDecisionRecord> _keepJournal(List<AiDecisionRecord> records) {
  if (records.length <= maxAiDecisionJournal) return records;
  final strategic = <AiDecisionRecord>[];
  final rest = <AiDecisionRecord>[];
  for (final record in records) {
    if (record.isStrategic) {
      strategic.add(record);
    } else {
      rest.add(record);
    }
  }
  if (strategic.length >= maxAiDecisionJournal) {
    return strategic.take(maxAiDecisionJournal).toList(growable: false);
  }
  final room = maxAiDecisionJournal - strategic.length;
  return [...strategic, ...rest.take(room)].toList(growable: false);
}

/// В карточке страны тоже держим стратегию отдельно от быта.
List<AiDecisionRecord> _keepRecent(List<AiDecisionRecord> records, int limit) {
  if (records.length <= limit) return records;
  final strategic = <AiDecisionRecord>[];
  final rest = <AiDecisionRecord>[];
  for (final record in records) {
    if (record.isStrategic) {
      strategic.add(record);
    } else {
      rest.add(record);
    }
  }
  if (strategic.length >= limit) {
    return strategic.take(limit).toList(growable: false);
  }
  final room = limit - strategic.length;
  return [...strategic, ...rest.take(room)].toList(growable: false);
}
