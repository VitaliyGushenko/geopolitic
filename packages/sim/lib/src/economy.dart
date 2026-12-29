import 'dart:math' as math;

import 'army_orders.dart';
import 'models.dart';
import 'politics.dart';

/// Одна строка экономического отчёта: доход, расход или движение казны.
class EconomyLine {
  const EconomyLine(this.code, this.label, this.amount);

  /// Стабильный машинный код статьи (не зависит от языка интерфейса).
  final String code;

  /// Готовая подпись для интерфейса и новостей.
  final String label;

  /// Сумма в млрд. Для доходов и расходов — положительная; для движений
  /// казны после расчёта дня — со знаком.
  final double amount;

  Map<String, dynamic> toJson() => {
    'code': code,
    'label': label,
    'amount': amount,
  };

  factory EconomyLine.fromJson(Map<String, dynamic> json) {
    return EconomyLine(
      json['code']?.toString() ?? '',
      json['label']?.toString() ?? '',
      (json['amount'] as num?)?.toDouble() ?? 0,
    );
  }
}

List<EconomyLine> _readLines(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map<String, dynamic>) EconomyLine.fromJson(item),
  ];
}

class DaySummary {
  const DaySummary({
    required this.day,
    required this.countryId,
    required this.revenue,
    required this.spending,
    required this.interest,
    required this.balance,
    required this.gdp,
    required this.growthAnnual,
    required this.stability,
    required this.debt,
    required this.treasury,
    required this.debtRatio,
    required this.gdpPerCapita,
    this.armyRecruited = 0,
    this.revenueLines = const [],
    this.spendingLines = const [],
    this.postDayLines = const [],
    this.debtRepaid = 0,
    this.debtAdded = 0,
    this.debtRestructured = 0,
    this.treasuryBeforeEconomy = 0,
    this.treasuryAfterEconomy = 0,
    this.treasuryOpening = 0,
    this.treasuryClosing = 0,
    this.debtOpening = 0,
    this.debtClosing = 0,
    this.hasReconciliation = false,
  });

  final int day;
  final String countryId;
  final double revenue;
  final double spending;
  final double interest;

  /// Операционный баланс: доходы − расходы − проценты. Ещё не движение
  /// казны: половина профицита уходит на погашение долга, а события,
  /// войны и политика могут списать средства уже после расчёта.
  final double balance;
  final double gdp;
  final double growthAnnual;
  final double stability;
  final double debt;
  final double treasury;
  final double debtRatio;
  final double gdpPerCapita;
  final double armyRecruited;

  /// Расшифровка доходов. Сумма строк равна [revenue].
  final List<EconomyLine> revenueLines;

  /// Расшифровка расходов. Сумма строк равна [spending] + [interest].
  final List<EconomyLine> spendingLines;

  /// Движения казны после основного расчёта дня: пленные, приказы армии,
  /// войны, ИИ-дипломатия, внутренняя политика, события и т. п.
  final List<EconomyLine> postDayLines;

  /// Сколько профицита ушло на погашение долга.
  final double debtRepaid;

  /// Сколько дефицита пришлось добавить в долг (казна уже пуста).
  final double debtAdded;

  /// Сколько долга списано в результате реструктуризации.
  final double debtRestructured;

  /// Казна непосредственно до и после `applyCountryDay`.
  final double treasuryBeforeEconomy;
  final double treasuryAfterEconomy;

  /// Казна на начало и конец полного дня (события, войны и политика учтены).
  final double treasuryOpening;
  final double treasuryClosing;

  final double debtOpening;
  final double debtClosing;

  /// true, если отчёт содержит сверку казны (а не только прогноз).
  final bool hasReconciliation;

  /// Фактическое изменение казны за день.
  double get treasuryChange => treasuryClosing - treasuryOpening;

  /// Изменение казны только от налогово-бюджетного расчёта.
  double get treasuryChangeFromEconomy =>
      treasuryAfterEconomy - treasuryBeforeEconomy;

  /// Итоговые расходы с процентами.
  double get totalSpending => spending + interest;

