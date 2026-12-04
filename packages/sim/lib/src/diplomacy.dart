import 'dart:math' as math;

import 'alliances.dart';
import 'decisions.dart';
import 'models.dart';
import 'rng.dart';

/// Результат дипломатического действия.
class DiplomacyOutcome {
  const DiplomacyOutcome({
    required this.state,
    required this.ok,
    required this.accepted,
    required this.message,
    this.decision,
  });

  final WorldState state;

  /// Действие прошло валидацию и было выполнено.
  final bool ok;

  /// Для предложений: ИИ согласился. Для остальных действий всегда true.
  final bool accepted;

  final String message;

  /// Подробное объяснение решения ИИ для официального письма.
  final DiplomaticDecision? decision;
}

const int _maxNews = 80;

String _countryName(WorldState state, String id) {
  return state.countries[id]?.name ?? id;
}

DiplomacyOutcome _failure(WorldState state, String message) {
  return DiplomacyOutcome(
    state: state,
    ok: false,
    accepted: false,
    message: message,
  );
}

DiplomacyOutcome _success(
  WorldState state,
  String message, {
  bool accepted = true,
  DiplomaticDecision? decision,
}) {
  return DiplomacyOutcome(
    state: state,
    ok: true,
    accepted: accepted,
    message: message,
    decision: decision,
  );
}

String? _targetError(WorldState state, String other) {
  if (other == state.playerCountryId) {
    return 'Нельзя вести дипломатию с собственной страной';
  }
  if (!state.countries.containsKey(other)) {
    return 'Страна не найдена';
  }
  return null;
}

double _actionCost(CountryState player, double share) {
  return math.max(0.000001, player.gdp * share);
}

WorldState _withNews(
  WorldState state, {
  required String title,
  required String body,
  NewsImportance importance = NewsImportance.normal,
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: 'diplomacy',
    importance: importance,
  );
  return state.copyWith(
    news: [item, ...state.news].take(_maxNews).toList(growable: false),
  );
}

WorldState _spendInfluence(WorldState state, int amount) {
  return state.copyWith(influence: state.influence - amount);
}

WorldState _adjustTreasury(WorldState state, double delta) {
  final player = state.player;
  final treasury = math.max(0.0, player.treasury + delta);
  return state.copyWith(
    countries: {
      ...state.countries,
      player.id: player.copyWith(treasury: treasury),
    },
  );
}

WorldState _adjustStability(WorldState state, double delta) {
  final player = state.player;
  final stability = (player.stability + delta).clamp(0.0, 100.0);
  return state.copyWith(
    countries: {
      ...state.countries,
      player.id: player.copyWith(stability: stability),
    },
  );
}

WorldState _changeRelation(WorldState state, String other, int delta) {
  final key = relationKey(state.playerCountryId, other);
  final value = (relationBetween(state, state.playerCountryId, other) + delta)
      .clamp(-100, 100)
      .toInt();
  return state.copyWith(relations: {...state.relations, key: value});
}

int _relation(WorldState state, String other) {
  return relationBetween(state, state.playerCountryId, other);
}

Treaty? treatyBetween(WorldState state, String a, String b, TreatyType type) {
  for (final treaty in state.treaties) {
    if (treaty.type == type &&
        treaty.involves(a) &&
        treaty.involves(b) &&
        treaty.isActiveOn(state.day)) {
      return treaty;
    }
  }
  return null;
}

bool hasTreaty(WorldState state, String a, String b, TreatyType type) {
  return treatyBetween(state, a, b, type) != null;
}

List<Treaty> treatiesBetween(WorldState state, String a, String b) {
  return state.treaties
      .where(
        (treaty) =>
            treaty.involves(a) &&
            treaty.involves(b) &&
            treaty.isActiveOn(state.day),
      )
      .toList(growable: false);
}

List<Treaty> activeTreatiesOf(WorldState state, String countryId) {
  return state.treaties
      .where(
        (treaty) => treaty.involves(countryId) && treaty.isActiveOn(state.day),
      )
      .toList(growable: false);
}

