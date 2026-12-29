import 'dart:math' as math;

import 'alliances.dart';
import 'decisions.dart';
import 'geography.dart';
import 'memory.dart';
import 'models.dart';
import 'notes.dart';
import 'pows.dart';
import 'resources.dart';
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
  String cause = '',
}) {
  final item = NewsItem(
    day: state.day,
    title: title,
    body: body,
    type: 'diplomacy',
    importance: importance,
    cause: cause,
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

WorldState _changeRelation(WorldState state, String other, int delta) {
  return _changeRelationBetween(state, state.playerCountryId, other, delta);
}

WorldState changeRelationBetween(
  WorldState state,
  String a,
  String b,
  int delta,
) {
  return _changeRelationBetween(state, a, b, delta);
}

WorldState _changeRelationBetween(
  WorldState state,
  String a,
  String b,
  int delta,
) {
  final key = relationKey(a, b);
  final value = (relationBetween(state, a, b) + delta).clamp(-100, 100).toInt();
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
) => treatyDecisionBetween(state, state.playerCountryId, other, type);

DiplomaticDecision treatyDecisionBetween(
  WorldState state,
  String proposerId,
  String other,
  TreatyType type,
) {
  final proposer = state.countries[proposerId];
  final target = state.countries[other];
  final threshold = type.relationThreshold;
  if (proposer == null || target == null) {
    return DiplomaticDecision(
      accepted: false,
      score: 0,
      threshold: threshold,
      factors: const [DecisionFactor('Страна не найдена', -100)],
    );
  }
  if (state.wars.any(
    (war) => war.involves(proposerId) && war.involves(other),
  )) {
    return DiplomaticDecision(
      accepted: false,
      score: -100,
      threshold: threshold,
      factors: const [DecisionFactor('Идёт война', -100)],
    );
  }

  final relation = relationWithMemory(
    state,
    proposerId,
    other,
    relationBetween(state, proposerId, other),
  );
  final ratio = proposer.gdp / math.max(target.gdp, 0.1);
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
  if (hasSanctionsBy(state, proposerId, other)) {
    factors.add(const DecisionFactor('Санкции против партнёра', -20));
  }
  if (hasSanctionsBy(state, other, proposerId)) {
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
  factors.add(
    DecisionFactor(
      'Репутация партнёра',
      ((proposer.reputation - 50) / 10).round(),
    ),
  );
  final mood = randomInt(
    state.seed,
    state.day,
    'treaty-decision|$proposerId|$other|${type.code}',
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
  final relationGain = state.ambition == NationalAmbition.regionalLeader
      ? 10
      : 8;
  next = _changeRelation(next, other, relationGain);
  next = adjustTrust(next, other, state.playerCountryId, 2);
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
    '${value > 0 ? '+' : ''}$value. '
    'Делегация стоила ${cost.toStringAsFixed(2)} млрд.',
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
  next = adjustTrust(next, other, state.playerCountryId, 6);
  next = adjustReputation(next, state.playerCountryId, 2);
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
    'Помощь отправлена. Отношения: ${value > 0 ? '+' : ''}$value. '
    'Из казны ушло ${cost.toStringAsFixed(2)} млрд.',
  );
}

/// Сколько дней действует кулдаун публичного осуждения одной страны.
const int condemnCooldownDays = 30;

/// Публичное осуждение: ухудшает отношения и даёт небольшую легитимность.
DiplomacyOutcome condemn(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }

  final key = 'condemn|${state.playerCountryId}|$other';
  final lastDay = state.warningDays[key];
  if (lastDay != null && state.day - lastDay < condemnCooldownDays) {
    return _failure(
      state,
      'Эта страна уже осуждена: подождите ещё '
      '${condemnCooldownDays - (state.day - lastDay)} дн.',
    );
  }
  var next = _spendInfluence(state, 1);
  next = _changeRelation(next, other, -15);
  final player = next.player;
  next = next.copyWith(
    countries: {
      ...next.countries,
      player.id: player.copyWith(
        legitimacy: (player.legitimacy + 2).clamp(0.0, 100.0),
      ),
    },
    warningDays: {...next.warningDays, key: state.day},
  );
  next = adjustGrudge(next, other, state.playerCountryId, 12);
  next = adjustTrust(next, other, state.playerCountryId, -8);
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
    'Отношения с ${_countryName(next, other)}: $value. Легитимность +2.',
  );
}

/// Шанс мирного обмена пленными без войны.
///
/// Чем больше своих пленных мы отдаём за каждого возвращаемого, тем выше
/// шанс согласия. Отношения тоже помогают, но не заменяют равноценный обмен.
int peacetimePowExchangeChance(
  WorldState state,
  String otherId, {
  required double takeFromOther,
  required double giveToOther,
}) {
  final playerId = state.playerCountryId;
  if (otherId == playerId) return 0;
  final ourAvailable = powsHeldBy(state, otherId, origins: {playerId});
  final theirAvailable = powsHeldBy(state, playerId, origins: {otherId});
  final take = takeFromOther.clamp(0.0, ourAvailable);
  final give = giveToOther.clamp(0.0, theirAvailable);
  if (take <= 0.001 && give <= 0.001) return 0;
  final allForAll =
      (take - ourAvailable).abs() <= 0.01 &&
      (give - theirAvailable).abs() <= 0.01;
  if (allForAll) return 100;
  final relation = relationBetween(state, playerId, otherId);
  final ratio = give / math.max(take, 0.01);
  return (ratio * 50 + relation * 0.2 + 20).clamp(0, 95).round();
}

/// Обмен пленными в мирное время.
DiplomacyOutcome proposePeacetimePowExchange(
  WorldState state,
  String otherId, {
  required double takeFromOther,
  required double giveToOther,
}) {
  final playerId = state.playerCountryId;
  if (otherId == playerId) {
    return _failure(state, 'Нельзя обменяться пленными с собой');
  }
  final other = state.countries[otherId];
  if (other == null || other.collapsed) {
    return _failure(state, 'Страна недоступна для обмена');
  }
  if (state.wars.any(
    (war) => war.involves(playerId) && war.involves(otherId),
  )) {
    return _failure(state, 'Идёт война: обмен доступен в штабе войны');
  }

  final ourAvailable = powsHeldBy(state, otherId, origins: {playerId});
  final theirAvailable = powsHeldBy(state, playerId, origins: {otherId});
  final take = takeFromOther.clamp(0.0, ourAvailable);
  final give = giveToOther.clamp(0.0, theirAvailable);
  if (take <= 0.001 && give <= 0.001) {
    return _failure(state, 'Не выбрано количество пленных для обмена');
  }

  final chance = peacetimePowExchangeChance(
    state,
    otherId,
    takeFromOther: take,
    giveToOther: give,
  );
  final accepted =
      random01(
        state.seed,
        state.day,
        'peace-pow-exchange|$playerId|$otherId|$take|$give',
      ) <
      chance / 100;
  if (!accepted) {
    final next = _withNews(
      state,
      title: 'Обмен пленными отклонён',
      body:
          '${_countryName(state, otherId)} отклонила мирный обмен '
          '${take.toStringAsFixed(1)} на ${give.toStringAsFixed(1)} тыс.',
    );
    return _success(
      next,
      '${_countryName(next, otherId)} отклонила обмен '
      '(шанс был $chance%).',
      accepted: false,
    );
  }

  var next = exchangePows(
    state,
    aId: playerId,
    bId: otherId,
    aReceivesFromB: take,
    bReceivesFromA: give,
  );
  next = _withNews(
    next,
    title: 'Обмен пленными',
    body:
        '${_countryName(next, playerId)} и ${_countryName(next, otherId)} '
        'обменялись пленными: ${take.toStringAsFixed(1)} на '
        '${give.toStringAsFixed(1)} тыс. без войны.',
  );
  return _success(
    next,
    'Обмен состоялся: возвращено ${take.toStringAsFixed(1)} наших '
    'и передано ${give.toStringAsFixed(1)} их.',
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
  if (state.wars.any(
    (war) => war.involves(state.playerCountryId) && war.involves(other),
  )) {
    return _failure(state, 'Нельзя заключить договор во время войны');
  }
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
    final relation = _relation(state, other);
    if (relation >= type.relationThreshold - 10) {
      final next = enqueueNote(
        state,
        PendingNote(
          id: 'lift|$other|${state.day}',
          kind: NoteKind.treatyOffer,
          fromCountryId: other,
          day: state.day,
          treatyCode: type.code,
          liftSanctions: true,
          text:
              'Снимите санкции, и мы подпишем '
              '${type.label.toLowerCase()}. Это первый шаг к нормализации.',
        ),
      );
      return _success(
        next,
        '${_countryName(next, other)} готова подписать '
        '${type.label.toLowerCase()} после снятия санкций.',
        accepted: false,
      );
    }
    return _failure(state, 'Сначала отмените санкции против этой страны');
  }
  if (hasSanctionsBy(state, other, state.playerCountryId)) {
    return _failure(state, 'Эта страна ввела санкции против вас');
  }
  if (hasEmbargoBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Сначала снимите эмбарго против этой страны');
  }
  if (hasEmbargoBy(state, other, state.playerCountryId)) {
    return _failure(state, 'Эта страна ввела эмбарго против вас');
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
    // Встречное предложение: если страна не готова к торговому договору,
    // но готова к пакту о ненападении (или наоборот), она предлагает
    // более реалистичный вариант вместо простого отказа.
    TreatyType? counterType;
    if (type == TreatyType.tradeAgreement &&
        relation >= TreatyType.nonAggressionPact.relationThreshold &&
        !hasTreaty(
          state,
          state.playerCountryId,
          other,
          TreatyType.nonAggressionPact,
        )) {
      counterType = TreatyType.nonAggressionPact;
    } else if (type == TreatyType.nonAggressionPact &&
        relation >= TreatyType.tradeAgreement.relationThreshold &&
        !hasTreaty(
          state,
          state.playerCountryId,
          other,
          TreatyType.tradeAgreement,
        )) {
      counterType = TreatyType.tradeAgreement;
    }
    if (counterType != null) {
      final counterDecision = treatyDecision(next, other, counterType);
      if (counterDecision.accepted) {
        next = enqueueNote(
          next,
          PendingNote(
            id: 'counter|$other|${next.day}',
            kind: NoteKind.treatyOffer,
            fromCountryId: other,
            day: next.day,
            treatyCode: counterType.code,
            aidShare: 0.0015,
            text:
                'Мы не готовы к ${type.label.toLowerCase()}, но предлагаем '
                '${counterType.label.toLowerCase()} как первый шаг. '
                'Дополнительная помощь 0,15 % ВВП укрепит договорённость.',
          ),
        );
        next = next.copyWith(
          news: [
            NewsItem(
              day: next.day,
              title: 'Встречное предложение',
              body:
                  '${_countryName(next, other)} предлагает '
                  '${counterType.label.toLowerCase()} вместо '
                  '${type.label.toLowerCase()}.',
              type: 'diplomacy',
              importance: NewsImportance.major,
            ),
            ...next.news,
          ].take(80).toList(growable: false),
        );
        return _success(
          next,
          '${_countryName(next, other)} предлагает '
          '${counterType.label.toLowerCase()} вместо '
          '${type.label.toLowerCase()}.',
          accepted: false,
          decision: decision,
        );
      }
    }
    // Если страна почти согласна, она предлагает не отказ, а условие:
    // небольшую помощь. Это второй раунд переговоров, а не кнопка «нет».
    if (decision.score >= decision.threshold - 12) {
      final aidShare = 0.002;
      next = enqueueNote(
        next,
        PendingNote(
          id: 'aid|$other|${next.day}',
          kind: NoteKind.treatyOffer,
          fromCountryId: other,
          day: next.day,
          treatyCode: type.code,
          aidShare: aidShare,
          text:
              'Мы готовы подписать ${type.label.toLowerCase()}, если вы '
              'направите помощь 0,2 % ВВП. Это снизит риск для нашей стороны.',
        ),
      );
      return _success(
        next,
        '${_countryName(next, other)} готова подписать '
        '${type.label.toLowerCase()} при небольшой помощи.',
        accepted: false,
        decision: decision,
      );
    }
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
  next = adjustReputation(next, state.playerCountryId, 1);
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

/// Предложение договора с пакетом помощи.
///
/// Игрок платит небольшую долю ВВП, чтобы повысить шансы: помощь идёт
/// адресату, отношения растут, после чего рассматривается сам договор.
DiplomacyOutcome proposeTreatyPackage(
  WorldState state,
  String other,
  TreatyType type, {
  double aidShare = 0.001,
  bool liftSanctionsInPackage = false,
}) {
  final target = state.countries[other];
  if (target == null) return _failure(state, 'Страна не найдена');
  final amount = (state.player.gdp * aidShare).clamp(0.001, double.infinity);
  if (state.player.treasury < amount) {
    return _failure(state, 'В казне недостаточно средств для пакета');
  }
  var next = state.copyWith(
    countries: {
      ...state.countries,
      state.playerCountryId: state.player.copyWith(
        treasury: state.player.treasury - amount,
      ),
      other: target.copyWith(treasury: target.treasury + amount),
    },
  );
  if (liftSanctionsInPackage) {
    next = liftSanctionsBetween(next, state.playerCountryId, other);
  }
  next = _changeRelation(next, other, 8);
  next = _withNews(
    next,
    title: 'Пакетное предложение',
    body:
        '${_countryName(next, state.playerCountryId)} направила '
        '${amount.toStringAsFixed(2)} млрд помощи в рамках предложения '
        '«${type.label.toLowerCase()}».',
  );
  return proposeTreaty(next, other, type);
}

/// Предложение договора между двумя странами ИИ.
///
/// Игрок по-прежнему использует `proposeTreaty`, чтобы тратить влияние;
/// этот вариант нужен для самостоятельной дипломатии стран ИИ.
DiplomacyOutcome proposeTreatyBetween(
  WorldState state,
  String proposerId,
  String targetId,
  TreatyType type,
) {
  if (proposerId == targetId) {
    return _failure(state, 'Нельзя заключить договор с собой');
  }
  if (!state.countries.containsKey(proposerId) ||
      !state.countries.containsKey(targetId)) {
    return _failure(state, 'Страна не найдена');
  }
  if (state.wars.any(
    (war) => war.involves(proposerId) && war.involves(targetId),
  )) {
    return _failure(state, 'Нельзя заключить договор во время войны');
  }
  if (type == TreatyType.militaryAlliance || type == TreatyType.economicUnion) {
    return _failure(state, 'Союзы создаются через мировые союзы');
  }
  if (hasTreaty(state, proposerId, targetId, type)) {
    return _failure(state, '${type.label} уже действует');
  }
  if (type == TreatyType.nonAggressionPact &&
      hasTreaty(state, proposerId, targetId, TreatyType.militaryAlliance)) {
    return _failure(state, 'Военный союз уже даёт гарантии');
  }
  if (hasSanctionsBy(state, proposerId, targetId) ||
      hasSanctionsBy(state, targetId, proposerId)) {
    return _failure(state, 'Санкции мешают договору');
  }
  if (hasEmbargoBy(state, proposerId, targetId) ||
      hasEmbargoBy(state, targetId, proposerId)) {
    return _failure(state, 'Эмбарго мешает договору');
  }
  final relation = relationBetween(state, proposerId, targetId);
  if (relation < type.relationThreshold) {
    return _failure(state, 'Нужны отношения не ниже ${type.relationThreshold}');
  }

  final decision = treatyDecisionBetween(state, proposerId, targetId, type);
  if (!decision.accepted) {
    return _success(
      state,
      '${_countryName(state, targetId)} отклонила договор.',
      accepted: false,
      decision: decision,
    );
  }

  final treaty = Treaty.between(
    type,
    proposerId,
    targetId,
    startDay: state.day,
  );
  var next = state.copyWith(treaties: [...state.treaties, treaty]);
  next = _changeRelationBetween(next, proposerId, targetId, 5);
  next = adjustReputation(next, proposerId, 1);
  next = _withNews(
    next,
    title: 'Договор заключён',
    body:
        '${_countryName(next, proposerId)} и '
        '${_countryName(next, targetId)} подписали: '
        '${type.label.toLowerCase()}.',
  );
  return _success(
    next,
    'Подписан договор: ${type.label.toLowerCase()}.',
    decision: decision,
  );
}

/// Продление действующего договора между странами ИИ.
DiplomacyOutcome renewTreatyBetween(
  WorldState state,
  String proposerId,
  String targetId,
  TreatyType type,
) {
  final existing = state.treaties.where(
    (treaty) =>
        treaty.type == type &&
        treaty.involves(proposerId) &&
        treaty.involves(targetId),
  );
  if (existing.isEmpty) {
    return _failure(state, 'Договор не найден');
  }
  final relation = relationBetween(state, proposerId, targetId);
  if (relation < type.relationThreshold) {
    return _failure(state, 'Отношения слишком низкие для продления');
  }
  final decision = treatyDecisionBetween(state, proposerId, targetId, type);
  if (!decision.accepted) {
    return _success(
      state,
      '${_countryName(state, targetId)} отклонила продление.',
      accepted: false,
      decision: decision,
    );
  }
  var next = state.copyWith(
    treaties: [
      for (final treaty in state.treaties)
        if (treaty.type == type &&
            treaty.involves(proposerId) &&
            treaty.involves(targetId))
          Treaty.between(type, proposerId, targetId, startDay: state.day)
        else
          treaty,
    ],
  );
  next = _changeRelationBetween(next, proposerId, targetId, 2);
  return _success(
    next,
    '${type.label} продлён с ${_countryName(next, targetId)}.',
    decision: decision,
  );
}

/// Торг по встречному условию: игрок предлагает меньшую помощь.
///
/// Это второй раунд переговоров: ИИ может согласиться на снижение, если
/// отношения достаточно хорошие, или настоять на исходной сумме.
DiplomacyOutcome counterTreatyOffer(WorldState state, {double factor = 0.6}) {
  final note = state.pendingNote;
  if (note == null || note.kind != NoteKind.treatyOffer) {
    return _failure(state, 'Нет предложения договора');
  }
  if (note.aidShare <= 0) {
    return _failure(state, 'В этом предложении нечего торговать');
  }
  final relation = relationBetween(
    state,
    state.playerCountryId,
    note.fromCountryId,
  );
  final accepted =
      random01(
        state.seed,
        state.day,
        'counter-treaty|${note.fromCountryId}|${note.treatyCode}',
      ) <
      (0.45 + relation / 200).clamp(0.05, 0.95);
  if (!accepted) {
    var next = state.copyWith(
      relations: {
        ...state.relations,
        relationKey(state.playerCountryId, note.fromCountryId): (relation - 1)
            .clamp(-100, 100)
            .toInt(),
      },
    );
    next = _withNews(
      next,
      title: 'Торг отклонён',
      body:
          '${_countryName(next, note.fromCountryId)} настаивает на исходных '
          'условиях сделки.',
    );
    return _success(
      next,
      '${_countryName(next, note.fromCountryId)} не снизила условия.',
      accepted: false,
    );
  }
  final newAid = (note.aidShare * factor).clamp(0.0005, 0.05);
  final updated = PendingNote(
    id: note.id,
    kind: note.kind,
    fromCountryId: note.fromCountryId,
    day: note.day,
    troopsAtBorder: note.troopsAtBorder,
    opposingTroops: note.opposingTroops,
    level: note.level,
    warId: note.warId,
    text:
        'Мы готовы подписать '
        '${TreatyType.fromCode(note.treatyCode)?.label.toLowerCase() ?? 'договор'}, '
        'если помощь составит ${(newAid * 100).toStringAsFixed(2)} % ВВП.',
    treatyCode: note.treatyCode,
    aidShare: newAid,
    liftSanctions: note.liftSanctions,
  );
  final next = state.copyWith(pendingNote: updated);
  return _success(
    next,
    '${_countryName(next, note.fromCountryId)} согласилась на меньшую помощь.',
  );
}

/// Принять входящее предложение договора от ИИ.
DiplomacyOutcome acceptTreatyOffer(WorldState state) {
  final note = state.pendingNote;
  if (note == null || note.kind != NoteKind.treatyOffer) {
    return _failure(state, 'Нет предложения договора');
  }
  final type = TreatyType.fromCode(note.treatyCode);
  if (type == null) {
    return _failure(
      state.copyWith(clearPendingNote: true),
      'Неизвестный тип договора',
    );
  }
  if (state.wars.any(
    (war) =>
        war.involves(note.fromCountryId) && war.involves(state.playerCountryId),
  )) {
    return _failure(
      state.copyWith(clearPendingNote: true),
      'Нельзя заключить договор во время войны',
    );
  }
  if (hasTreaty(state, note.fromCountryId, state.playerCountryId, type)) {
    return _failure(
      state.copyWith(clearPendingNote: true),
      'Этот договор уже действует',
    );
  }

  var next = state.copyWith(clearPendingNote: true);
  final aid = state.player.gdp * note.aidShare;
  if (aid > 0 && state.player.treasury < aid) {
    return _failure(
      state.copyWith(clearPendingNote: true),
      'В казне недостаточно средств для условия сделки',
    );
  }
  if (aid > 0) {
    final other = next.countries[note.fromCountryId];
    if (other != null) {
      next = next.copyWith(
        countries: {
          ...next.countries,
          state.playerCountryId: next.player.copyWith(
            treasury: next.player.treasury - aid,
          ),
          note.fromCountryId: other.copyWith(treasury: other.treasury + aid),
        },
      );
    }
  }
  if (note.liftSanctions) {
    next = liftSanctionsBetween(
      next,
      state.playerCountryId,
      note.fromCountryId,
    );
  }
  next = next.copyWith(
    treaties: [
      ...next.treaties,
      Treaty.between(
        type,
        note.fromCountryId,
        state.playerCountryId,
        startDay: next.day,
      ),
    ],
  );
  next = _changeRelationBetween(
    next,
    note.fromCountryId,
    state.playerCountryId,
    5,
  );
  next = _withNews(
    next,
    title: 'Договор заключён',
    body:
        '${_countryName(next, state.playerCountryId)} и '
        '${_countryName(next, note.fromCountryId)} подписали: '
        '${type.label.toLowerCase()}.',
    importance: NewsImportance.major,
  );
  return _success(
    next,
    'Договор с ${_countryName(next, note.fromCountryId)} заключён.',
  );
}

/// Отклонить входящее предложение договора.
DiplomacyOutcome declineTreatyOffer(WorldState state) {
  final note = state.pendingNote;
  if (note == null || note.kind != NoteKind.treatyOffer) {
    return _failure(state, 'Нет предложения договора');
  }
  var next = state.copyWith(clearPendingNote: true);
  next = _changeRelationBetween(
    next,
    note.fromCountryId,
    state.playerCountryId,
    -2,
  );
  next = _withNews(
    next,
    title: 'Предложение отклонено',
    body:
        '${_countryName(next, note.fromCountryId)} получила отказ '
        'по договору.',
  );
  return _success(
    next,
    'Предложение ${_countryName(next, note.fromCountryId)} отклонено.',
    accepted: false,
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
  next = breakAllianceBetween(next, player.id, other);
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

/// Попросить страну снять санкции против игрока.
///
/// Это не приказ: шанс зависит от отношений, репутации и жёсткости санкций.
/// Попытка стоит 1 очко влияния; отказ не ухудшает отношения.
DiplomacyOutcome requestLiftSanctions(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (state.wars.any(
    (war) => war.involves(state.playerCountryId) && war.involves(other),
  )) {
    return _failure(
      state,
      'Во время войны санкции снимают только мирным договором',
    );
  }
  final active = state.sanctions
      .where(
        (sanction) =>
            sanction.senderId == other &&
            sanction.targetId == state.playerCountryId &&
            sanction.isActiveOn(state.day),
      )
      .toList(growable: false);
  if (active.isEmpty) {
    return _failure(state, 'Эта страна не вводила санкции против вас');
  }
  final severity = active.map((sanction) => sanction.severity).reduce(math.max);
  final chance = _liftRequestChance(state, other, severity);
  var next = _spendInfluence(state, 1);
  final roll = random01(
    next.seed,
    next.day,
    'request-lift-sanctions|${state.playerCountryId}|$other',
  );
  if (roll > chance) {
    next = _changeRelation(next, other, 1);
    return _success(
      next,
      '${_countryName(next, other)} отказалась снимать санкции. '
      'Шанс был ${(chance * 100).round()}%.',
      accepted: false,
    );
  }
  next = liftSanctionsBetween(next, other, state.playerCountryId);
  next = _withNews(
    next,
    title: 'Санкции сняты',
    body:
        '${_countryName(next, other)} сняла санкции против '
        '${_countryName(next, state.playerCountryId)} после переговоров.',
  );
  return _success(
    next,
    '${_countryName(next, other)} согласилась снять санкции.',
  );
}

/// Попросить страну снять эмбарго против игрока.
DiplomacyOutcome requestLiftEmbargo(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (state.wars.any(
    (war) => war.involves(state.playerCountryId) && war.involves(other),
  )) {
    return _failure(
      state,
      'Во время войны эмбарго снимают только мирным договором',
    );
  }
  final active = state.embargoes
      .where(
        (embargo) =>
            embargo.senderId == other &&
            embargo.targetId == state.playerCountryId &&
            embargo.isActiveOn(state.day),
      )
      .toList(growable: false);
  if (active.isEmpty) {
    return _failure(state, 'Эта страна не вводила эмбарго против вас');
  }
  final chance = _liftRequestChance(state, other, 2);
  var next = _spendInfluence(state, 1);
  final roll = random01(
    next.seed,
    next.day,
    'request-lift-embargo|${state.playerCountryId}|$other',
  );
  if (roll > chance) {
    next = _changeRelation(next, other, 1);
    return _success(
      next,
      '${_countryName(next, other)} отказалась снимать эмбарго. '
      'Шанс был ${(chance * 100).round()}%.',
      accepted: false,
    );
  }
  next = liftEmbargoBetween(next, other, state.playerCountryId);
  next = _changeRelation(next, other, 6);
  next = _withNews(
    next,
    title: 'Эмбарго снято',
    body:
        '${_countryName(next, other)} сняла эмбарго против '
        '${_countryName(next, state.playerCountryId)} после переговоров.',
  );
  return _success(
    next,
    '${_countryName(next, other)} согласилась снять эмбарго.',
  );
}

double _liftRequestChance(WorldState state, String other, int severity) {
  final relation = _relation(state, other);
  var chance = relation >= 60
      ? 0.90
      : relation >= 40
      ? 0.75
      : relation >= 20
      ? 0.55
      : relation >= 0
      ? 0.30
      : 0.10;
  chance += (state.player.reputation - 50) / 200;
  chance -= (severity - 1) * 0.08;
  return chance.clamp(0.05, 0.95).toDouble();
}

/// Снять санкции [senderId] против [targetId] без очков влияния.
///
/// Используется ИИ, когда отношения восстановились и санкции стали
/// невыгодны. Игрок снимает санкции через `liftSanctions`.
WorldState liftSanctionsBetween(
  WorldState state,
  String senderId,
  String targetId,
) {
  final next = state.copyWith(
    sanctions: state.sanctions
        .where(
          (sanction) =>
              !(sanction.senderId == senderId && sanction.targetId == targetId),
        )
        .toList(growable: false),
  );
  return _changeRelationBetween(next, senderId, targetId, 8);
}

/// Снять эмбарго [senderId] против [targetId].
WorldState liftEmbargoBetween(
  WorldState state,
  String senderId,
  String targetId,
) {
  return state.copyWith(
    embargoes: state.embargoes
        .where(
          (embargo) =>
              !(embargo.senderId == senderId && embargo.targetId == targetId),
        )
        .toList(growable: false),
  );
}

/// Ввести эмбарго на экспорт своих ресурсов в страну [other].
///
/// Эмбарго — точечная мера: оно бьёт по тем ресурсам, которые экспортирует
/// отправитель, и снижает снабжение цели, не разрывая все торговые связи мира.
DiplomacyOutcome imposeEmbargo(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  final exports = resourceExports(state.playerCountryId, state: state);
  if (exports.isEmpty) {
    return _failure(
      state,
      'У вашей страны нет экспортных ресурсов для эмбарго',
    );
  }
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (hasEmbargoBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Эмбарго против этой страны уже действует');
  }

  final next = _spendInfluence(state, 1);
  return imposeEmbargoBetween(
    next,
    state.playerCountryId,
    other,
    resources: exports.toList(growable: false),
  );
}

/// Эмбарго между двумя странами: используется игроком и ИИ.
DiplomacyOutcome imposeEmbargoBetween(
  WorldState state,
  String senderId,
  String targetId, {
  List<ResourceKind>? resources,
}) {
  if (senderId == targetId) {
    return _failure(state, 'Нельзя ввести эмбарго против себя');
  }
  final sender = state.countries[senderId];
  final target = state.countries[targetId];
  if (sender == null || target == null) {
    return _failure(state, 'Страна не найдена');
  }
  if (sender.collapsed || !sender.sovereign) {
    return _failure(state, 'Страна не может вводить эмбарго');
  }
  final exported = resourceExports(senderId, state: state);
  if (exported.isEmpty) {
    return _failure(state, 'У страны нет экспортных ресурсов');
  }
  final kinds = <ResourceKind>[
    for (final kind in resources ?? exported.toList(growable: false))
      if (exported.contains(kind)) kind,
  ];
  if (kinds.isEmpty) {
    return _failure(state, 'Выбранные ресурсы не экспортируются');
  }
  final targetImports = resourceImports(targetId, state: state);
  if (!kinds.any(targetImports.contains)) {
    return _failure(state, 'Страна не зависит от этих ресурсов');
  }
  if (hasEmbargoBy(state, senderId, targetId)) {
    return _failure(state, 'Эмбарго уже действует');
  }

  var next = state.copyWith(
    embargoes: [
      ...state.embargoes,
      Embargo(
        senderId: senderId,
        targetId: targetId,
        startDay: state.day,
        expiresDay: state.day + 180,
        resourceCodes: [for (final kind in kinds) kind.code],
      ),
    ],
  );
  next = _changeRelationBetween(next, senderId, targetId, -12);
  next = next.copyWith(
    treaties: [
      for (final treaty in next.treaties)
        if (!(treaty.involves(senderId) &&
            treaty.other(senderId) == targetId &&
            (treaty.type == TreatyType.tradeAgreement ||
                treaty.type == TreatyType.economicUnion)))
          treaty,
    ],
  );
  final resourcesLabel = kinds
      .map((kind) => kind.label.toLowerCase())
      .join(', ');
  next = _withNews(
    next,
    title: 'Эмбарго',
    body:
        '${_countryName(next, senderId)} запретила экспорт в '
        '${_countryName(next, targetId)}: $resourcesLabel.',
    importance: NewsImportance.normal,
  );
  return _success(
    next,
    'Эмбарго на $resourcesLabel против ${_countryName(next, targetId)} введено.',
  );
}

/// Снять собственное эмбарго против страны.
DiplomacyOutcome liftEmbargo(WorldState state, String other) {
  final error = _targetError(state, other);
  if (error != null) return _failure(state, error);
  if (state.influence < 1) {
    return _failure(state, 'Недостаточно очков влияния');
  }
  if (!hasEmbargoBy(state, state.playerCountryId, other)) {
    return _failure(state, 'Против этой страны нет вашего эмбарго');
  }

  var next = _spendInfluence(state, 1);
  next = next.copyWith(
    embargoes: next.embargoes
        .where(
          (embargo) =>
              !(embargo.senderId == state.playerCountryId &&
                  embargo.targetId == other),
        )
        .toList(growable: false),
  );
  next = _changeRelation(next, other, 8);
  next = adjustTrust(next, other, state.playerCountryId, 2);
  next = _withNews(
    next,
    title: 'Эмбарго снято',
    body:
        '${_countryName(next, state.playerCountryId)} отменила эмбарго '
        'против ${_countryName(next, other)}.',
  );
  return _success(next, 'Эмбарго против ${_countryName(next, other)} снято.');
}

/// Вклад дипломатии в годовой рост ВВП страны.
double diplomacyGrowthBonus(WorldState state, String countryId) {
  var bonus = 0.0;
  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    final other = treaty.other(countryId);
    if (state.wars.any(
      (war) => war.involves(countryId) && war.involves(other),
    )) {
      continue;
    }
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
  bonus += sanctionGrowthPenalty(state, countryId);
  return bonus.clamp(-0.05, 0.05);
}

/// Вклад санкций (против страны и её собственных) в годовой рост ВВП.
///
/// Возвращает отрицательную долю, например −0.03 = минус 3 п.п. в год.
double sanctionGrowthPenalty(WorldState state, String countryId) {
  var penalty = 0.0;
  for (final sanction in state.sanctions) {
    if (!sanction.isActiveOn(state.day)) continue;
    if (sanction.targetId == countryId) {
      penalty -=
          sanction.severity *
          0.01 *
          resourceSanctionMultiplier(
            state,
            sanction.senderId,
            sanction.targetId,
          );
    }
    if (sanction.senderId == countryId) {
      penalty -= 0.005;
    }
  }
  return penalty;
}

/// Санкции, действующие против страны на текущий день.
List<Sanction> activeSanctionsAgainst(WorldState state, String countryId) {
  return state.sanctions
      .where(
        (sanction) =>
            sanction.targetId == countryId &&
            sanction.senderId != countryId &&
            sanction.isActiveOn(state.day),
      )
      .toList(growable: false);
}

/// Санкции, которые страна ввела против других.
List<Sanction> activeSanctionsBy(WorldState state, String countryId) {
  return state.sanctions
      .where(
        (sanction) =>
            sanction.senderId == countryId &&
            sanction.targetId != countryId &&
            sanction.isActiveOn(state.day),
      )
      .toList(growable: false);
}

/// Один торговый маршрут: партнёр, канал и сумма дохода.
class TradeRoute {
  const TradeRoute({
    required this.partnerId,
    required this.partnerName,
    required this.channel,
    required this.potential,
    required this.actual,
    this.blockedReason,
  });

  final String partnerId;
  final String partnerName;

  /// Договор о торговле, экономический союз или торговый альянс.
  final String channel;

  /// Доход без учёта войн, эмбарго и санкций.
  final double potential;

  /// Фактический доход с учётом блокировок.
  final double actual;

  /// `war`, `embargo`, `sanctions` или null.
  final String? blockedReason;

  bool get blocked => blockedReason != null;

  String get blockedLabel => switch (blockedReason) {
    'war' => 'Война',
    'embargo' => 'Эмбарго',
    'sanctions' => 'Санкции',
    _ => '',
  };
}

/// Расшифровка торговли: потенциальный доход, факт и потери по причинам.
class TradeBreakdown {
  const TradeBreakdown({required this.routes});

  final List<TradeRoute> routes;

  double get potential =>
      routes.fold<double>(0, (sum, route) => sum + route.potential);

  double get actual =>
      routes.fold<double>(0, (sum, route) => sum + route.actual);

  double lossFor(String reason) => routes
      .where((route) => route.blockedReason == reason)
      .fold<double>(0, (sum, route) => sum + route.potential);

  double get sanctionLoss => lossFor('sanctions');
  double get embargoLoss => lossFor('embargo');
  double get warLoss => lossFor('war');
  double get totalLoss => potential - actual;
}

/// Причина блокировки торговли между двумя странами.
String? _tradeBlockReason(WorldState state, String a, String b) {
  if (state.wars.any(
    (war) =>
        war.isAttackerSide(a) && war.isDefenderSide(b) ||
        war.isDefenderSide(a) && war.isAttackerSide(b),
  )) {
    return 'war';
  }
  if (hasEmbargoBy(state, a, b) || hasEmbargoBy(state, b, a)) {
    return 'embargo';
  }
  if (state.sanctions.any(
    (sanction) =>
        sanction.isActiveOn(state.day) &&
        ((sanction.senderId == a && sanction.targetId == b) ||
            (sanction.senderId == b && sanction.targetId == a)),
  )) {
    return 'sanctions';
  }
  return null;
}

final Expando<Map<String, List<RegionState>>> _tradeRegionsByController =
    Expando<Map<String, List<RegionState>>>('tradeRegions');
final Expando<Map<String, double>> _tradeGravityCache =
    Expando<Map<String, double>>('tradeGravity');

Map<String, List<RegionState>> _tradeRegionsIndex(WorldState state) {
  final index = <String, List<RegionState>>{};
  for (final region in state.regions.values) {
    index.putIfAbsent(region.controllerId, () => <RegionState>[]).add(region);
  }
  return index;
}

/// Гравитационный множитель торговли: близость, порты и общая граница.
///
/// Близкие партнёры с морскими портами торгуют заметно активнее, чем
/// далёкие сухопутные страны; общая граница даёт дополнительный импульс.
double _tradeGravity(WorldState state, String a, String b) {
  final cache = _tradeGravityCache[state] ??= <String, double>{};
  final cacheKey = a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
  final cached = cache[cacheKey];
  if (cached != null) return cached;
  final index = _tradeRegionsByController[state] ??= _tradeRegionsIndex(state);
  final regionsA = index[a] ?? const <RegionState>[];
  final regionsB = index[b] ?? const <RegionState>[];
  if (regionsA.isEmpty || regionsB.isEmpty) {
    cache[cacheKey] = 1.0;
    return 1.0;
  }
  RegionState hub(List<RegionState> list) {
    for (final region in list) {
      if (region.isCapital) return region;
    }
    return list.first;
  }

  final distance = regionDistance(hub(regionsA), hub(regionsB));
  final proximity = (1 / (1 + distance * 8)).clamp(0.25, 1.0).toDouble();
  var factor = 0.55 + proximity * 0.55;
  final portsA = countryHasPort(state, a);
  final portsB = countryHasPort(state, b);
  if (portsA && portsB) {
    factor *= 1.2;
  } else if (portsA || portsB) {
    factor *= 1.05;
  } else {
    factor *= 0.85;
  }
  var sharesBorder = false;
  for (final region in regionsA) {
    for (final neighborId in region.neighbors) {
      final neighbor = state.regions[neighborId];
      if (neighbor != null && neighbor.controllerId == b) {
        sharesBorder = true;
        break;
      }
    }
    if (sharesBorder) break;
  }
  if (sharesBorder) factor *= 1.2;
  final result = factor.clamp(0.35, 1.6).toDouble();
  cache[cacheKey] = result;
  return result;
}

/// Полная расшифровка торговых маршрутов страны.
TradeBreakdown tradeBreakdown(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return const TradeBreakdown(routes: []);
  final routes = <TradeRoute>[];
  // Торговля должна быть заметной статьёй дохода, а не сотыми долями
  // процента ВВП: договор даёт около 0.06–0.1% ВВП в год с крупным
  // партнёром, торговый союз — меньше с каждого участника.
  final tradePowerMultiplier =
      countryId == state.playerCountryId &&
          state.ambition == NationalAmbition.tradePower
      ? 1.5
      : 1.0;

  void addRoute(String partnerId, String channel, double coefficient) {
    final partner = state.countries[partnerId];
    if (partner == null || partner.collapsed) return;
    final volume = math.min(country.gdp, partner.gdp) / 365;
    final potential =
        volume *
        coefficient *
        _tradeGravity(state, countryId, partnerId) *
        resourceComplementarity(countryId, partnerId, state: state) *
        tradePowerMultiplier;
    final reason = _tradeBlockReason(state, countryId, partnerId);
    routes.add(
      TradeRoute(
        partnerId: partnerId,
        partnerName: partner.name,
        channel: channel,
        potential: potential,
        actual: reason == null ? potential : 0,
        blockedReason: reason,
      ),
    );
  }

  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    final channel = switch (treaty.type) {
      TreatyType.tradeAgreement => 'Договор о торговле',
      TreatyType.economicUnion => 'Экономический союз',
      _ => null,
    };
    if (channel == null) continue;
    addRoute(
      treaty.other(countryId),
      channel,
      treaty.type == TreatyType.economicUnion ? 0.004 : 0.003,
    );
  }

  for (final alliance in state.alliances) {
    if (alliance.type != AllianceType.trade || !alliance.involves(countryId)) {
      continue;
    }
    for (final partnerId in alliance.members) {
      if (partnerId == countryId) continue;
      addRoute(partnerId, 'Торговый союз', 0.0012);
    }
  }
  return TradeBreakdown(routes: routes);
}

/// Ежедневный доход от торговых связей: договоры и торговые союзы.
double tradeIncome(WorldState state, String countryId) =>
    tradeBreakdown(state, countryId).actual;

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