  DaySummary copyWith({
    int? day,
    String? countryId,
    double? revenue,
    double? spending,
    double? interest,
    double? balance,
    double? gdp,
    double? growthAnnual,
    double? stability,
    double? debt,
    double? treasury,
    double? debtRatio,
    double? gdpPerCapita,
    double? armyRecruited,
    List<EconomyLine>? revenueLines,
    List<EconomyLine>? spendingLines,
    List<EconomyLine>? postDayLines,
    double? debtRepaid,
    double? debtAdded,
    double? debtRestructured,
    double? treasuryBeforeEconomy,
    double? treasuryAfterEconomy,
    double? treasuryOpening,
    double? treasuryClosing,
    double? debtOpening,
    double? debtClosing,
    bool? hasReconciliation,
  }) {
    return DaySummary(
      day: day ?? this.day,
      countryId: countryId ?? this.countryId,
      revenue: revenue ?? this.revenue,
      spending: spending ?? this.spending,
      interest: interest ?? this.interest,
      balance: balance ?? this.balance,
      gdp: gdp ?? this.gdp,
      growthAnnual: growthAnnual ?? this.growthAnnual,
      stability: stability ?? this.stability,
      debt: debt ?? this.debt,
      treasury: treasury ?? this.treasury,
      debtRatio: debtRatio ?? this.debtRatio,
      gdpPerCapita: gdpPerCapita ?? this.gdpPerCapita,
      armyRecruited: armyRecruited ?? this.armyRecruited,
      revenueLines: revenueLines ?? this.revenueLines,
      spendingLines: spendingLines ?? this.spendingLines,
      postDayLines: postDayLines ?? this.postDayLines,
      debtRepaid: debtRepaid ?? this.debtRepaid,
      debtAdded: debtAdded ?? this.debtAdded,
      debtRestructured: debtRestructured ?? this.debtRestructured,
      treasuryBeforeEconomy:
          treasuryBeforeEconomy ?? this.treasuryBeforeEconomy,
      treasuryAfterEconomy: treasuryAfterEconomy ?? this.treasuryAfterEconomy,
      treasuryOpening: treasuryOpening ?? this.treasuryOpening,
      treasuryClosing: treasuryClosing ?? this.treasuryClosing,
      debtOpening: debtOpening ?? this.debtOpening,
      debtClosing: debtClosing ?? this.debtClosing,
      hasReconciliation: hasReconciliation ?? this.hasReconciliation,
    );
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'countryId': countryId,
    'revenue': revenue,
    'spending': spending,
    'interest': interest,
    'balance': balance,
    'gdp': gdp,
    'growthAnnual': growthAnnual,
    'stability': stability,
    'debt': debt,
    'treasury': treasury,
    'debtRatio': debtRatio,
    'gdpPerCapita': gdpPerCapita,
    'armyRecruited': armyRecruited,
    'revenueLines': [for (final line in revenueLines) line.toJson()],
    'spendingLines': [for (final line in spendingLines) line.toJson()],
    'postDayLines': [for (final line in postDayLines) line.toJson()],
    'debtRepaid': debtRepaid,
    'debtAdded': debtAdded,
    'debtRestructured': debtRestructured,
    'treasuryBeforeEconomy': treasuryBeforeEconomy,
    'treasuryAfterEconomy': treasuryAfterEconomy,
    'treasuryOpening': treasuryOpening,
    'treasuryClosing': treasuryClosing,
    'debtOpening': debtOpening,
    'debtClosing': debtClosing,
    'hasReconciliation': hasReconciliation,
  };

  factory DaySummary.fromJson(Map<String, dynamic> json) {
    double read(String key) => (json[key] as num?)?.toDouble() ?? 0;
    return DaySummary(
      day: (json['day'] as num?)?.toInt() ?? 0,
      countryId: json['countryId']?.toString() ?? '',
      revenue: read('revenue'),
      spending: read('spending'),
      interest: read('interest'),
      balance: read('balance'),
      gdp: read('gdp'),
      growthAnnual: read('growthAnnual'),
      stability: read('stability'),
      debt: read('debt'),
      treasury: read('treasury'),
      debtRatio: read('debtRatio'),
      gdpPerCapita: read('gdpPerCapita'),
      armyRecruited: read('armyRecruited'),
      revenueLines: _readLines(json['revenueLines']),
      spendingLines: _readLines(json['spendingLines']),
      postDayLines: _readLines(json['postDayLines']),
      debtRepaid: read('debtRepaid'),
      debtAdded: read('debtAdded'),
      debtRestructured: read('debtRestructured'),
      treasuryBeforeEconomy: read('treasuryBeforeEconomy'),
      treasuryAfterEconomy: read('treasuryAfterEconomy'),
      treasuryOpening: read('treasuryOpening'),
      treasuryClosing: read('treasuryClosing'),
      debtOpening: read('debtOpening'),
      debtClosing: read('debtClosing'),
      hasReconciliation: json['hasReconciliation'] == true,
    );
  }
}

class CountryDayResult {
  const CountryDayResult({required this.country, required this.summary});

  final CountryState country;
  final DaySummary summary;
}

/// Отдача налоговой ставки с учётом уклонения.
///
/// До 38% ВВП налог собирается почти полностью. Выше пика начинает расти
/// теневая экономика и уклонение: каждая дополнительная точка ставки даёт
/// всё меньше казне. Возвращает долю собранного налога от номинального.
double taxCollectionEfficiency(double rate) {
  if (rate <= 0.38) return 1.0;
  return (1 - (rate - 0.38) * 4).clamp(0.55, 1.0).toDouble();
}

/// Доля населения, до которой армия пополняется автоматически в мирное время.
/// Ручной призыв по-прежнему доступен до 2% населения.
const double peacetimeArmyShare = 0.0022;

/// Доля населения, до которой армия может пополняться автоматически на войне.
const double wartimeArmyShare = 0.02;

/// Годовая стоимость содержания одного солдата в единицах ВВП на душу.
///
/// Привязка к ВВП на душу не даёт большим по населению странам платить
/// десятки процентов ВВП за одну и ту же долю армии. Типичная мирная армия
/// обходится бюджету примерно в 0.3–2% ВВП в год.
const double soldierAnnualGdpPerCapitaCost = 1.5;

/// Дневное содержание армии страны в млрд.
double armyUpkeepFor(
  CountryState country, {
  double spendingMultiplier = 1.0,
}) {
  final soldiers = math.max(0.0, country.army) * 1000;
  final perCapita = math.max(0.0, country.gdpPerCapita);
  return soldiers *
      soldierAnnualGdpPerCapitaCost *
      perCapita /
      365 /
      1000000000 *
      spendingMultiplier;
}