bool hasSanctionsBy(WorldState state, String sender, String target) {
  return state.sanctions.any(
    (sanction) =>
        sanction.senderId == sender &&
        sanction.targetId == target &&
        sanction.isActiveOn(state.day),
  );
}

List<Sanction> sanctionsBy(WorldState state, String sender) {
  return state.sanctions
      .where(
        (sanction) =>
            sanction.senderId == sender && sanction.isActiveOn(state.day),
      )
      .toList(growable: false);
}

List<Sanction> sanctionsAgainst(WorldState state, String target) {
  return state.sanctions
      .where(
        (sanction) =>
            sanction.targetId == target && sanction.isActiveOn(state.day),
      )
      .toList(growable: false);
}

/// Оценка, с которой ИИ принимает предложение о договоре.
int diplomacyAcceptanceChance(WorldState state, String other, TreatyType type) {
  return treatyDecision(state, other, type).confidence;
}

DiplomaticDecision treatyDecision(
  WorldState state,
  String other,
  TreatyType type,
) {
  final player = state.player;
  final target = state.countries[other];
  final threshold = type.relationThreshold;
  if (target == null) {
    return DiplomaticDecision(
      accepted: false,
      score: 0,
      threshold: threshold,
      factors: const [DecisionFactor('Страна не найдена', -100)],
    );
  }

  final relation = relationBetween(state, player.id, other);
  final ratio = player.gdp / math.max(target.gdp, 0.1);
  final obligations = state.treaties
      .where(
        (treaty) =>
            treaty.involves(other) &&
            treaty.isActiveOn(state.day) &&
            (treaty.type == TreatyType.economicUnion ||
                treaty.type == TreatyType.militaryAlliance),
      )
      .length;

  final factors = <DecisionFactor>[DecisionFactor('Отношения', relation)];
  if (obligations > 0) {
    factors.add(
      DecisionFactor('Обязательства по другим союзам', -obligations * 5),
    );
  }
  if (type == TreatyType.militaryAlliance && ratio >= 1.5) {
    factors.add(const DecisionFactor('Сильный партнёр как защитник', 8));
  }
  if (ratio >= 4) {
    factors.add(const DecisionFactor('Опасения из-за сильного соседа', -10));
  }
  if (hasSanctionsBy(state, player.id, other)) {
    factors.add(const DecisionFactor('Санкции против партнёра', -20));
  }
  if (hasSanctionsBy(state, other, player.id)) {
    factors.add(const DecisionFactor('Санкции партнёра против вас', -25));
  }
  if (type == TreatyType.tradeAgreement &&
      target.aiProfile == AiProfile.trader) {
    factors.add(const DecisionFactor('Торговый профиль партнёра', 12));
  }
  if (type == TreatyType.militaryAlliance &&
      target.aiProfile == AiProfile.defender) {
    factors.add(const DecisionFactor('Оборонный профиль партнёра', 8));
  }
  final mood = randomInt(
    state.seed,
    state.day,
    'treaty-decision|${player.id}|$other|${type.code}',
    -4,
    4,
  );
  factors.add(DecisionFactor('Внутренние политические колебания', mood));

  final score = factors.fold<int>(0, (sum, factor) => sum + factor.weight);
  return DiplomaticDecision(
    accepted: score >= threshold,
    score: score,
    threshold: threshold,
    factors: factors,
  );
}

/// Улучшить отношения: 1 очко влияния и небольшие расходы.
DiplomacyOutcome improveRelations(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }

  final cost = _actionCost(state.player, 0.0002);
  if (state.player.treasury < cost) {
    return _failure(state, 'В казне недостаточно средств для делегации');
  }

  var next = _spendInfluence(_adjustTreasury(state, -cost), 1);
  next = _changeRelation(next, other, 8);
  final value = _relation(next, other);
  next = _withNews(
    next,
    title: 'Дипломатия',
    body:
        'Отношения с ${_countryName(next, other)} улучшены до '
        '${value > 0 ? '+' : ''}$value.',
  );
  return _success(
    next,
    'Отношения с ${_countryName(next, other)}: '
    '${value > 0 ? '+' : ''}$value.',
  );
}

