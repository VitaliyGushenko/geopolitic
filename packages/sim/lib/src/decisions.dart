class DecisionFactor {
  const DecisionFactor(this.label, this.weight);

  final String label;
  final int weight;

  bool get positive => weight > 0;
  bool get negative => weight < 0;
}

class DiplomaticDecision {
  const DiplomaticDecision({
    required this.accepted,
    required this.score,
    required this.threshold,
    required this.factors,
  });

  final bool accepted;
  final int score;
  final int threshold;
  final List<DecisionFactor> factors;

  int get margin => score - threshold;

  /// Оценка для интерфейса. Это не бросок кубика: решение принимается
  /// по итоговому баллу, а число показывает, насколько оно близко к порогу.
  int get confidence {
    final raw = ((score - threshold + 20) / 40 * 100).round();
    return raw.clamp(5, 95);
  }

  List<DecisionFactor> get positiveFactors =>
      factors.where((factor) => factor.weight > 0).toList(growable: false);

  List<DecisionFactor> get negativeFactors =>
      factors.where((factor) => factor.weight < 0).toList(growable: false);
}