CountryDayResult applyCountryDay(
  CountryState country,
  EconomyConfig config, {
  required int day,
  double growthBonus = 0,
  double techBonus = 0,
  double stabilityBonus = 0,
  double extraRevenue = 0,
  double extraSpending = 0,
  double tradeRevenue = 0,
  double resourceRevenue = 0,
  double occupationRevenue = 0,
  double occupationSpending = 0,
  double rebelSpending = 0,
  double armyShareCap = peacetimeArmyShare,
  double taxBaseShare = 1.0,
  double taxMultiplier = 1.0,
  double spendingMultiplier = 1.0,
  double interestRateDelta = 0.0,
}) {
  final stabilityFactor = 0.7 + 0.3 * (country.stability / 100);
  final coalitionGrowth = coalitionGrowthBonus(country);
  final coalitionStability = coalitionStabilityBonus(country);
  final coalitionTech = coalitionTechBonus(country);
  final legitimacyFactor = 0.85 + country.legitimacy / 100 * 0.15;
  final corruptionFactor = 1 - country.corruption / 500;
  final civilWarFactor = country.civilWar ? 0.72 : 1.0;
  final mobilizationSpending =
      country.gdp * country.mobilization.spendingShare / 365;
  // Оккупированные регионы не приносят владельцу налогов: иначе один и тот
  // же ВВП одновременно кормил бы и владельца, и оккупанта.
  final effectiveTaxBase =
      country.gdp * taxBaseShare.clamp(0.0, 1.0).toDouble();
  final taxEfficiency = taxCollectionEfficiency(country.taxRate);
  final taxRevenue =
      effectiveTaxBase *
      country.taxRate *
      taxEfficiency /
      365 *
      stabilityFactor *
      legitimacyFactor *
      corruptionFactor *
      civilWarFactor *
      taxMultiplier;
  final revenue = taxRevenue + extraRevenue;
  final militarySpending =
      country.gdp * country.militaryShare / 365 * spendingMultiplier;
  final socialSpending =
      country.gdp * country.socialShare / 365 * spendingMultiplier;
  final intelSpending =
      country.gdp * country.intelShare / 365 * spendingMultiplier;
  final infraSpending =
      country.gdp * country.infraShare / 365 * spendingMultiplier;
  final researchSpending =
      country.gdp * country.researchShare / 365 * spendingMultiplier;
  // Содержание армии: чем больше солдат, тем дороже она обходится казне.
  final armyUpkeep = armyUpkeepFor(
    country,
    spendingMultiplier: spendingMultiplier,
  );
  final baseSpending =
      militarySpending +
      socialSpending +
      intelSpending +
      infraSpending +
      researchSpending +
      armyUpkeep;
  final spending = baseSpending + mobilizationSpending + extraSpending;
  // Рынок требует премию за риск: чем выше долг к ВВП, тем дороже
  // обслуживание. Так рост долга постепенно становится ощутимым стоком.
  // Сложность сдвигает базовую ставку для страны игрока.
  final effectiveInterestRate =
      ((config.interestRate + interestRateDelta) *
              (1 + country.debtRatio.clamp(0.0, 2.0).toDouble() * 0.35))
          .clamp(0.01, 0.12)
          .toDouble();
  final interest = country.debt * effectiveInterestRate / 365;
  final rawBalance = revenue - spending - interest;

  // Разница между полным дополнительным доходом/расходом и его
  // расшифровкой попадает в «прочие» статьи, чтобы отчёт всегда сходился.
  final otherRevenue =
      extraRevenue - tradeRevenue - resourceRevenue - occupationRevenue;
  final otherSpending = extraSpending - occupationSpending - rebelSpending;

  var debt = country.debt;
  var treasury = country.treasury;
  var debtRepaid = 0.0;
  var debtAdded = 0.0;

  if (rawBalance >= 0) {
    // Половина профицита идёт на долг, половина остаётся в казне.
    // Иначе любое случайное событие снова обнуляет резерв.
    final repay = math.min(rawBalance * 0.5, debt);
    debt -= repay;
    debtRepaid = repay;
    treasury += rawBalance - repay;
  } else {
    final deficit = -rawBalance;
    final fromTreasury = math.min(deficit, treasury);
    treasury -= fromTreasury;
    debtAdded = deficit - fromTreasury;
    debt += debtAdded;
  }

  // Долговая реструктуризация: если долг выше 200% ВВП, а проценты
  // съедают больше 45% доходов, часть долга списывается. Это лучше, чем
  // бесконечная спираль, в которой страна никогда не выходит в плюс.
  var debtRestructured = 0.0;
  final preRestructureRatio = country.gdp > 0 ? debt / country.gdp : 0.0;
  final interestShareOfRevenue = revenue > 0 ? interest / revenue : 0.0;
  if (debt > 0 &&
      rawBalance < 0 &&
      preRestructureRatio > 2.0 &&
      interestShareOfRevenue > 0.45) {
    debtRestructured = debt * 0.30;
    debt -= debtRestructured;
  }

  final debtRatio = country.gdp > 0 ? debt / country.gdp : 0.0;
  final annualBalanceRatio = country.gdp > 0
      ? rawBalance * 365 / country.gdp
      : 0.0;
  final inflationTarget =
      (2 +
              math.max(0.0, -annualBalanceRatio) * 45 +
              (country.debtRatio * 2.5) +
              (country.civilWar ? 6 : 0))
          .clamp(-2.0, 35.0);
  final unemploymentTarget =
      (4 +
              (100 - country.stability) * 0.12 +
              (country.socialShare < 0.10 ? 3 : 0) +
              (country.civilWar ? 5 : 0))
          .clamp(2.0, 35.0);
  final inequalityTarget =
      (0.22 +
              unemploymentTarget / 100 * 0.45 +
              inflationTarget / 100 * 0.20 +
              country.corruption / 100 * 0.20 -
              country.socialShare * 1.2)
          .clamp(0.18, 0.85);
  final inflation =
      (country.inflation + (inflationTarget - country.inflation) * 0.02).clamp(
        -2.0,
        35.0,
      );
  final unemployment =
      (country.unemployment +
              (unemploymentTarget - country.unemployment) * 0.02)
          .clamp(0.0, 40.0);
  final inequality =
      (country.inequality + (inequalityTarget - country.inequality) * 0.01)
          .clamp(0.0, 1.0);

  var sectors = <String, double>{...country.sectorShares};
  if (sectors.isEmpty) {
    sectors = {
      'agriculture': 0.12,
      'energy': 0.08,
      'industry': 0.22,
      'services': 0.48,
      'technology': 0.10,
    };
  }
  final infraBoost = (country.infraShare - 0.03) * 0.02;
  final researchBoost = (country.researchShare - 0.01) * 0.04;
  final socialBoost = (country.socialShare - 0.12) * 0.02;
  sectors['industry'] = (sectors['industry'] ?? 0) + infraBoost * 0.5;
  sectors['services'] = (sectors['services'] ?? 0) + socialBoost;
  sectors['technology'] = (sectors['technology'] ?? 0) + researchBoost;
  sectors['agriculture'] = (sectors['agriculture'] ?? 0) - infraBoost * 0.2;
  sectors['energy'] =
      (sectors['energy'] ?? 0) + (country.inflation > 8 ? 0.0002 : 0);
  final sectorTotal = sectors.values.fold<double>(
    0,
    (sum, value) => sum + value,
  );
  if (sectorTotal > 0) {
    for (final key in sectors.keys.toList(growable: false)) {
      sectors[key] = (sectors[key]! / sectorTotal).clamp(0.01, 0.90);
    }
  }
  final technologyShare = sectors['technology'] ?? 0.1;

  // Наличие инфраструктуры даёт от −1% до +1% годового роста, а её
  // финансирование — отдельный вклад через infraShare.
  final infrastructureEffect = (country.infrastructure / 100 - 0.5) * 0.02;
  // Бедные страны растут быстрее богатых: чем ниже ВВП на душу, тем
  // заметнее эффект догоняющего развития (до +1.2 п.п. в год).
  final gdpPerCapitaNow = country.gdpPerCapita;
  final catchUpGrowth =
      ((35000 - gdpPerCapitaNow) / 35000).clamp(0.0, 1.0).toDouble() * 0.012;
  final inflationDrag =
      -(country.inflation - 8).clamp(0.0, 25.0).toDouble() * 0.0005;
  final unemploymentDrag =
      -(country.unemployment - 10).clamp(0.0, 20.0).toDouble() * 0.0004;
  final inequalityDrag =
      -(country.inequality - 0.45).clamp(0.0, 0.5).toDouble() * 0.012;
  final debtDrag = debtRatio > config.maxDebtRatioForPenalty
      ? -(debtRatio - config.maxDebtRatioForPenalty).clamp(0.0, 1.0).toDouble() *
            0.01
      : 0.0;
  final focusGrowth = switch (country.researchFocus) {
    ResearchFocus.economy => 0.0015,
    ResearchFocus.infrastructure => 0.0008,
    ResearchFocus.military => 0.0003,
    ResearchFocus.intelligence => 0.0004,
    _ => 0.0,
  };
  final rawGrowth =
      config.baseGrowth +
      infrastructureEffect +
      config.infraGrowthFactor * (country.infraShare - 0.02) +
      (country.tech - 5) * 0.002 +
      0.05 * ((country.stability - 50) / 100) +
      (technologyShare - 0.10) * 0.04 +
      focusGrowth +
      catchUpGrowth +
      inflationDrag +
      unemploymentDrag +
      inequalityDrag +
      debtDrag +
      growthBonus -
      country.mobilization.growthPenalty +
      coalitionGrowth;
  final growthAnnual = rawGrowth.clamp(config.minGrowth, config.maxGrowth);
  final gdp = math.max(0.1, country.gdp * (1 + growthAnnual / 365));

  var stability = country.stability;
  if (debtRestructured > 0) stability -= 4;
  if (country.socialShare < 0.08) stability -= 0.05;
  if (country.taxRate > 0.35) stability -= 0.02;
  if (debtRatio > config.maxDebtRatioForPenalty) stability -= 0.03;
  if (rawBalance < 0 && treasury <= 0) stability -= 0.02;
  if (country.mobilization == MobilizationLevel.partial) stability -= 0.005;
  if (country.mobilization == MobilizationLevel.full) stability -= 0.01;
  if (growthAnnual > 0.02) stability += 0.01;
  if (stability > 80) stability -= 0.05;
  if (stability > 85) stability -= (stability - 85) * 0.02;
  if (stability > 90) stability -= (stability - 90) * 0.01;
  stability += stabilityBonus;
  stability += coalitionStability;
  if (country.legitimacy < 25) stability -= 0.02;
  if (country.legitimacy > 75) stability += 0.005;
  if (unemployment > 10) stability -= (unemployment - 10) * 0.002;
  if (inflation > 8) stability -= (inflation - 8) * 0.004;
  if (inequality > 0.50) stability -= (inequality - 0.50) * 0.06;
  if (country.civilWar) stability -= 0.06;
  // Богатая страна не должна жить на 95+ без усилий: коррупция и
  // неравенство задают потолок устойчивости.
  final stabilityCeiling = (100 - country.corruption * 0.3 - inequality * 30)
      .clamp(40.0, 100.0);
  if (stability > stabilityCeiling) {
    stability -= (stability - stabilityCeiling) * 0.08;
  }
  stability = stability.clamp(0.0, 100.0);

  var legitimacy = country.legitimacy;
  if (debtRestructured > 0) legitimacy -= 3;
  if (stability < 35) legitimacy -= 0.02;
  if (stability > 70) legitimacy += 0.01;
  if (legitimacy > 80) legitimacy -= 0.02;
  if (country.socialShare < 0.08) legitimacy -= 0.02;
  if (country.taxRate > 0.35) legitimacy -= 0.015;
  if (unemployment > 12) legitimacy -= (unemployment - 12) * 0.0015;
  if (inequality > 0.55) legitimacy -= (inequality - 0.55) * 0.04;
  if (country.civilWar) legitimacy -= 0.03;
  if (debtRatio > config.maxDebtRatioForPenalty) legitimacy -= 0.01;
  if (rawBalance >= 0) legitimacy += 0.002;
  legitimacy -= country.corruption / 100 * 0.01;
  legitimacy = legitimacy.clamp(0.0, 100.0);

  var corruption = country.corruption;
  if (legitimacy > 70) corruption -= 0.005;
  if (legitimacy < 40) corruption += 0.01;
  if (country.taxRate > 0.35) corruption += 0.005;
  if (country.socialShare < 0.08) corruption += 0.005;
  if (rawBalance >= 0) corruption -= 0.003;
  if (country.researchFocus == ResearchFocus.intelligence) corruption -= 0.002;
  corruption = corruption.clamp(0.0, 100.0);

  // Население растёт или сокращается вслед за стабильностью и уровнем жизни.
  final populationGrowth =
      (0.005 +
              (stability - 50) * 0.0001 +
              ((country.infrastructure - 50) / 50).clamp(-0.5, 0.5) * 0.001)
          .clamp(-0.005, 0.012);
  final population = math.max(
    0.01,
    country.population * (1 + populationGrowth / 365),
  );

  final infrastructure =
      (country.infrastructure +
              (country.infraShare - 0.02) * 0.5 +
              (country.researchFocus == ResearchFocus.infrastructure
                  ? 0.04
                  : 0.0))
          .clamp(0.0, 100.0);

  var manpower = (country.manpower + country.population * 0.000001).clamp(
    0.0,
    country.population * 0.02,
  );

  // Часть военного бюджета идёт на восстановление потерь и набор армии.
  final militaryDaily = country.gdp * country.militaryShare / 365;
  final wartime = armyShareCap > peacetimeArmyShare;
  final recruitBudget =
      militaryDaily *
      (wartime ? 0.07 : 0.035) *
      (country.researchFocus == ResearchFocus.military ? 1.2 : 1.0);
  final costPerThousand = math.max(0.0005, country.gdp * 0.00003);
  final maxByManpower = manpower * 1000;
  // Армия не должна сама расти до мобилизационного максимума в мирное время.
  final maxByArmy = math.max(
    0.0,
    country.population * armyShareCap * 1000 - country.army,
  );
  final armyRecruited = math.max(
    0.0,
    math.min(
      math.min(recruitBudget / costPerThousand, maxByManpower),
      maxByArmy,
    ),
  );
  manpower = math.max(0.0, manpower - armyRecruited / 1000);

  // Наука даёт ежедневный прирост технологий; фокус исследований ускоряет
  // выбранное направление и накапливает очки до следующего уровня.
  final focusFactor = switch (country.researchFocus) {
    ResearchFocus.technology => 1.5,
    ResearchFocus.economy => 1.15,
    ResearchFocus.infrastructure => 1.10,
    ResearchFocus.military => 1.0,
    ResearchFocus.intelligence => 0.95,
    ResearchFocus.balanced => 1.0,
  };
  final researchEffect = ((country.researchShare - 0.005) / 0.01) * 0.0003;
  var tech = (country.tech + techBonus + researchEffect + coalitionTech).clamp(
    1.0,
    10.0,
  );
  var researchPoints =
      country.researchPoints + country.researchShare * 180 * focusFactor;
  if (researchPoints >= 100) {
    final gains = researchPoints ~/ 100;
    tech = (tech + gains * 0.05).clamp(1.0, 10.0);
    researchPoints -= gains * 100;
  }

  final updated = country.copyWith(
    population: population,
    gdp: gdp,
    debt: debt,
    treasury: treasury,
    stability: stability,
    legitimacy: legitimacy,
    corruption: corruption,
    revanchism: (country.revanchism - 0.02).clamp(0.0, 100.0),
    infrastructure: infrastructure,
    tech: tech,
    manpower: manpower,
    army: country.army + armyRecruited,
    armyMovementUsed: 0,
    sectorShares: sectors,
    inflation: inflation,
    unemployment: unemployment,
    inequality: inequality,
    researchPoints: researchPoints,
  );

  List<EconomyLine> lines(Iterable<EconomyLine> source) => [
    for (final line in source)
      if (line.amount.abs() >= 0.0000001) line,
  ];

  final revenueLines = lines([
    EconomyLine('taxes', 'Налоги и сборы', taxRevenue),
    EconomyLine('trade', 'Торговля', tradeRevenue),
    EconomyLine('resources', 'Экспорт ресурсов', resourceRevenue),
    EconomyLine('occupation', 'Доходы с оккупации', occupationRevenue),
    EconomyLine('other_revenue', 'Прочие доходы', otherRevenue),
  ]);

  final spendingLines = lines([
    EconomyLine('military', 'Армия', militarySpending),
    EconomyLine('army_upkeep', 'Содержание армии', armyUpkeep),
    EconomyLine('social', 'Социальная сфера', socialSpending),
    EconomyLine('intel', 'Разведка', intelSpending),
    EconomyLine('infrastructure', 'Инфраструктура', infraSpending),
    EconomyLine('research', 'Наука', researchSpending),
    EconomyLine('mobilization', 'Мобилизация', mobilizationSpending),
    EconomyLine('occupation_cost', 'Оккупация и гарнизоны', occupationSpending),
    EconomyLine('rebels', 'Мятежники и потерянные регионы', rebelSpending),
    EconomyLine('other_spending', 'Прочие расходы', otherSpending),
    EconomyLine('interest', 'Проценты по долгу', interest),
  ]);

  final summary = DaySummary(
    day: day,
    countryId: country.id,
    revenue: revenue,
    spending: spending,
    interest: interest,
    balance: rawBalance,
    gdp: gdp,
    growthAnnual: growthAnnual,
    stability: stability,
    debt: debt,
    treasury: treasury,
    debtRatio: updated.debtRatio,
    gdpPerCapita: updated.gdpPerCapita,
    armyRecruited: armyRecruited,
    revenueLines: revenueLines,
    spendingLines: spendingLines,
    debtRepaid: debtRepaid,
    debtAdded: debtAdded,
    debtRestructured: debtRestructured,
    treasuryBeforeEconomy: country.treasury,
    treasuryAfterEconomy: treasury,
    treasuryOpening: country.treasury,
    treasuryClosing: treasury,
    debtOpening: country.debt,
    debtClosing: debt,
    hasReconciliation: true,
  );

  return CountryDayResult(country: updated, summary: summary);
}

