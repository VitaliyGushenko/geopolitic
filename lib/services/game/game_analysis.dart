import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

/// Куда ведёт рекомендация советника.
enum AdvisorAction {
  inbox,
  budget,
  diplomacy,
  war,
  politics,
  resources,
  finishGame,
}

/// Связь новости со страной или войной.
class NewsLink {
  const NewsLink({this.countryId, this.warId, required this.label});

  final String? countryId;
  final String? warId;
  final String label;
}

/// Ожидаемая реакция фракции на изменение бюджета.
class FactionReaction {
  const FactionReaction({
    required this.name,
    required this.before,
    required this.after,
  });

  final String name;
  final double before;
  final double after;

  double get delta => after - before;
}

/// Одна рекомендация советника на карте.
class AdvisorHint {
  const AdvisorHint({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.action,
  });

  final String title;
  final String body;
  final String actionLabel;
  final AdvisorAction action;
}

/// Приоритет входящего сообщения. Чем выше, тем раньше оно показывается.
enum InboxPriority { critical, high, normal, low }

/// Тип входящего сообщения: определяет иконку и раздел игры.
enum InboxKind {
  gameEnd,
  peace,
  note,
  event,
  newspaper,
  crisis,
  election,
  war,
  alliance,
  negotiation,
  initiative,
  coalition,
  unrest,
  economy,
  onboarding,
}

/// Одна запись инбокса: требует решения, внимания или просто информирует.
class InboxItem {
  const InboxItem({
    required this.id,
    required this.kind,
    required this.priority,
    required this.title,
    required this.body,
    this.actionLabel = '',
  });

  final String id;
  final InboxKind kind;
  final InboxPriority priority;
  final String title;
  final String body;
  final String actionLabel;

  bool get requiresAction =>
      priority == InboxPriority.critical || priority == InboxPriority.high;
}

/// Горизонт бюджетного прогноза.
class BudgetForecast {
  const BudgetForecast({
    required this.years,
    required this.gdp,
    required this.debt,
    required this.treasury,
    required this.debtRatio,
    required this.balance,
  });

  final int years;
  final double gdp;
  final double debt;
  final double treasury;
  final double debtRatio;
  final double balance;
}

/// Маржинальный эффект изменения одного бюджетного параметра.
class BudgetImpact {
  const BudgetImpact({
    required this.revenueDelta,
    required this.spendingDelta,
    required this.balanceDelta,
    required this.growthDelta,
  });

  final double revenueDelta;
  final double spendingDelta;
  final double balanceDelta;
  final double growthDelta;

  bool get isNeutral =>
      revenueDelta.abs() < 1e-9 &&
      spendingDelta.abs() < 1e-9 &&
      balanceDelta.abs() < 1e-9 &&
      growthDelta.abs() < 1e-9;
}

/// Приблизительный бюджетный прогноз без учёта случайных событий.
///
/// Использует тот же детерминированный дневной расчёт, что и `preview`,
/// поэтому цифры совпадают с ближайшим ходом, а не с отдельной формулой.
List<BudgetForecast> forecastBudget(
  sim.CountryState country,
  sim.EconomyConfig config, {
  int upToYears = 5,
  double growthBonus = 0,
  double techBonus = 0,
  double stabilityBonus = 0,
  double extraRevenue = 0,
  double extraSpending = 0,
  double armyShareCap = sim.peacetimeArmyShare,
  int startDay = 0,
}) {
  var candidate = country;
  final result = <BudgetForecast>[];
  for (var year = 1; year <= upToYears; year += 1) {
    final summary = sim.previewCountryDay(
      candidate,
      config,
      day: startDay,
      growthBonus: growthBonus,
      techBonus: techBonus,
      stabilityBonus: stabilityBonus,
      extraRevenue: extraRevenue,
      extraSpending: extraSpending,
      armyShareCap: armyShareCap,
    );

    // Годовой шаг вместо 365 дневных вызовов: прогноз нужен для интерфейса,
    // а не для точного повторения симуляции. Это убирает лаг слайдеров.
    final annualBalance = summary.balance * 365;
    var treasury = candidate.treasury;
    var debt = candidate.debt;
    if (annualBalance >= 0) {
      final repay = math.min(annualBalance * 0.5, debt);
      debt -= repay;
      treasury += annualBalance - repay;
    } else {
      final deficit = -annualBalance;
      final fromTreasury = math.min(deficit, treasury);
      treasury -= fromTreasury;
      debt += deficit - fromTreasury;
    }
    final gdp = candidate.gdp * (1 + summary.growthAnnual);
    candidate = candidate.copyWith(
      gdp: math.max(0, gdp),
      treasury: math.max(0, treasury),
      debt: math.max(0, debt),
    );

    result.add(
      BudgetForecast(
        years: year,
        gdp: candidate.gdp,
        debt: candidate.debt,
        treasury: candidate.treasury,
        debtRatio: candidate.gdp <= 0 ? 0 : candidate.debt / candidate.gdp,
        balance: summary.balance,
      ),
    );
  }
  return result;
}

/// Разница между текущим днём и днём с изменённым параметром.
BudgetImpact budgetImpact(sim.DaySummary base, sim.DaySummary changed) {
  return BudgetImpact(
    revenueDelta: changed.revenue - base.revenue,
    spendingDelta: changed.spending - base.spending,
    balanceDelta: changed.balance - base.balance,
    growthDelta: changed.growthAnnual - base.growthAnnual,
  );
}
