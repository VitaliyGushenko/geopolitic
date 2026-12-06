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
  return state.copyWith(
    aiDecisions: [record, ...state.aiDecisions].take(300).toList(growable: false),
  );
}