/// Средний уровень недовольства даёт штраф к стабильности.
double regionalUnrestPenalty(WorldState state, String countryId) {
  var total = 0.0;
  var count = 0;
  for (final region in state.regions.values) {
    if (region.ownerId != countryId) continue;
    total += region.unrest;
    count += 1;
  }
  if (count == 0) return 0;
  return -(total / count) / 100 * 0.01;
}

/// Ежедневная динамика недовольства в мирных регионах.
///
/// Оккупированные регионы обрабатываются в `advanceWarDay`, потому что
/// там важен ещё и гарнизон оккупанта.
WorldState advanceRegionalUnrest(WorldState state) {
  final regions = <String, RegionState>{...state.regions};
  var changed = false;
  for (final entry in state.regions.entries) {
    final region = entry.value;
    if (region.isOccupied) continue;
    final owner = state.countries[region.ownerId];
    if (owner == null || owner.collapsed) continue;

    final atWar = state.wars.any((war) => war.involves(owner.id));
    final double delta;
    if (atWar) {
      delta = 0.08;
    } else if (owner.socialShare < 0.08 || owner.stability < 40) {
      delta = 0.04;
    } else if (owner.taxRate > 0.35) {
      delta = 0.02;
    } else if (owner.socialShare >= 0.12 && owner.stability >= 60) {
      delta = -0.02;
    } else {
      delta = -0.01;
    }

    final developmentRelief = (region.development - 50) / 100 * 0.01;
    final corruptionPressure = (owner.corruption - 25) / 100 * 0.01;
    // Региональные факторы: суровый рельеф и ресурсное богатство при слабых
    // социальных расходах дают дополнительное напряжение, а щедрая
    // социальная политика в ресурсном регионе его смягчает.
    final terrainPressure = switch (region.terrain) {
      TerrainType.mountains ||
      TerrainType.desert ||
      TerrainType.tundra ||
      TerrainType.jungle => 0.008,
      TerrainType.forest => 0.003,
      _ => 0.0,
    };
    final resourceGrievance = region.resource != null && owner.socialShare < 0.11
        ? 0.012
        : 0.0;
    final resourceCalm = region.resource != null && owner.socialShare >= 0.14
        ? -0.004
        : 0.0;
    final separatismDelta =
        (region.unrest - 50) * 0.010 +
        (50 - owner.stability) * 0.010 +
        (owner.corruption - 25) * 0.005 -
        (owner.socialShare - 0.10) * 0.20 -
        region.development / 100 * 0.005 +
        terrainPressure * 0.5 +
        resourceGrievance * 0.5;
    final separatism = (region.separatism + separatismDelta).clamp(0.0, 100.0);
    final separatismPressure = separatism > 70 ? 0.03 : 0.0;
    final unrest =
        (region.unrest +
                delta -
                developmentRelief +
                corruptionPressure +
                separatismPressure +
                terrainPressure +
                resourceGrievance +
                resourceCalm)
            .clamp(0.0, 100.0);
    if ((unrest - region.unrest).abs() < 1e-9 &&
        (separatism - region.separatism).abs() < 1e-9) {
      continue;
    }
    regions[entry.key] = region.copyWith(
      unrest: unrest,
      separatism: separatism,
    );
    changed = true;
  }
  return changed ? state.copyWith(regions: regions) : state;
}