/// Гуманитарная помощь: дороже, но заметно теплее отношения.
DiplomacyOutcome sendAid(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }

  final cost = _actionCost(state.player, 0.001);
  if (state.player.treasury < cost) {
    return _failure(state, 'В казне недостаточно средств для помощи');
  }

  var next = _spendInfluence(_adjustTreasury(state, -cost), 1);
  next = _changeRelation(next, other, 15);
  final value = _relation(next, other);
  next = _withNews(
    next,
    title: 'Гуманитарная помощь',
    body:
        '${_countryName(next, state.playerCountryId)} направила помощь '
        '${_countryName(next, other)}. Отношения: '
        '${value > 0 ? '+' : ''}$value.',
  );
  return _success(
    next,
    'Помощь отправлена. Отношения: ${value > 0 ? '+' : ''}$value.',
  );
}

/// Публичное осуждение: ухудшает отношения, но поднимает стабильность дома.
DiplomacyOutcome condemn(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }

  var next = _spendInfluence(state, 1);
  next = _changeRelation(next, other, -15);
  next = _adjustStability(next, 2);
  final value = _relation(next, other);
  next = _withNews(
    next,
    title: 'Осуждение',
    body:
        '${_countryName(next, state.playerCountryId)} публично осудила '
        '${_countryName(next, other)}. Отношения: $value.',
  );
  return _success(
    next,
    'Отношения с ${_countryName(next, other)}: $value. Стабильность +2.',
  );
}

/// Предложить договор. Решение принимает ИИ цели.
DiplomacyOutcome proposeTreaty(
  WorldState state,
  String other,
  TreatyType type,
) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (type == TreatyType.militaryAlliance || type == TreatyType.economicUnion) {
    return _failure(
      state,
      'Военные и экономические союзы создаются во вкладке «Союзы»',
    );
  }

  if (state.influence < type.influenceCost) {
    return _failure(state, 'Нужно ${type.influenceCost} очк. влияния');
  }

  if (hasTreaty(state, state.playerCountryId, other, type)) {
    return _failure(state, '${type.label} уже действует');
  }

  if (type == TreatyType.nonAggressionPact &&
      hasTreaty(
        state,
        state.playerCountryId,
        other,
        TreatyType.militaryAlliance,
      )) {
    return _failure(state, 'Военный союз уже даёт гарантии');
  }

  if (hasSanctionsBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Сначала отмените санкции против этой страны');
  }
  if (hasSanctionsBy(state, other, state.playerCountryId)) {
    return _failure(state, 'Эта страна ввела санкции против вас');
  }

  final relation = _relation(state, other);
  if (relation < type.relationThreshold) {
    return _failure(
      state,
      'Нужны отношения не ниже ${type.relationThreshold} (сейчас $relation)',
    );
  }

  final decision = treatyDecision(state, other, type);

  var next = _spendInfluence(state, type.influenceCost);
  if (!decision.accepted) {
    next = _withNews(
      next,
      title: 'Предложение отклонено',
      body:
          '${_countryName(next, other)} отклонила предложение: '
          '${type.label.toLowerCase()}.',
    );
    return _success(
      next,
      '${_countryName(next, other)} отклонила предложение.',
      accepted: false,
      decision: decision,
    );
  }

  final treaty = Treaty.between(
    type,
    state.playerCountryId,
    other,
    startDay: next.day,
  );
  next = next.copyWith(treaties: [...next.treaties, treaty]);
  next = _changeRelation(next, other, 5);
  next = _withNews(
    next,
    title: 'Договор заключён',
    body:
        '${_countryName(next, state.playerCountryId)} и '
        '${_countryName(next, other)} подписали: '
        '${type.label.toLowerCase()}.',
    importance: NewsImportance.major,
  );
  return _success(
    next,
    'Подписан договор: ${type.label.toLowerCase()} с '
    '${_countryName(next, other)}.',
    decision: decision,
  );
}

