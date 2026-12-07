import 'models.dart';

/// Добавляет запись в журнал решений ИИ.
///
/// Функция живёт отдельно от `ai.dart`, чтобы её могли использовать союзы,
/// политика и другие подсистемы без циклических импортов.
WorldState recordAiDecision(
  WorldState state, {
  required String countryId,
  required String action,
  required String summary,
  String targetId = '',
  List<AiDecisionFactor> factors = const [],
}) {
  final record = AiDecisionRecord(
    day: state.day,
    countryId: countryId,
    action: action,
    targetId: targetId,
    summary: summary,
    factors: factors,
  );
  final country = state.countries[countryId];
  final countries = country == null
      ? state.countries
      : {
          ...state.countries,
          countryId: country.copyWith(
            recentDecisions: [
              record,
              ...country.recentDecisions,
            ].take(10).toList(growable: false),
          ),
        };
  return state.copyWith(
    countries: countries,
    aiDecisions: [record, ...state.aiDecisions].take(1200).toList(
      growable: false,
    ),
  );
}