DaySummary previewCountryDay(
  CountryState country,
  EconomyConfig config, {
  int day = 0,
  double growthBonus = 0,
  double techBonus = 0,
  double stabilityBonus = 0,
  double extraRevenue = 0,
  double extraSpending = 0,
  double tradeRevenue = 0,
  double resourceRevenue = 0,
  double occupationRevenue = 0,
  double occupationSpending = 0,
  double rebelSpending = 0,
  double armyShareCap = peacetimeArmyShare,
  double taxBaseShare = 1.0,
  double taxMultiplier = 1.0,
  double spendingMultiplier = 1.0,
  double interestRateDelta = 0.0,
}) {
  return applyCountryDay(
    country,
    config,
    day: day,
    growthBonus: growthBonus,
    techBonus: techBonus,
    stabilityBonus: stabilityBonus,
    extraRevenue: extraRevenue,
    extraSpending: extraSpending,
    tradeRevenue: tradeRevenue,
    resourceRevenue: resourceRevenue,
    occupationRevenue: occupationRevenue,
    occupationSpending: occupationSpending,
    rebelSpending: rebelSpending,
    armyShareCap: armyShareCap,
    taxBaseShare: taxBaseShare,
    taxMultiplier: taxMultiplier,
    spendingMultiplier: spendingMultiplier,
    interestRateDelta: interestRateDelta,
  ).summary;
}