/// Ввести санкции. Они бьют по экономике обеих сторон и рвут торговлю.
DiplomacyOutcome imposeSanctions(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (hasSanctionsBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Санкции уже действуют');
  }

  final player = state.player;
  final target = state.countries[other]!;
  final severity = player.gdp >= target.gdp * 2
      ? 3
      : player.gdp >= target.gdp
      ? 2
      : 1;

  final kept = <Treaty>[];
  final broken = <Treaty>[];
  for (final treaty in state.treaties) {
    final isTarget =
        treaty.involves(player.id) && treaty.other(player.id) == other;
    if (isTarget && treaty.type != TreatyType.nonAggressionPact) {
      broken.add(treaty);
    } else {
      kept.add(treaty);
    }
  }

  final brokeAlliance = broken.any(
    (treaty) => treaty.type == TreatyType.militaryAlliance,
  );
  final relationDelta = brokeAlliance ? -30 : -20;

  var next = _spendInfluence(state, 1);
  next = next.copyWith(treaties: kept);
  next = _changeRelation(next, other, relationDelta);
  next = next.copyWith(
    sanctions: [
      ...next.sanctions,
      Sanction(
        senderId: player.id,
        targetId: other,
        startDay: next.day,
        expiresDay: next.day + 180,
        severity: severity,
      ),
    ],
  );

  final brokenText = broken.isEmpty
      ? ''
      : ' Разорваны: ${broken.map((treaty) => treaty.type.label.toLowerCase()).join(', ')}.';
  next = _withNews(
    next,
    title: 'Санкции',
    body:
        '${_countryName(next, player.id)} ввела санкции против '
        '${_countryName(next, other)} (−${severity * 1}% роста ВВП).$brokenText',
  );
  return _success(next, 'Санкции введены. Урон цели: −${severity}% роста ВВП.');
}

/// Снять собственные санкции против страны.
DiplomacyOutcome liftSanctions(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (!hasSanctionsBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Против этой страны нет ваших санкций');
  }

  var next = _spendInfluence(state, 1);
  next = next.copyWith(
    sanctions: next.sanctions
        .where(
          (sanction) =>
              !(sanction.senderId == state.playerCountryId &&
                  sanction.targetId == other),
        )
        .toList(growable: false),
  );
  next = _changeRelation(next, other, 10);
  next = _withNews(
    next,
    title: 'Санкции сняты',
    body:
        '${_countryName(next, state.playerCountryId)} отменила санкции '
        'против ${_countryName(next, other)}.',
  );
  return _success(next, 'Санкции против ${_countryName(next, other)} сняты.');
}

/// Вклад дипломатии в годовой рост ВВП страны.
double diplomacyGrowthBonus(WorldState state, String countryId) {
  var bonus = 0.0;
  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    switch (treaty.type) {
      case TreatyType.tradeAgreement:
        bonus += 0.005;
      case TreatyType.economicUnion:
        bonus += 0.01;
      case TreatyType.nonAggressionPact:
      case TreatyType.militaryAlliance:
        break;
    }
  }

  bonus += allianceGrowthBonus(state, countryId);

  for (final sanction in state.sanctions) {
    if (!sanction.isActiveOn(state.day)) continue;
    if (sanction.targetId == countryId) {
      bonus -= sanction.severity * 0.01;
    }
    if (sanction.senderId == countryId) {
      bonus -= 0.005;
    }
  }
  return bonus.clamp(-0.05, 0.05);
}

/// Вклад дипломатии в технологии (экономический союз).
double diplomacyTechBonus(WorldState state, String countryId) {
  var bonus = 0.0;
  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    if (treaty.type == TreatyType.economicUnion) {
      bonus += 0.001;
    }
  }
  bonus += allianceTechBonus(state, countryId);
  return bonus;
}