class ArmyRecruitPlan {
  const ArmyRecruitPlan({
    required this.maxThousands,
    required this.costPerThousand,
    required this.manpowerThousands,
    required this.treasuryLimit,
  });

  final double maxThousands;
  final double costPerThousand;
  final double manpowerThousands;
  final double treasuryLimit;

  double get totalCost => maxThousands * costPerThousand;
}

ArmyRecruitPlan armyRecruitPlan(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) {
    return const ArmyRecruitPlan(
      maxThousands: 0,
      costPerThousand: 0,
      manpowerThousands: 0,
      treasuryLimit: 0,
    );
  }
  final costPerThousand = math.max(0.0005, country.gdp * 0.00004);
  final manpowerThousands = country.manpower * 1000;
  final armyLimit = math.max(0.0, country.population * 20 - country.army);
  final treasuryLimit = country.treasury / costPerThousand;
  final maxThousands = math.max(
    0.0,
    math.min(math.min(manpowerThousands, armyLimit), treasuryLimit),
  );
  return ArmyRecruitPlan(
    maxThousands: maxThousands,
    costPerThousand: costPerThousand,
    manpowerThousands: manpowerThousands,
    treasuryLimit: treasuryLimit,
  );
}

class ArmyRecruitOutcome {
  const ArmyRecruitOutcome({
    required this.state,
    required this.recruited,
    required this.cost,
    required this.message,
  });

  final WorldState state;
  final double recruited;
  final double cost;
  final String message;
}

WorldState recruitArmy(WorldState state, String countryId, double thousands) {
  final country = state.countries[countryId];
  if (country == null) return state;
  final plan = armyRecruitPlan(state, countryId);
  final actual = thousands.clamp(0.0, plan.maxThousands);
  if (actual <= 0) return state;
  final cost = actual * plan.costPerThousand;
  final updated = country.copyWith(
    army: country.army + actual,
    manpower: math.max(0.0, country.manpower - actual / 1000),
    treasury: math.max(0.0, country.treasury - cost),
  );
  return state.copyWith(countries: {...state.countries, countryId: updated});
}

/// Приводит ВВП регионов к ВВП владельца.
///
/// Нужен для старых сохранений и для случаев, когда страна и её регионы
/// разошлись из-за событий или миграции схемы. Сумма ВВП регионов каждой
/// страны после вызова равна ВВП страны.
WorldState reconcileRegionalEconomy(WorldState state) {
  final regions = <String, RegionState>{...state.regions};
  final byOwner = <String, List<RegionState>>{};
  for (final region in state.regions.values) {
    byOwner.putIfAbsent(region.ownerId, () => []).add(region);
  }

  for (final entry in byOwner.entries) {
    final country = state.countries[entry.key];
    if (country == null || entry.value.isEmpty) continue;
    final target = math.max(0.0, country.gdp);
    final current = entry.value.fold<double>(0, (sum, r) => sum + r.gdp);
    for (final region in entry.value) {
      final share = current > 0 ? region.gdp / current : 1 / entry.value.length;
      regions[region.id] = region.copyWith(gdp: target * share);
    }
  }
  return state.copyWith(regions: regions);
}

/// Вес региона при распределении ВВП страны.
double regionalEconomicWeight(RegionState region) {
  final development = 0.8 + region.development / 100 * 0.6;
  final unrest = 1 - region.unrest / 100 * 0.15;
  final resource = region.resource != null ? 1.10 : 1.0;
  // Разрушения и беженцы реально снижают вклад региона в экономику.
  final destruction = 1 - (region.destruction / 100).clamp(0.0, 1.0) * 0.5;
  final refugeeShare = region.population > 0
      ? (region.refugees / region.population).clamp(0.0, 1.0)
      : 0.0;
  final refugees = 1 - refugeeShare * 0.3;
  return math.max(
    0.0001,
    region.gdp * development * unrest * resource * destruction * refugees,
  );
}

class RegionInvestmentOutcome {
  const RegionInvestmentOutcome({
    required this.state,
    required this.ok,
    required this.message,
  });

  final WorldState state;
  final bool ok;
  final String message;
}

double regionalInvestmentCost(
  WorldState state,
  String regionId, {
  double amount = 5,
  String? countryId,
}) {
  final country = state.countries[countryId ?? state.playerCountryId];
  if (country == null) return 0;
  final share = (amount / 5).clamp(0.5, 5.0);
  return math.max(0.001, country.gdp * 0.0005 * share);
}

/// Вкладывает средства в развитие региона страны [countryId].
RegionInvestmentOutcome investInRegionFor(
  WorldState state,
  String countryId,
  String regionId, {
  double amount = 5,
  bool withNews = true,
}) {
  final country = state.countries[countryId];
  final region = state.regions[regionId];
  if (country == null || region == null) {
    return RegionInvestmentOutcome(
      state: state,
      ok: false,
      message: 'Регион или страна не найдены',
    );
  }
  if (region.controllerId != countryId) {
    return RegionInvestmentOutcome(
      state: state,
      ok: false,
      message: 'Развивать можно только свой регион',
    );
  }
  final cost = regionalInvestmentCost(
    state,
    regionId,
    amount: amount,
    countryId: countryId,
  );
  if (country.treasury < cost) {
    return RegionInvestmentOutcome(
      state: state,
      ok: false,
      message: 'В казне недостаточно средств',
    );
  }

  final nextRegion = region.copyWith(
    development: (region.development + amount).clamp(0.0, 100.0),
  );
  // Инвестиции не только перераспределяют ВВП между регионами, но и
  // немного увеличивают общий экономический потенциал страны.
  final effective = math.min(
    amount,
    math.max(0.0, 100.0 - region.development),
  );
  final gdpGain = country.gdp * effective * 0.00005;
  var next = state.copyWith(regions: {...state.regions, regionId: nextRegion});
  next = next.copyWith(
    countries: {
      ...next.countries,
      countryId: next.countries[countryId]!.copyWith(
        treasury: next.countries[countryId]!.treasury - cost,
        gdp: next.countries[countryId]!.gdp + gdpGain,
      ),
    },
    news: withNews
        ? [
            NewsItem(
              day: state.day,
              title: 'Развитие региона',
              body:
                  '${region.name}: развитие +${amount.toStringAsFixed(0)} '
                  'за ${cost.toStringAsFixed(2)} млрд.',
              type: 'economy',
              importance: NewsImportance.normal,
            ),
            ...next.news,
          ].take(80).toList(growable: false)
        : next.news,
  );
  return RegionInvestmentOutcome(
    state: next,
    ok: true,
    message:
        '${region.name}: развитие +${amount.toStringAsFixed(0)} '
        'за ${cost.toStringAsFixed(2)} млрд.',
  );
}

/// Вкладывает средства в развитие своего региона.
RegionInvestmentOutcome investInRegion(
  WorldState state,
  String regionId, {
  double amount = 5,
}) {
  return investInRegionFor(
    state,
    state.playerCountryId,
    regionId,
    amount: amount,
  );
}

/// Сокращает постоянную армию страны в мирное время.
///
/// Возвращает в резерв (manpower) столько же людей, сколько уволено из
/// армии, и приводит гарнизоны к новой численности. Используется игроком
/// для снижения расходов на содержание армии и ИИ при оздоровлении бюджета.
WorldState disbandArmy(
  WorldState state,
  String countryId,
  double thousands, {
  bool withNews = false,
}) {
  final country = state.countries[countryId];
  if (country == null) return state;
  final actual = thousands.clamp(0.0, country.army).toDouble();
  if (actual <= 0) return state;
  final updated = country.copyWith(
    army: math.max(0.0, country.army - actual),
    manpower: math.min(
      country.population * 0.02,
      country.manpower + actual / 1000,
    ),
  );
  final next = state.copyWith(
    countries: {...state.countries, countryId: updated},
  );
  final normalized = normalizeArmyDeploymentFor(next, countryId);
  if (!withNews) return normalized;
  return normalized.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Сокращение армии',
        body: 'Уволено ${actual.toStringAsFixed(1)} тыс. солдат.',
        type: 'military',
        importance: NewsImportance.normal,
      ),
      ...normalized.news,
    ].take(80).toList(growable: false),
  );
}

WorldState recruitArmyWithNews(
  WorldState state,
  String countryId,
  double thousands,
) {
  final before = state.countries[countryId]?.army ?? 0;
  final next = recruitArmy(state, countryId, thousands);
  final after = next.countries[countryId]?.army ?? 0;
  if (after <= before) return next;
  final recruited = after - before;
  return next.copyWith(
    news: [
      NewsItem(
        day: state.day,
        title: 'Пополнение армии',
        body: 'В армию призвано ${recruited.toStringAsFixed(1)} тыс. солдат.',
        type: 'military',
        importance: NewsImportance.normal,
      ),
      ...next.news,
    ].take(80).toList(growable: false),
  );
}
