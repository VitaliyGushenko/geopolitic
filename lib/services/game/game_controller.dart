import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import 'game_analysis.dart';

export 'game_analysis.dart';

/// Верхнеуровневая функция для расчёта дня в отдельном isolate.
sim.WorldTickResult _advanceWorld(sim.WorldState state) =>
    sim.advanceDay(state);

/// Расчёт дня через компактную JSON-строку, а не через передачу всего
/// WorldState между isolate. Такой обмен быстрее и не блокирует UI.
String _advanceEncoded(String encoded) {
  var state = sim.SaveCodec.decode(jsonDecode(encoded) as Map<String, dynamic>);
  final result = sim.advanceDay(state);
  return jsonEncode({
    'state': sim.SaveCodec.encode(result.state),
    'summary': result.summary?.toJson(),
  });
}

enum BudgetPreset {
  economy('Экономия'),
  social('Социальный курс'),
  war('Военная экономика');

  const BudgetPreset(this.label);

  final String label;
}

class GameController extends ChangeNotifier {
  GameController(this._state) {
    _savedState = _state;
  }

  sim.WorldState _state;
  sim.DaySummary? _lastSummary;
  sim.WorldState? _previousState;
  bool _advancing = false;
  bool _preferIsolate = false;
  int _lastDayMs = 0;
  sim.WorldState? _rankingState;
  sim.WorldRanking? _rankingCache;
  String _rankingSignature = '';
  sim.WorldState? _forecastState;
  List<BudgetForecast>? _forecastCache;
  sim.WorldState? _advisorState;
  List<AdvisorHint>? _advisorCache;
  sim.WorldState? _savedState;

  sim.WorldState get state => _state;

  /// Есть ли изменения после последнего автосохранения.
  bool get hasUnsavedChanges =>
      !identical(_savedState, _state) && _savedState != null;

  void markSaved() {
    _savedState = _state;
    notifyListeners();
  }

  bool get isAdvancing => _advancing;

  /// Время последнего расчёта дня без учёта кадра ожидания.
  int get lastDayMs => _lastDayMs;

  sim.CountryState get country => _state.player;

  sim.GovernmentType get government => _state.player.government;

  double get eliteSupport => _state.player.eliteSupport;

  int? get daysToElection {
    final country = _state.player;
    if (country.government != sim.GovernmentType.democracy) return null;
    return (country.lastElectionDay + 365 - _state.day).clamp(0, 365);
  }

  double politicalActionCost(sim.PoliticalAction action) =>
      sim.politicalActionCost(_state, action);

  sim.PoliticalActionOutcome performPoliticalAction(
    sim.PoliticalAction action,
  ) {
    final outcome = sim.performPoliticalAction(_state, action);
    _state = outcome.state;
    _markOnboardingStep('onboarding-reforms');
    notifyListeners();
    return outcome;
  }

  sim.PoliticalCrisis? get playerCrisis {
    for (final crisis in _state.crises) {
      if (crisis.countryId == _state.playerCountryId) return crisis;
    }
    return null;
  }

  void resolvePlayerCrisis(sim.PoliticalCrisisResponse response) {
    _state = sim.resolvePlayerCrisis(_state, response);
    _markOnboardingStep('onboarding-inbox');
    notifyListeners();
  }

  sim.DaySummary? get lastSummary => _lastSummary;

  /// Состояние до последнего хода — для «Итогов дня».
  sim.WorldState? get previousState => _previousState;

  sim.DaySummary get preview => _previewForPlayer(_state.player);

  sim.DaySummary _previewForPlayer(sim.CountryState player) {
    final id = _state.playerCountryId;
    final tradeRevenue = sim.tradeIncome(_state, id);
    final resourceRevenue = sim.resourceExportIncome(_state, id);
    final occupationRevenue = sim.occupationIncome(_state, id);
    final occupationSpending = sim.occupationUpkeep(_state, id);
    final rebelSpending = sim.rebelLoss(_state, id);
    final difficultyRules = sim.difficultyRulesFor(_state.aiDifficulty);
    return sim.previewCountryDay(
      player,
      _state.config,
      day: _state.day + 1,
      growthBonus:
          sim.diplomacyGrowthBonus(_state, id) -
          sim.intelGrowthPenalty(_state, id) +
          sim.resourceGrowthBonus(_state, id) -
          (player.civilWar ? 0.02 : 0),
      techBonus: sim.diplomacyTechBonus(_state, id),
      stabilityBonus:
          -sim.intelStabilityPenalty(_state, id) -
          sim.warWeariness(_state, id) -
          sim.regionalUnrestPenalty(_state, id) -
          (player.civilWar ? 0.05 : 0) +
          (_state.ambition == sim.NationalAmbition.survival ? 0.01 : 0),
      extraRevenue: occupationRevenue + tradeRevenue + resourceRevenue,
      extraSpending: occupationSpending + rebelSpending,
      tradeRevenue: tradeRevenue,
      resourceRevenue: resourceRevenue,
      occupationRevenue: occupationRevenue,
      occupationSpending: occupationSpending,
      rebelSpending: rebelSpending,
      armyShareCap: _state.wars.any((war) => war.involves(id))
          ? sim.wartimeArmyShare
          : sim.peacetimeArmyShare,
      taxBaseShare: 1 - sim.occupiedGdpShare(_state, id),
      taxMultiplier: difficultyRules.taxMultiplier,
      spendingMultiplier: difficultyRules.spendingMultiplier,
      interestRateDelta: difficultyRules.interestRateDelta,
    );
  }

  /// Эффект изменения бюджета: сравнивает текущий день с гипотетическим.
  BudgetImpact budgetImpactOf(sim.CountryState candidate) {
    final base = preview;
    final changed = _previewForPlayer(candidate);
    return budgetImpact(base, changed);
  }

  /// Прогноз на 1/3/5 лет при текущей политике.
  List<BudgetForecast> get forecast {
    if (identical(_forecastState, _state) && _forecastCache != null) {
      return _forecastCache!;
    }
    _forecastState = _state;
    final id = _state.playerCountryId;
    final tradeRevenue = sim.tradeIncome(_state, id);
    final resourceRevenue = sim.resourceExportIncome(_state, id);
    final occupationRevenue = sim.occupationIncome(_state, id);
    final occupationSpending = sim.occupationUpkeep(_state, id);
    final rebelSpending = sim.rebelLoss(_state, id);
    final difficultyRules = sim.difficultyRulesFor(_state.aiDifficulty);
    _forecastCache = forecastBudget(
      _state.player,
      _state.config,
      growthBonus:
          sim.diplomacyGrowthBonus(_state, id) -
          sim.intelGrowthPenalty(_state, id) +
          sim.resourceGrowthBonus(_state, id) -
          (_state.player.civilWar ? 0.02 : 0),
      techBonus: sim.diplomacyTechBonus(_state, id),
      stabilityBonus:
          -sim.intelStabilityPenalty(_state, id) -
          sim.warWeariness(_state, id) -
          sim.regionalUnrestPenalty(_state, id) -
          (_state.player.civilWar ? 0.05 : 0) +
          (_state.ambition == sim.NationalAmbition.survival ? 0.01 : 0),
      extraRevenue: occupationRevenue + tradeRevenue + resourceRevenue,
      extraSpending: occupationSpending + rebelSpending,
      tradeRevenue: tradeRevenue,
      resourceRevenue: resourceRevenue,
      occupationRevenue: occupationRevenue,
      occupationSpending: occupationSpending,
      rebelSpending: rebelSpending,
      armyShareCap: _state.wars.any((war) => war.involves(id))
          ? sim.wartimeArmyShare
          : sim.peacetimeArmyShare,
      taxBaseShare: 1 - sim.occupiedGdpShare(_state, id),
      taxMultiplier: difficultyRules.taxMultiplier,
      spendingMultiplier: difficultyRules.spendingMultiplier,
      interestRateDelta: difficultyRules.interestRateDelta,
      startDay: _state.day,
    );
    return _forecastCache!;
  }

  void setTaxRate(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(_state.player.copyWith(taxRate: value.clamp(0.15, 0.45)));
  }

  void setMilitaryShare(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(
      _state.player.copyWith(militaryShare: value.clamp(0.01, 0.10)),
    );
  }

  void setSocialShare(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(_state.player.copyWith(socialShare: value.clamp(0.05, 0.25)));
  }

  void setIntelShare(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(_state.player.copyWith(intelShare: value.clamp(0.002, 0.02)));
  }

  void setInfraShare(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(_state.player.copyWith(infraShare: value.clamp(0.01, 0.08)));
  }

  void setResearchShare(double value) {
    _markOnboardingStep('onboarding-budget');
    _updatePlayer(
      _state.player.copyWith(researchShare: value.clamp(0.002, 0.03)),
    );
  }

  void setResearchFocus(sim.ResearchFocus focus) {
    _updatePlayer(_state.player.copyWith(researchFocus: focus));
  }

  /// Меняет состав армии. Изменения стоят денег: перевооружение — не
  /// бесплатный слайдер, а закупка техники и подготовка.
  String setArmyComposition(Map<String, double> values) {
    const branches = ['infantry', 'armor', 'artillery', 'air', 'navy'];
    final total = values.values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return 'Состав армии не может быть пустым';
    final normalized = <String, double>{
      for (final branch in branches)
        branch: ((values[branch] ?? 0) / total).clamp(0.0, 1.0),
    };
    final current = _state.player.armyComposition;
    var delta = 0.0;
    for (final branch in branches) {
      delta += ((normalized[branch] ?? 0) - (current[branch] ?? 0)).abs();
    }
    final cost = _state.player.gdp * 0.0015 * delta;
    if (_state.player.treasury < cost) {
      return 'Недостаточно средств: нужно ${cost.toStringAsFixed(2)} млрд';
    }
    _updatePlayer(
      _state.player.copyWith(
        armyComposition: normalized,
        treasury: _state.player.treasury - cost,
      ),
    );
    return 'Состав армии обновлён за ${cost.toStringAsFixed(2)} млрд';
  }

  void reconstructRegion(String regionId) {
    final outcome = sim.reconstructRegion(_state, regionId);
    _state = outcome.state;
    notifyListeners();
  }

  String suppressRebels(String regionId) {
    final outcome = sim.suppressRebelsFor(
      _state,
      _state.playerCountryId,
      regionId,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome.message;
  }

  void applyBudgetPreset(BudgetPreset preset) {
    _markOnboardingStep('onboarding-budget');
    final country = _state.player;
    final updated = switch (preset) {
      BudgetPreset.economy => country.copyWith(
        taxRate: 0.27,
        militaryShare: 0.015,
        socialShare: 0.10,
        intelShare: 0.004,
        infraShare: 0.05,
        researchShare: 0.02,
      ),
      BudgetPreset.social => country.copyWith(
        taxRate: 0.29,
        militaryShare: 0.02,
        socialShare: 0.18,
        intelShare: 0.005,
        infraShare: 0.04,
        researchShare: 0.012,
      ),
      BudgetPreset.war => country.copyWith(
        taxRate: 0.33,
        militaryShare: 0.06,
        socialShare: 0.08,
        intelShare: 0.012,
        infraShare: 0.02,
        researchShare: 0.008,
      ),
    };
    _updatePlayer(updated);
  }

  int get influence => _state.influence;

  int get maxInfluence => sim.WorldState.maxInfluence;

  sim.PendingEvent? get pendingEvent => _state.pendingEvent;

  sim.PendingPeace? get pendingPeace => _state.pendingPeace;

  sim.PendingNote? get pendingNote => _state.pendingNote;

  /// Сколько ещё писем ждёт ответа после текущего.
  int get queuedNotes => _state.noteQueue.length;

  /// Стоимость гуманитарной помощи и дипломатической делегации.
  double get aidCost => _state.player.gdp * 0.001;

  double get improveRelationsCost => _state.player.gdp * 0.0002;

  int get warJoinInfluenceCost => 1;

  sim.NoteOutcome respondToNote({required bool withdraw}) {
    final outcome = sim.respondToNote(_state, withdraw: withdraw);
    _state = outcome.state;
    _markOnboardingStep('onboarding-inbox');
    notifyListeners();
    return outcome;
  }

  /// Ваши войска у границы страны [other].
  sim.BorderTension borderTensionTo(String other) =>
      sim.borderTension(_state, _state.playerCountryId, other);

  /// Войска страны [other] у вашей границы.
  sim.BorderTension borderTensionFrom(String other) =>
      sim.borderTension(_state, other, _state.playerCountryId);

  void withdrawTroopsFromBorder(String other) {
    _state = sim.playerWithdrawsFromBorder(_state, other);
    notifyListeners();
  }

  List<sim.AiDecisionRecord> aiDecisionsFor(String countryId, {int limit = 4}) {
    final country = _state.countries[countryId];
    final local = country?.recentDecisions ?? const <sim.AiDecisionRecord>[];
    if (local.isNotEmpty) {
      return local.take(limit).toList(growable: false);
    }
    return _state.aiDecisions
        .where((decision) => decision.countryId == countryId)
        .take(limit)
        .toList(growable: false);
  }

  List<sim.AiDecisionRecord> get recentAiDecisions =>
      _state.aiDecisions.take(100).toList(growable: false);

  sim.GameEnd? get gameEnd => _state.gameEnd;

  sim.NewspaperIssue? get newspaperIssue => sim.newspaperIssueFor(_state);

  void markNewspaperRead() {
    _state = sim.markNewspaperRead(_state);
    notifyListeners();
  }

  List<sim.Alliance> get worldAlliances {
    final alliances = [..._state.alliances];
    alliances.sort((a, b) {
      final mineA = a.involves(_state.playerCountryId) ? 0 : 1;
      final mineB = b.involves(_state.playerCountryId) ? 0 : 1;
      if (mineA != mineB) return mineA.compareTo(mineB);
      final byMembers = b.members.length.compareTo(a.members.length);
      if (byMembers != 0) return byMembers;
      return a.name.compareTo(b.name);
    });
    return alliances;
  }

  List<sim.Alliance> get myAlliances => worldAlliances
      .where((alliance) => alliance.involves(_state.playerCountryId))
      .toList(growable: false);

  sim.Alliance? allianceById(String id) => sim.allianceById(_state, id);

  sim.Alliance? get militaryAlliance =>
      sim.militaryAllianceOf(_state, _state.playerCountryId);

  List<sim.AllianceRequest> get pendingAllianceRequests {
    final result = <sim.AllianceRequest>[];
    for (final alliance in _state.alliances) {
      for (final request in alliance.requests) {
        if (request.countryId == _state.playerCountryId ||
            (alliance.involves(_state.playerCountryId) &&
                request.kind == sim.AllianceRequestKind.application &&
                !request.hasVote(_state.playerCountryId))) {
          result.add(request);
        }
      }
    }
    return result;
  }

  String? allianceJoinBlock(String allianceId, String countryId) =>
      sim.allianceJoinBlock(_state, allianceId, countryId);

  int allianceAcceptanceChance(
    String targetId,
    List<String> members,
    sim.AllianceType type,
  ) => sim.allianceAcceptanceChance(_state, targetId, members, type);

  sim.AllianceOutcome createAlliance(
    String targetId,
    sim.AllianceType type,
    String name,
  ) => _applyAlliance(
    sim.createAlliance(_state, _state.playerCountryId, targetId, type, name),
  );

  sim.AllianceOutcome inviteToAlliance(String allianceId, String targetId) =>
      _applyAlliance(
        sim.inviteToAlliance(
          _state,
          allianceId,
          _state.playerCountryId,
          targetId,
        ),
      );

  sim.AllianceOutcome applyToAlliance(String allianceId) => _applyAlliance(
    sim.applyToAlliance(_state, allianceId, _state.playerCountryId),
  );

  sim.AllianceOutcome voteAllianceRequest(
    String allianceId,
    String requestId,
    bool approve,
  ) => _applyAlliance(
    sim.voteAllianceRequest(
      _state,
      allianceId,
      requestId,
      _state.playerCountryId,
      approve,
    ),
  );

  sim.AllianceOutcome acceptAllianceInvite(
    String allianceId,
    String requestId,
  ) => _applyAlliance(sim.acceptAllianceInvite(_state, allianceId, requestId));

  sim.AllianceOutcome declineAllianceInvite(
    String allianceId,
    String requestId,
  ) => _applyAlliance(sim.declineAllianceInvite(_state, allianceId, requestId));

  sim.AllianceOutcome leaveAlliance(String allianceId) => _applyAlliance(
    sim.leaveAlliance(_state, allianceId, _state.playerCountryId),
  );

  sim.WorldRanking get worldRanking {
    if (identical(_rankingState, _state) && _rankingCache != null) {
      return _rankingCache!;
    }
    final signature = _rankingSignatureOf(_state);
    if (_rankingCache != null && signature == _rankingSignature) {
      _rankingState = _state;
      return _rankingCache!;
    }
    _rankingState = _state;
    _rankingSignature = signature;
    _rankingCache = sim.buildWorldRanking(_state);
    return _rankingCache!;
  }

  static String _rankingSignatureOf(sim.WorldState state) {
    final player = state.player;
    return '${state.day}|${state.countries.length}|${state.regions.length}|'
        '${state.treaties.length}|${state.alliances.length}|${state.wars.length}|'
        '${player.gdp}|${player.army}|${player.tech}|${player.stability}';
  }

  sim.CountryScore? get playerScore =>
      worldRanking.scoreOf(_state.playerCountryId);

  sim.WorldState? _aggregateState;
  Map<String, List<sim.RegionState>> _regionsByOwner = const {};
  Map<String, List<sim.RegionState>> _regionsByController = const {};
  Map<String, double> _unrestSum = const {};
  Map<String, int> _unrestCount = const {};
  Map<String, double> _troopsByOwner = const {};
  Map<String, double> _gdpByOwner = const {};

  void _refreshAggregates() {
    if (identical(_aggregateState, _state)) return;
    _aggregateState = _state;
    final byOwner = <String, List<sim.RegionState>>{};
    final byController = <String, List<sim.RegionState>>{};
    final unrestSum = <String, double>{};
    final unrestCount = <String, int>{};
    final troops = <String, double>{};
    final gdp = <String, double>{};
    for (final region in _state.regions.values) {
      byOwner.putIfAbsent(region.ownerId, () => []).add(region);
      byController.putIfAbsent(region.controllerId, () => []).add(region);
      unrestSum[region.ownerId] =
          (unrestSum[region.ownerId] ?? 0) + region.unrest;
      unrestCount[region.ownerId] = (unrestCount[region.ownerId] ?? 0) + 1;
      troops[region.ownerId] = (troops[region.ownerId] ?? 0) + region.troops;
      gdp[region.ownerId] = (gdp[region.ownerId] ?? 0) + region.gdp;
    }
    _regionsByOwner = byOwner;
    _regionsByController = byController;
    _unrestSum = unrestSum;
    _unrestCount = unrestCount;
    _troopsByOwner = troops;
    _gdpByOwner = gdp;
  }

  List<sim.RegionState> regionsOwnedBy(String countryId) {
    _refreshAggregates();
    return _regionsByOwner[countryId] ?? const [];
  }

  List<sim.RegionState> regionsControlledBy(String countryId) {
    _refreshAggregates();
    return _regionsByController[countryId] ?? const [];
  }

  double averageUnrestOf(String countryId) {
    _refreshAggregates();
    final count = _unrestCount[countryId] ?? 0;
    return count == 0 ? 0 : (_unrestSum[countryId] ?? 0) / count;
  }

  double troopsInRegionsOf(String countryId) {
    _refreshAggregates();
    return _troopsByOwner[countryId] ?? 0;
  }

  double regionalGdpOf(String countryId) {
    _refreshAggregates();
    return _gdpByOwner[countryId] ?? 0;
  }

  /// Сводка входящих: сначала то, что требует решения, затем важное.
  List<InboxItem> get inboxItems {
    final items = <InboxItem>[];
    final state = _state;
    final playerId = state.playerCountryId;

    if (state.gameEnd != null && !state.gameEndAcknowledged) {
      items.add(
        const InboxItem(
          id: 'game-end',
          kind: InboxKind.gameEnd,
          priority: InboxPriority.critical,
          title: 'Партия завершена',
          body: 'Подведи итоги и посмотри свой результат.',
          actionLabel: 'Открыть итоги',
        ),
      );
    }
    if (state.pendingPeace != null) {
      items.add(
        InboxItem(
          id: 'peace-offer',
          kind: InboxKind.peace,
          priority: InboxPriority.critical,
          title: 'Мирное предложение',
          body: state.pendingPeace!.text,
          actionLabel: 'Ответить',
        ),
      );
    }
    if (state.pendingNote != null) {
      items.add(
        InboxItem(
          id: 'note',
          kind: InboxKind.note,
          priority: InboxPriority.high,
          title: 'Официальное письмо',
          body: state.pendingNote!.text,
          actionLabel: 'Прочитать',
        ),
      );
    }
    for (final session in state.negotiations) {
      if (!session.isOpen) continue;
      final playerIsResponder = session.responderId == playerId;
      if (!playerIsResponder && !session.aiInitiated) continue;
      final otherId = session.aiInitiated
          ? session.responderId
          : session.initiatorId;
      final other = state.countries[otherId]?.name ?? otherId;
      final title = session.aiInitiated
          ? 'Мирное предложение от $other'
          : session.context == sim.NegotiationContext.ultimatum
          ? 'Ультиматум от $other'
          : 'Переговоры с $other';
      items.add(
        InboxItem(
          id: 'negotiation-${session.id}',
          kind: InboxKind.negotiation,
          priority: session.context == sim.NegotiationContext.ultimatum
              ? InboxPriority.critical
              : InboxPriority.high,
          title: title,
          body:
              '${session.context.label} · раунд ${session.round}/${session.maxRounds} · '
              'до дня ${session.deadlineDay}.',
          actionLabel: 'Открыть',
        ),
      );
    }
    for (final initiative in openInitiatives) {
      final other =
          state.countries[initiative.fromId]?.name ?? initiative.fromId;
      items.add(
        InboxItem(
          id: 'initiative-${initiative.id}',
          kind: InboxKind.initiative,
          priority: initiative.kind == sim.InitiativeKind.demand
              ? InboxPriority.critical
              : InboxPriority.high,
          title: '${initiative.kind.label} от $other',
          body: initiative.body,
          actionLabel: 'Ответить',
        ),
      );
    }
    for (final coalition in coalitionsAgainstPlayer) {
      items.add(
        InboxItem(
          id: 'coalition-${coalition.id}',
          kind: InboxKind.coalition,
          priority: InboxPriority.high,
          title: 'Коалиция против вас',
          body:
              '${coalition.members.length} стран объединились против вас. '
              'Цель — сдерживание.',
          actionLabel: 'Состав',
        ),
      );
    }
    if (state.pendingEvent != null) {
      items.add(
        InboxItem(
          id: 'event',
          kind: InboxKind.event,
          priority: InboxPriority.high,
          title: 'Событие требует решения',
          body: 'Открой событие и выбери вариант ответа.',
          actionLabel: 'Решить',
        ),
      );
    }
    if (newspaperIssue != null) {
      items.add(
        const InboxItem(
          id: 'newspaper',
          kind: InboxKind.newspaper,
          priority: InboxPriority.normal,
          title: 'Свежий номер газеты',
          body: 'Главные события мира за последние дни.',
          actionLabel: 'Читать',
        ),
      );
    }
    final crisis = playerCrisis;
    if (crisis != null) {
      items.add(
        InboxItem(
          id: 'crisis',
          kind: InboxKind.crisis,
          priority: InboxPriority.critical,
          title: 'Политический кризис',
          body:
              '${crisis.cause.label}. Серьёзность ${politicalCrisisSeverity(playerId).round()}/100.',
          actionLabel: 'Реагировать',
        ),
      );
    }
    final election = daysToElection;
    if (election != null && election <= 60) {
      items.add(
        InboxItem(
          id: 'election',
          kind: InboxKind.election,
          priority: InboxPriority.high,
          title: 'Скоро выборы',
          body:
              'До выборов $election дн. Легитимность ${_state.player.legitimacy.toStringAsFixed(0)}, '
              'поддержка элит ${_state.player.eliteSupport.toStringAsFixed(0)}.',
          actionLabel: 'Политика',
        ),
      );
    }
    for (final war in activeWars) {
      final enemy = state.countries[war.opponentLeaderOf(playerId)];
      items.add(
        InboxItem(
          id: 'war-${war.id}',
          kind: InboxKind.war,
          priority: InboxPriority.high,
          title: 'Война с ${enemy?.name ?? war.opponentLeaderOf(playerId)}',
          body:
              'Счёт ${warScore(war.id)}, снабжение ${sim.warSupplyFor(state, war, playerId).round()}%, '
              'мораль ${sim.warMoraleFor(state, war, playerId).round()}%.',
          actionLabel: 'Штаб',
        ),
      );
    }
    final requests = pendingAllianceRequests;
    if (requests.isNotEmpty) {
      items.add(
        InboxItem(
          id: 'alliance-requests',
          kind: InboxKind.alliance,
          priority: InboxPriority.normal,
          title: 'Заявки и голосования союзов',
          body: 'Ожидают решения: ${requests.length}.',
          actionLabel: 'Союзы',
        ),
      );
    }
    final unrest = averageUnrestOf(playerId);
    if (unrest >= 55) {
      items.add(
        InboxItem(
          id: 'unrest',
          kind: InboxKind.unrest,
          priority: InboxPriority.normal,
          title: 'Высокое недовольство',
          body:
              'Среднее по регионам ${unrest.round()}%. Возможен сепаратизм и кризис.',
          actionLabel: 'Экономика',
        ),
      );
    }
    final previewNow = preview;
    if (previewNow.balance < 0) {
      items.add(
        InboxItem(
          id: 'deficit',
          kind: InboxKind.economy,
          priority: InboxPriority.normal,
          title: 'Дефицит бюджета',
          body:
              'Минус ${previewNow.balance.abs().toStringAsFixed(2)} млрд в день. Долг растёт.',
          actionLabel: 'Бюджет',
        ),
      );
    }
    if (state.day < 7 && !onboardingComplete) {
      items.add(
        InboxItem(
          id: 'onboarding',
          kind: InboxKind.onboarding,
          priority: InboxPriority.low,
          title: 'Чек-лист первой недели',
          body:
              'Выполнено $onboardingCompletedCount из '
              '${onboardingStepIds.length} шагов. '
              'Открой список, чтобы увидеть, что осталось.',
          actionLabel: 'Открыть',
        ),
      );
    }
    items.sort((a, b) => a.priority.index.compareTo(b.priority.index));
    return items;
  }

  int get inboxActionCount =>
      inboxItems.where((item) => item.requiresAction).length;

  sim.AmbitionResult get ambitionResult =>
      sim.evaluateAmbition(_state, worldRanking);

  sim.AmbitionProgress get ambitionProgress =>
      sim.ambitionProgress(_state, worldRanking);

  /// Ожидаемая реакция фракций на бюджет [candidate] относительно текущего.
  ///
  /// Это именно прогноз направления, а не точная формула дня: он нужен,
  /// чтобы игрок видел политическую цену слайдера до применения.
  List<FactionReaction> factionReactionOf(sim.CountryState candidate) {
    final base = _state.player;
    double clamp(double value) => value.clamp(0.0, 100.0);
    final taxDelta = candidate.taxRate - base.taxRate;
    final militaryDelta = candidate.militaryShare - base.militaryShare;
    final socialDelta = candidate.socialShare - base.socialShare;
    final infraDelta = candidate.infraShare - base.infraShare;
    final researchDelta = candidate.researchShare - base.researchShare;
    final army = sim.factionSupport(base, 'army');
    final business = sim.factionSupport(base, 'business');
    final society = sim.factionSupport(base, 'society');
    final regions = sim.factionSupport(base, 'regions');
    return [
      FactionReaction(
        name: 'Армия',
        before: army,
        after: clamp(
          army + militaryDelta * 500 - socialDelta * 150 - taxDelta * 80,
        ),
      ),
      FactionReaction(
        name: 'Бизнес',
        before: business,
        after: clamp(
          business - taxDelta * 300 + infraDelta * 300 + researchDelta * 200,
        ),
      ),
      FactionReaction(
        name: 'Общество',
        before: society,
        after: clamp(society + socialDelta * 500 - taxDelta * 150),
      ),
      FactionReaction(
        name: 'Регионы',
        before: regions,
        after: clamp(regions + infraDelta * 400 + socialDelta * 150),
      ),
    ];
  }

  bool get canFinishEarly => sim.canFinishGameEarly(_state);

  void finishGameEarly() {
    _state = sim.finishGameEarly(_state);
    notifyListeners();
  }

  void acknowledgeGameEnd() {
    _state = sim.acknowledgeGameEnd(_state);
    notifyListeners();
  }

  sim.GameEvent? get pendingEventDefinition {
    final pending = _state.pendingEvent;
    if (pending == null) return null;
    return sim.eventById(pending.eventId);
  }

  void resolveEvent(int choiceIndex) {
    _state = sim.resolveEvent(_state, choiceIndex);
    _markOnboardingStep('onboarding-inbox');
    notifyListeners();
  }

  sim.PeaceOutcome acceptPeaceOffer() =>
      _applyPeace(sim.acceptAiPeaceOffer(_state));

  sim.PeaceOutcome counterPeaceOffer(
    sim.PeaceOffer offer, {
    List<String>? regionIds,
    List<String>? giveRegionIds,
  }) => _applyPeace(
    sim.counterPeaceOffer(
      _state,
      offer,
      selectedRegionIds: regionIds,
      giveRegionIds: giveRegionIds,
    ),
  );

  List<sim.RegionState> exchangeableOwnRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.exchangeableOwnRegions(_state, war);
  }

  List<sim.RegionState> exchangeableRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.exchangeableRegions(_state, war);
  }

  List<sim.RegionState> exchangeableRegionsWith(String otherId) =>
      sim.exchangeableRegionsWith(_state, otherId);

  List<sim.RegionState> exchangeableOwnRegionsWith(String otherId) =>
      sim.exchangeableOwnRegionsWith(_state, otherId);

  /// Занятые нами регионы противника, которые ещё не закреплены.
  /// Показываются в торге, но выбрать их нельзя.
  List<sim.RegionState> blockedExchangeRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.blockedExchangeRegions(_state, war);
  }

  sim.PeaceOutcome proposeRegionExchange(
    String warId,
    List<String> regionIds,
  ) => _applyPeace(sim.proposeRegionExchange(_state, warId, regionIds));

  /// Обмен регионами с уступками с обеих сторон.
  sim.PeaceOutcome proposePeaceExchange(
    String warId, {
    required List<String> demandRegionIds,
    required List<String> giveRegionIds,
  }) => _applyPeace(
    sim.proposePeace(
      _state,
      warId,
      sim.PeaceOffer.regionExchange,
      selectedRegionIds: demandRegionIds,
      giveRegionIds: giveRegionIds,
    ),
  );

  /// Сколько наших пленных держит противник в этой войне.
  double powsHeldByEnemy(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    final enemy = war.opponentLeaderOf(_state.playerCountryId);
    return sim.powsHeldBy(_state, enemy, origins: {_state.playerCountryId});
  }

  /// Сколько пленных противника держим мы.
  double powsHeldByPlayer(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    final enemy = war.opponentLeaderOf(_state.playerCountryId);
    return sim.powsHeldBy(_state, _state.playerCountryId, origins: {enemy});
  }

  /// Предлагает обмен пленными: сколько наших вернуть и сколько их отдать.
  sim.PeaceOutcome proposePowExchange(
    String warId, {
    required double takeFromEnemy,
    required double giveToEnemy,
  }) => _applyPeace(
    sim.proposePeace(
      _state,
      warId,
      sim.PeaceOffer.prisonerExchange,
      powFromEnemy: takeFromEnemy,
      powFromUs: giveToEnemy,
    ),
  );

  /// Сколько наших пленных держит страна [otherId].
  double powsHeldByCountry(String otherId) =>
      sim.powsHeldBy(_state, otherId, origins: {_state.playerCountryId});

  /// Сколько пленных страны [otherId] держим мы.
  double powsHeldByPlayerFrom(String otherId) =>
      sim.powsHeldBy(_state, _state.playerCountryId, origins: {otherId});

  int peacetimePowExchangeChanceFor(
    String otherId, {
    required double takeFromOther,
    required double giveToOther,
  }) => sim.peacetimePowExchangeChance(
    _state,
    otherId,
    takeFromOther: takeFromOther,
    giveToOther: giveToOther,
  );

  sim.DiplomacyOutcome proposePeacetimePowExchange(
    String otherId, {
    required double takeFromOther,
    required double giveToOther,
  }) => _applyDiplomacy(
    sim.proposePeacetimePowExchange(
      _state,
      otherId,
      takeFromOther: takeFromOther,
      giveToOther: giveToOther,
    ),
  );

  void rejectPeaceOffer() {
    _state = sim.rejectAiPeaceOffer(_state);
    notifyListeners();
  }

  void completeTutorial() {
    if (_state.tutorialDone) return;
    _state = _state.copyWith(tutorialDone: true);
    notifyListeners();
  }

  bool hasSeenHint(String id) => _state.seenHints.contains(id);

  void markHintSeen(String id) {
    if (_state.seenHints.contains(id)) return;
    _state = _state.copyWith(seenHints: [..._state.seenHints, id]);
    notifyListeners();
  }

  static const onboardingStepIds = [
    'onboarding-budget',
    'onboarding-diplomacy',
    'onboarding-trade',
    'onboarding-army',
    'onboarding-inbox',
    'onboarding-reforms',
    'onboarding-day',
  ];

  bool hasOnboardingStep(String id) => _state.seenHints.contains(id);

  int get onboardingCompletedCount =>
      onboardingStepIds.where((id) => _state.seenHints.contains(id)).length;

  bool get onboardingComplete =>
      onboardingCompletedCount == onboardingStepIds.length;

  /// Отмечает шаг первой недели. Не уведомляет слушателей: вызывается из
  /// методов, которые сами меняют состояние и делают notifyListeners.
  void _markOnboardingStep(String id) {
    if (_state.seenHints.contains(id)) return;
    _state = _state.copyWith(seenHints: [..._state.seenHints, id]);
  }

  /// Ищет страну или войну, к которой относится новость.
  NewsLink? newsLinkFor(sim.NewsItem item) {
    final text = '${item.title} ${item.body} ${item.cause}';
    for (final war in _state.wars) {
      final attacker = _state.countries[war.attackerId];
      final defender = _state.countries[war.defenderId];
      if (attacker == null || defender == null) continue;
      final attackerMentioned =
          text.contains(attacker.name) || text.contains(attacker.id);
      final defenderMentioned =
          text.contains(defender.name) || text.contains(defender.id);
      if (attackerMentioned && defenderMentioned) {
        return NewsLink(
          warId: war.id,
          label: 'Война: ${attacker.name} — ${defender.name}',
        );
      }
    }
    final playerId = _state.playerCountryId;
    final countries =
        _state.countries.values
            .where((country) => !country.collapsed && country.name.length >= 3)
            .toList(growable: false)
          ..sort((a, b) => b.name.length.compareTo(a.name.length));
    final ordered = [
      for (final country in countries)
        if (country.id != playerId) country,
      for (final country in countries)
        if (country.id == playerId) country,
    ];
    for (final country in ordered) {
      if (text.contains(country.name) || text.contains(country.id)) {
        return NewsLink(
          countryId: country.id,
          label: 'Страна: ${country.name}',
        );
      }
    }
    return null;
  }

  /// Одна следующая рекомендация для карты.
  ///
  /// Возвращает только верхнюю рекомендацию. Если игрок скрыл её, карточка
  /// не показывается до следующего дня, но полный список остаётся доступен
  /// в шторке советника.
  AdvisorHint? get advisorHint {
    final hints = advisorHints;
    if (hints.isEmpty) return null;
    final hint = hints.first;
    if (_state.seenHints.contains('advisor:${hint.title}')) return null;
    return hint;
  }

  /// Полный список актуальных рекомендаций, отсортированный по срочности.
  ///
  /// Советник оценивает не только бюджет, но и последствия прошедшего дня:
  /// падение казны из-за событий, санкции, заблокированную торговлю,
  /// недовольство, долг, армию и снабжение.
  List<AdvisorHint> get advisorHints {
    if (identical(_advisorState, _state) && _advisorCache != null) {
      return _advisorCache!;
    }
    _advisorState = _state;
    final result = _buildAdvisorHints();
    _advisorCache = result;
    return result;
  }

  List<AdvisorHint> _buildAdvisorHints() {
    if (_state.gameEnd != null) return const [];
    final hints = <AdvisorHint>[];
    final playerId = _state.playerCountryId;
    final p = _state.player;
    final preview = this.preview;
    final last = _lastSummary;
    final actualDelta = last != null && last.hasReconciliation
        ? last.treasuryChange
        : null;
    final postTotal = last == null
        ? 0.0
        : last.postDayLines.fold<double>(0, (sum, line) => sum + line.amount);
    final sanctions = sim.activeSanctionsAgainst(_state, playerId);
    final ownSanctions = sim.activeSanctionsBy(_state, playerId);
    final trade = sim.tradeBreakdown(_state, playerId);
    final resourceExport = sim.resourceExportBreakdown(_state, playerId);
    final sanctionPenalty = sim.sanctionGrowthPenalty(_state, playerId);
    final unrest = averageUnrestOf(playerId);
    final security = resourceSecurityOf(playerId);
    final interestBurden = preview.revenue > 0
        ? preview.interest / preview.revenue
        : 0.0;
    final recruit = armyRecruitPlan;
    final blockade = sim.blockadeAgainst(_state, playerId);

    final pendingDecisions = inboxItems.where(
      (item) =>
          item.requiresAction &&
          item.kind != InboxKind.war &&
          item.kind != InboxKind.crisis &&
          item.kind != InboxKind.election,
    );
    if (pendingDecisions.isNotEmpty) {
      hints.add(
        AdvisorHint(
          id: 'pending_decisions',
          title: 'Есть решения',
          body:
              'Письма, события или переговоры ждут ответа. '
              'Пропущенное решение может стоить стабильности.',
          actionLabel: 'Открыть входящие',
          action: AdvisorAction.inbox,
          severity: AdvisorSeverity.warning,
          metric: '${pendingDecisions.length} ждут ответа',
          details: [for (final item in pendingDecisions.take(3)) item.title],
        ),
      );
    }

    if (activeWars.isNotEmpty) {
      final weariness = sim.warWeariness(_state, playerId);
      hints.add(
        AdvisorHint(
          id: 'war',
          title: 'Идёт война',
          body:
              'Проверь фронты, снабжение и мораль. '
              'Иногда выгоднее начать переговоры, чем ждать истощения.',
          actionLabel: 'В штаб войны',
          action: AdvisorAction.war,
          severity: AdvisorSeverity.warning,
          metric: '${activeWars.length} войн(ы)',
          details: [
            if (weariness.abs() > 0.0001)
              'Усталость от войны: −${weariness.toStringAsFixed(1)} к стабильности в день',
            'Армия: ${_advisorNumber(p.army)} тыс. · резерв: ${_advisorNumber(armyReserve)} тыс.',
          ],
        ),
      );
    }

    if (playerCrisis != null) {
      hints.add(
        const AdvisorHint(
          id: 'political_crisis',
          title: 'Политический кризис',
          body:
              'Кризис снижает стабильность и доходы. '
              'Выбери ответ: реформы, сила или уступки.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.critical,
          details: [
            'Без ответа кризис продолжит давить на легитимность и экономику.',
          ],
        ),
      );
    }

    final lowTreasury =
        p.treasury <= p.gdp * 0.004 ||
        (actualDelta != null && p.treasury + actualDelta * 7 <= 0);
    if (lowTreasury) {
      hints.add(
        AdvisorHint(
          id: 'treasury_low',
          title: 'Казна на исходе',
          body:
              'Денег хватит меньше чем на неделю привычных расходов. '
              'Сократи расходы, подними доходы или проверь, что списывает казну.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.critical,
          metric:
              '${_advisorMoney(p.treasury)} · ${_advisorMoney(preview.treasuryChangeFromEconomy)}/день',
          details: [
            'Долг: ${_advisorMoney(p.debt)} '
                '(${(p.debtRatio * 100).toStringAsFixed(0)}% ВВП)',
            if (preview.balance < 0)
              'Дефицит бюджета: ${_advisorMoney(preview.balance)} в день',
          ],
        ),
      );
    }

    if (actualDelta != null && actualDelta < 0 && preview.balance > 0) {
      hints.add(
        AdvisorHint(
          id: 'treasury_after_day',
          title: 'Баланс плюс, а казна уменьшилась',
          body:
              'Бюджет рассчитан с профицитом, но после него деньги списали '
              'события, войны, пленные, приказы армии или политика.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.warning,
          metric: '${_advisorMoney(actualDelta)} за день',
          details: [
            'Операционный баланс: +${_advisorMoney(preview.balance)}',
            if (postTotal.abs() > 0.0001)
              'После расчёта: ${_advisorMoney(postTotal)}',
            if (last != null && last.debtRepaid > 0)
              'На погашение долга ушло ${_advisorMoney(last.debtRepaid)}',
            'Открой «Расшифровку экономики» в итогах дня, чтобы увидеть статьи.',
          ],
        ),
      );
    }

    if (preview.balance < 0) {
      hints.add(
        AdvisorHint(
          id: 'budget_deficit',
          title: 'Дефицит бюджета',
          body: 'Расходы больше доходов. Сначала тратится казна, затем растёт долг.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.warning,
          metric: '${_advisorMoney(preview.balance)}/день',
          details: [
            'Доходы: ${_advisorMoney(preview.revenue)} · расходы: ${_advisorMoney(preview.totalSpending)}',
            if (p.debtRatio > 0.5)
              'Долг уже ${(p.debtRatio * 100).toStringAsFixed(0)}% ВВП',
          ],
        ),
      );
    }

    if (p.debtRatio > 0.8 || interestBurden > 0.18) {
      hints.add(
        AdvisorHint(
          id: 'debt_burden',
          title: 'Долговая нагрузка',
          body:
              'Проценты съедают заметную часть доходов. '
              'Сократи расходы или направь профицит на долг.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.warning,
          metric: '${(p.debtRatio * 100).toStringAsFixed(0)}% ВВП',
          details: [
            'Долг: ${_advisorMoney(p.debt)}',
            'Проценты: ${_advisorMoney(preview.interest)} в день '
                '(${(interestBurden * 100).toStringAsFixed(0)}% доходов)',
          ],
        ),
      );
    }

    if (sanctions.isNotEmpty) {
      final heavy = sanctionPenalty <= -0.015 || sanctions.length >= 3;
      hints.add(
        AdvisorHint(
          id: 'sanctions',
          title: 'Санкции против страны',
          body:
              'Санкции замедляют рост ВВП и блокируют торговые маршруты. '
              'Попробуй снять их через переговоры или найти новых партнёров.',
          actionLabel: 'Открыть дипломатию',
          action: AdvisorAction.diplomacy,
          severity: heavy ? AdvisorSeverity.warning : AdvisorSeverity.advice,
          metric:
              '${sanctions.length} · рост ${(sanctionPenalty * 100).toStringAsFixed(1)} п.п.',
          details: [
            for (final sanction in sanctions.take(3))
              '• ${_state.countries[sanction.senderId]?.name ?? sanction.senderId}: '
                  'уровень ${sanction.severity}',
            if (trade.sanctionLoss > 0)
              'Потери торговли: ${_advisorMoney(trade.sanctionLoss)} в день',
          ],
        ),
      );
    }

    if (trade.totalLoss > 0.0001) {
      hints.add(
        AdvisorHint(
          id: 'trade_blocked',
          title: 'Торговые маршруты заблокированы',
          body:
              'Часть договоров не приносит доход из-за войн, эмбарго или санкций. '
              'Проверь, какие маршруты можно восстановить.',
          actionLabel: 'Открыть дипломатию',
          action: AdvisorAction.diplomacy,
          severity: AdvisorSeverity.advice,
          metric: '−${_advisorMoney(trade.totalLoss)}/день',
          details: [
            if (trade.sanctionLoss > 0)
              'Санкции: −${_advisorMoney(trade.sanctionLoss)}',
            if (trade.embargoLoss > 0)
              'Эмбарго: −${_advisorMoney(trade.embargoLoss)}',
            if (trade.warLoss > 0) 'Войны: −${_advisorMoney(trade.warLoss)}',
            'Фактический торговый доход: ${_advisorMoney(trade.actual)} в день',
          ],
        ),
      );
    }

    final partnerlessExports = resourceExport.streams
        .where((stream) => stream.partners == 0)
        .toList(growable: false);
    if (resourceExport.total > 0.0001 && partnerlessExports.isNotEmpty) {
      hints.add(
        AdvisorHint(
          id: 'resource_exports',
          title: 'Ресурсы продаются без партнёров',
          body:
              'Часть экспорта идёт только на мировой рынок. '
              'Торговые договоры и союзы повышают доход от ресурсов.',
          actionLabel: 'Открыть дипломатию',
          action: AdvisorAction.diplomacy,
          severity: AdvisorSeverity.advice,
          metric: '+${_advisorMoney(resourceExport.total)}/день',
          details: [
            for (final stream in partnerlessExports.take(3))
              '${stream.kind.label}: +${_advisorMoney(stream.income)} без партнёров',
            'Каждый активный партнёр добавляет к экспорту этого ресурса до +8%.',
          ],
        ),
      );
    }

    if (ownSanctions.isNotEmpty) {
      hints.add(
        AdvisorHint(
          id: 'own_sanctions',
          title: 'Ваши санкции бьют и по вам',
          body:
              'Каждые собственные санкции немного замедляют вашу экономику. '
              'Если выгода уже получена, их можно снять.',
          actionLabel: 'Открыть дипломатию',
          action: AdvisorAction.diplomacy,
          severity: AdvisorSeverity.advice,
          metric: '${ownSanctions.length} санкций',
          details: [
            'Штраф к росту ВВП: '
                '${(ownSanctions.length * 0.5).toStringAsFixed(1)} п.п. в год',
          ],
        ),
      );
    }

    if (unrest >= 55) {
      hints.add(
        AdvisorHint(
          id: 'unrest',
          title: 'Недовольство регионов',
          body:
              'Это риск сепаратизма, восстаний и политического кризиса. '
              'Помогают социальные расходы, развитие регионов и порядок.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.warning,
          metric: '${unrest.round()}%',
          details: [
            'Стабильность: ${p.stability.toStringAsFixed(0)}',
            'Социальные расходы: ${(p.socialShare * 100).toStringAsFixed(1)}% ВВП',
          ],
        ),
      );
    }

    if (p.stability < 40) {
      hints.add(
        AdvisorHint(
          id: 'stability_low',
          title: 'Стабильность падает',
          body:
              'Низкая стабильность снижает доходы и повышает риск переворота.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.critical,
          metric: p.stability.toStringAsFixed(0),
          details: [
            'Легитимность: ${p.legitimacy.toStringAsFixed(0)} · '
                'элиты: ${p.eliteSupport.toStringAsFixed(0)}',
            if (p.corruption > 45)
              'Коррупция: ${p.corruption.toStringAsFixed(0)}',
          ],
        ),
      );
    }

    if (p.legitimacy < 30) {
      hints.add(
        AdvisorHint(
          id: 'legitimacy_low',
          title: 'Низкая легитимность',
          body:
              'Власть теряет опору. Реформы, социальные расходы и успехи '
              'в экономике повышают легитимность.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.warning,
          metric: p.legitimacy.toStringAsFixed(0),
          details: [
            'Стабильность: ${p.stability.toStringAsFixed(0)}',
            'Высокие налоги и слабая социальная политика ускоряют падение.',
          ],
        ),
      );
    }

    if (p.corruption > 55) {
      hints.add(
        AdvisorHint(
          id: 'corruption',
          title: 'Высокая коррупция',
          body: 'Коррупция снижает доходы и подрывает легитимность.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.advice,
          metric: p.corruption.toStringAsFixed(0),
          details: ['Каждый день коррупция уменьшает собираемость налогов.'],
        ),
      );
    }

    if (p.inflation > 12) {
      hints.add(
        AdvisorHint(
          id: 'inflation',
          title: 'Высокая инфляция',
          body:
              'Инфляция ухудшает уровень жизни и стабильность. '
              'Помогает сбалансированный бюджет и снижение дефицита.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.warning,
          metric: '${p.inflation.toStringAsFixed(1)}%',
          details: [
            'Ориентир: 2–8% в год.',
            if (preview.balance < 0)
              'Дефицит: ${_advisorMoney(preview.balance)} в день',
          ],
        ),
      );
    }

    if (p.unemployment > 12) {
      hints.add(
        AdvisorHint(
          id: 'unemployment',
          title: 'Высокая безработица',
          body:
              'Безработица давит на стабильность и легитимность. '
              'Помогают инфраструктура, социальные программы и рост экономики.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.warning,
          metric: '${p.unemployment.toStringAsFixed(1)}%',
          details: [
            'Инфраструктура: ${p.infrastructure.toStringAsFixed(0)}',
            'Социальные расходы: ${(p.socialShare * 100).toStringAsFixed(1)}% ВВП',
          ],
        ),
      );
    }

    if (p.inequality > 0.55) {
      hints.add(
        AdvisorHint(
          id: 'inequality',
          title: 'Растёт неравенство',
          body: 'Сильное неравенство снижает стабильность и доверие к власти.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.advice,
          metric: '${(p.inequality * 100).toStringAsFixed(0)}%',
          details: [
            'Смягчить эффект помогают социальные расходы и низкая инфляция.',
          ],
        ),
      );
    }

    if (p.taxRate > 0.35 && (p.stability < 55 || p.legitimacy < 50)) {
      hints.add(
        AdvisorHint(
          id: 'tax_pressure',
          title: 'Высокие налоги давят на общество',
          body:
              'Ставка выше 35% ВВП даёт деньги, но ускоряет падение '
              'стабильности и легитимности.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.advice,
          metric: '${(p.taxRate * 100).toStringAsFixed(0)}% ВВП',
          details: [
            'Можно сократить второстепенные расходы вместо роста налогов.',
          ],
        ),
      );
    }

    if (p.socialShare < 0.08) {
      hints.add(
        const AdvisorHint(
          id: 'social_low',
          title: 'Мало социальных расходов',
          body:
              'При социальных расходах ниже 8% ВВП растёт недовольство, '
              'падает легитимность и ускоряется коррупция.',
          actionLabel: 'Открыть бюджет',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.advice,
          details: [
            'Социальная сфера — не только благосостояние, но и устойчивость власти.',
          ],
        ),
      );
    }

    if (blockade != null) {
      hints.add(
        AdvisorHint(
          id: 'blockade',
          title: 'Морская блокада',
          body:
              'Противник блокирует морские поставки. Снабжение и торговля '
              'будут падать, пока блокада действует.',
          actionLabel: 'В штаб войны',
          action: AdvisorAction.war,
          severity: AdvisorSeverity.warning,
          metric: '−${blockade.supplyLossPercent}% снабжения',
          details: [
            'Блокирует: ${_state.countries[blockade.enemyId]?.name ?? blockade.enemyId}',
            'Ослабь флот противника или заверши войну переговорами.',
          ],
        ),
      );
    }

    if (security < 0.7) {
      hints.add(
        AdvisorHint(
          id: 'resource_security',
          title: 'Снабжение под угрозой',
          body:
              'Зависимость от импорта высокая. Проверь поставки, эмбарго '
              'и торговые договоры.',
          actionLabel: 'Открыть ресурсы',
          action: AdvisorAction.resources,
          severity: AdvisorSeverity.warning,
          metric: '${(security * 100).round()}%',
          details: [
            'Низкое снабжение замедляет рост ВВП и ослабляет армию.',
            'Торговые договоры и союзы повышают устойчивость поставок.',
          ],
        ),
      );
    }

    final peaceArmyTarget = p.population * 1.1;
    if (activeWars.isEmpty &&
        recruit.maxThousands > 0 &&
        p.army < peaceArmyTarget) {
      hints.add(
        AdvisorHint(
          id: 'army_low',
          title: 'Армия меньше мирного ориентира',
          body: 'Слабая армия повышает риск нападения и снижает вес в переговорах.',
          actionLabel: 'Открыть страну',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.advice,
          metric: '${_advisorNumber(p.army)} тыс.',
          details: [
            'Можно пополнить армию за казну и людские ресурсы.',
            'Резерв: ${_advisorNumber(armyReserve)} тыс. · '
                'население: ${_advisorNumber(p.population)} млн',
          ],
        ),
      );
    }

    final election = daysToElection;
    if (election != null && election <= 60) {
      hints.add(
        AdvisorHint(
          id: 'election',
          title: 'Скоро выборы',
          body: 'Поддержи легитимность и элиты или готовься к смене курса.',
          actionLabel: 'Открыть политику',
          action: AdvisorAction.politics,
          severity: AdvisorSeverity.advice,
          metric: '$election дн.',
          details: [
            'Легитимность: ${p.legitimacy.toStringAsFixed(0)} · '
                'элиты: ${p.eliteSupport.toStringAsFixed(0)}',
          ],
        ),
      );
    }

    if (_state.influence >= 2) {
      hints.add(
        AdvisorHint(
          id: 'influence',
          title: 'Есть влияние',
          body:
              'Потрать очки на отношения, договор или разведку. '
              'Влияние не копится выше лимита.',
          actionLabel: 'Открыть дипломатию',
          action: AdvisorAction.diplomacy,
          severity: AdvisorSeverity.advice,
          metric: '${_state.influence}/${sim.WorldState.maxInfluence}',
        ),
      );
    }

    if (canFinishEarly) {
      hints.add(
        const AdvisorHint(
          id: 'finish_early',
          title: 'Можно подвести итоги',
          body:
              'Партия уже дала достаточно материала для финала. '
              'Можно завершить досрочно или продолжить.',
          actionLabel: 'Открыть страну',
          action: AdvisorAction.finishGame,
          severity: AdvisorSeverity.advice,
        ),
      );
    }

    if (hints.isEmpty) {
      hints.add(
        AdvisorHint(
          id: 'stable',
          title: 'Ситуация стабильна',
          body:
              'Критичных сигналов нет. Можно развивать экономику, '
              'заключать договоры или готовиться к следующему ходу.',
          actionLabel: 'Открыть страну',
          action: AdvisorAction.budget,
          severity: AdvisorSeverity.positive,
          metric: '${_advisorMoney(p.treasury)} в казне',
          details: [
            'Операционный баланс: ${_advisorMoney(preview.balance)} в день',
            'Стабильность: ${p.stability.toStringAsFixed(0)} · '
                'долг: ${(p.debtRatio * 100).toStringAsFixed(0)}% ВВП',
          ],
        ),
      );
    }

    // Стабильная сортировка: срочность важнее, но внутри одной группы
    // сохраняем порядок, в котором советник проверял ситуацию.
    final indexed = hints.asMap().entries.toList(growable: false);
    indexed.sort((a, b) {
      final bySeverity = a.value.severity.weight.compareTo(
        b.value.severity.weight,
      );
      return bySeverity != 0 ? bySeverity : a.key.compareTo(b.key);
    });
    return [for (final entry in indexed) entry.value]
        .take(10)
        .toList(growable: false);
  }

  String _advisorMoney(double billions) {
    final abs = billions.abs();
    final sign = billions < 0 ? '−' : '';
    if (abs < 0.001) {
      return '$sign${(abs * 1000000).toStringAsFixed(0)} тыс.';
    }
    if (abs < 1) {
      return '$sign${(abs * 1000).toStringAsFixed(1).replaceAll('.', ',')} млн';
    }
    return '$sign${abs.toStringAsFixed(2).replaceAll('.', ',')} млрд';
  }

  String _advisorNumber(double value) {
    if (value.abs() >= 1000) {
      return (value / 1000).toStringAsFixed(1).replaceAll('.', ',');
    }
    return value.toStringAsFixed(0);
  }

  int relationWith(String other) =>
      sim.relationBetween(_state, _state.playerCountryId, other);

  sim.DiplomacyOutcome acceptTreatyOffer() =>
      _applyDiplomacy(sim.acceptTreatyOffer(_state));

  sim.DiplomacyOutcome counterTreatyOffer() =>
      _applyDiplomacy(sim.counterTreatyOffer(_state));

  sim.DiplomacyOutcome declineTreatyOffer() =>
      _applyDiplomacy(sim.declineTreatyOffer(_state));

  sim.AllianceOutcome acceptAllianceOffer() =>
      _applyAlliance(sim.acceptAllianceOffer(_state));

  sim.AllianceOutcome declineAllianceOffer() =>
      _applyAlliance(sim.declineAllianceOffer(_state));

  sim.DiplomacyOutcome improveRelations(String other) =>
      _applyDiplomacy(sim.improveRelations(_state, other));

  sim.DiplomacyOutcome sendAid(String other) =>
      _applyDiplomacy(sim.sendAid(_state, other));

  sim.DiplomacyOutcome condemn(String other) =>
      _applyDiplomacy(sim.condemn(_state, other));

  sim.DiplomacyOutcome proposeTreaty(String other, sim.TreatyType type) =>
      _applyDiplomacy(sim.proposeTreaty(_state, other, type));

  sim.DiplomacyOutcome proposeTreatyPackage(
    String other,
    sim.TreatyType type, {
    bool liftSanctions = false,
  }) => _applyDiplomacy(
    sim.proposeTreatyPackage(
      _state,
      other,
      type,
      liftSanctionsInPackage: liftSanctions,
    ),
  );

  sim.DiplomacyOutcome imposeSanctions(String other) =>
      _applyDiplomacy(sim.imposeSanctions(_state, other));

  sim.DiplomacyOutcome liftSanctions(String other) =>
      _applyDiplomacy(sim.liftSanctions(_state, other));

  sim.DiplomacyOutcome requestLiftSanctions(String other) =>
      _applyDiplomacy(sim.requestLiftSanctions(_state, other));

  sim.DiplomacyOutcome requestLiftEmbargo(String other) =>
      _applyDiplomacy(sim.requestLiftEmbargo(_state, other));

  sim.DiplomacyOutcome imposeEmbargo(String other) =>
      _applyDiplomacy(sim.imposeEmbargo(_state, other));

  sim.DiplomacyOutcome liftEmbargo(String other) =>
      _applyDiplomacy(sim.liftEmbargo(_state, other));

  bool hasEmbargoOn(String other) =>
      sim.hasEmbargoBy(_state, _state.playerCountryId, other);

  bool isEmbargoedBy(String other) =>
      sim.hasEmbargoBy(_state, other, _state.playerCountryId);

  List<sim.Embargo> get myEmbargoes =>
      sim.activeEmbargoesBy(_state, _state.playerCountryId);

  List<sim.Embargo> get embargoesAgainstPlayer =>
      sim.activeEmbargoesAgainst(_state, _state.playerCountryId);

  List<sim.Embargo> embargoesBy(String other) =>
      sim.activeEmbargoesBy(_state, other);

  List<sim.ResourceKind> get exportResources => sim
      .resourceExports(_state.playerCountryId, state: _state)
      .toList(growable: false);

  sim.ResourceExportBreakdown resourceExportOf(String countryId) =>
      sim.resourceExportBreakdown(_state, countryId);

  double resourceExportIncomeOf(String countryId) =>
      sim.resourceExportIncome(_state, countryId);

  double resourceSecurityOf(String countryId) =>
      sim.resourceSecurity(_state, countryId);

  double resourceSupplyOf(String countryId, sim.ResourceKind kind) =>
      sim.resourceSupply(_state, countryId, kind);

  List<sim.ResourceSupplySource> resourceSourcesOf(
    String countryId,
    sim.ResourceKind kind,
  ) => sim.resourceSupplySources(_state, countryId, kind);

  sim.BlockadeInfo? blockadeAgainst(String countryId) =>
      sim.blockadeAgainst(_state, countryId);

  sim.PoliticalCrisis? politicalCrisisOf(String countryId) =>
      sim.politicalCrisisOf(_state, countryId);

  double politicalCrisisSeverity(String countryId) =>
      sim.politicalCrisisSeverity(_state, countryId);

  sim.EventChainState? eventChainOf(String countryId) =>
      sim.activeChainFor(_state, countryId);

  List<sim.Treaty> treatiesWith(String other) =>
      sim.treatiesBetween(_state, _state.playerCountryId, other);

  List<sim.Treaty> get activeTreaties =>
      sim.activeTreatiesOf(_state, _state.playerCountryId);

  List<sim.Sanction> get activeSanctions =>
      sim.sanctionsBy(_state, _state.playerCountryId);

  List<sim.Sanction> sanctionsAgainst(String other) =>
      sim.sanctionsAgainst(_state, other);

  List<sim.Sanction> mySanctionsAgainst(String other) => sim
      .sanctionsBy(_state, _state.playerCountryId)
      .where((sanction) => sanction.targetId == other)
      .toList(growable: false);

  bool hasSanctionsOn(String other) =>
      sim.hasSanctionsBy(_state, _state.playerCountryId, other);

  bool isSanctionedBy(String other) =>
      sim.hasSanctionsBy(_state, other, _state.playerCountryId);

  int treatyChance(String other, sim.TreatyType type) =>
      sim.diplomacyAcceptanceChance(_state, other, type);

  sim.DiplomaticDecision treatyDecisionWith(
    String other,
    sim.TreatyType type,
  ) => sim.treatyDecision(_state, other, type);

  sim.IntelOutcome runIntelOperation(
    String other,
    sim.IntelOperationType type,
  ) => _applyIntel(sim.runIntelOperation(_state, other, type));

  sim.IntelOutcome runCounterintelligence() =>
      _applyIntel(sim.runCounterintelligence(_state));

  int intelChance(String other, sim.IntelOperationType type) =>
      sim.intelSuccessChance(_state, other, type);

  int intelCooldown(String other, sim.IntelOperationType type) =>
      sim.intelCooldownRemaining(_state, other, type);

  double intelCost(String other, sim.IntelOperationType type) =>
      sim.intelOperationCost(_state, other, type);

  bool isIntelRevealed(String other) => sim.isIntelRevealed(_state, other);

  sim.IntelReveal? intelReveal(String other) =>
      sim.activeIntelReveal(_state, _state.playerCountryId, other);

  List<sim.IntelEffect> get activeIntelEffects =>
      sim.intelEffectsCausedBy(_state, _state.playerCountryId);

  List<sim.IntelEffect> intelEffectsAgainst(String other) =>
      sim.activeIntelEffectsAgainst(_state, other);

  List<sim.IntelMission> get recentIntelMissions =>
      sim.recentIntelMissions(_state);

  List<sim.War> get activeWars => sim.warsFor(_state, _state.playerCountryId);

  /// Все войны мира: сначала конфликты игрока, затем самые свежие.
  List<sim.War> get worldWars {
    final wars = [..._state.wars];
    int activity(sim.War war) =>
        war.lastBattleDay >= 0 ? war.lastBattleDay : war.startDay;
    wars.sort((a, b) {
      final playerA = a.involves(_state.playerCountryId) ? 0 : 1;
      final playerB = b.involves(_state.playerCountryId) ? 0 : 1;
      if (playerA != playerB) return playerA.compareTo(playerB);
      final byActivity = activity(b).compareTo(activity(a));
      if (byActivity != 0) return byActivity;
      return b.startDay.compareTo(a.startDay);
    });
    return wars;
  }

  List<sim.RegionState> warOccupiedRegions(
    String warId, {
    required bool byAttacker,
  }) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.warOccupiedRegions(_state, war, byAttacker: byAttacker);
  }

  /// Регионы игрока на линии соприкосновения с противником.
  List<sim.RegionState> get warFronts =>
      sim.warFrontRegions(_state, _state.playerCountryId);

  /// Лучшее по шансу мирное предложение для войны.
  (sim.PeaceOffer, int)? bestPeaceOffer(String warId) {
    (sim.PeaceOffer, int)? best;
    for (final offer in sim.PeaceOffer.values) {
      if (offer == sim.PeaceOffer.prisonerExchange) continue;
      final chance = peaceChance(warId, offer);
      if (best == null || chance > best.$2) best = (offer, chance);
    }
    return best;
  }

  sim.War? warWith(String other) =>
      sim.warBetween(_state, _state.playerCountryId, other);

  sim.War? warById(String warId) => sim.warById(_state, warId);

  String? warDeclarationBlock(String other) =>
      sim.warDeclarationBlock(_state, other);

  sim.CasusBelli casusBelliFor(String other) =>
      sim.casusBelliFor(_state, _state.playerCountryId, other);

  sim.WarDeclarationPreview warDeclarationPreview(String other) =>
      sim.warDeclarationPreview(_state, _state.playerCountryId, other);

  List<sim.RegionState> annexableRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.annexableRegions(_state, war);
  }

  sim.WarOutcome declareWar(
    String other, {
    sim.WarGoalType? goalType,
    String? goalRegionId,
  }) {
    final outcome = sim.declareWar(
      _state,
      other,
      goalType: goalType,
      goalRegionId: goalRegionId,
    );
    _state = outcome.state;
    if (outcome.ok && outcome.warId != null) {
      // Мир сразу реагирует на новое нападение: осуждение и санкции.
      _state = sim.reactToNewWar(_state, outcome.warId!);
    }
    notifyListeners();
    return outcome;
  }

  sim.WarPoliticsOutcome condemnWar(String warId, sim.WarSide side) {
    final outcome = sim.condemnWar(_state, warId, side);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.WarPoliticsOutcome demandCeasefire(String warId) {
    final outcome = sim.demandCeasefire(_state, warId);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  /// Оценка, с которой противник согласится прекратить огонь.
  sim.DiplomaticDecision ceasefireDecision(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) {
      return const sim.DiplomaticDecision(
        accepted: false,
        score: 0,
        threshold: sim.ceasefireThreshold,
        factors: [sim.DecisionFactor('Война не найдена', -100)],
      );
    }
    final playerId = _state.playerCountryId;
    if (!war.involves(playerId)) {
      // Посредничество: обе стороны должны согласиться.
      final attacker = sim.ceasefireDecision(
        _state,
        war,
        playerId,
        war.attackerId,
      );
      final defender = sim.ceasefireDecision(
        _state,
        war,
        playerId,
        war.defenderId,
      );
      return attacker.score <= defender.score ? attacker : defender;
    }
    return sim.ceasefireDecision(
      _state,
      war,
      playerId,
      war.opponentLeaderOf(playerId),
    );
  }

  int ceasefireChance(String warId) => ceasefireDecision(warId).confidence;

  sim.MobilizationPlan get mobilizationPlan =>
      sim.mobilizationPlan(_state, _state.playerCountryId);

  sim.MobilizationPlan get partialMobilizationPlan => sim.mobilizationPlan(
    _state,
    _state.playerCountryId,
    target: sim.MobilizationLevel.partial,
  );

  sim.MobilizationLevel get mobilizationLevel => _state.player.mobilization;

  bool get canDemobilize => _state.player.mobilization.isActive;

  void mobilize({sim.MobilizationLevel target = sim.MobilizationLevel.full}) {
    _state = sim.mobilizePlayer(_state, target: target);
    notifyListeners();
  }

  void demobilize() {
    _state = sim.demobilizePlayer(_state);
    notifyListeners();
  }

  String? warJoinBlock(String warId, sim.WarSide side) =>
      sim.warJoinBlock(_state, warId, _state.playerCountryId, side);

  sim.WarJoinOutcome joinWar(String warId, sim.WarSide side) {
    final outcome = sim.joinWar(_state, warId, side, playerInitiated: true);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.AllianceOutcome requestAllianceWarJoin(String warId, sim.WarSide side) =>
      _applyAlliance(sim.requestAllianceWarJoin(_state, warId, side));

  sim.AllianceOutcome voteAllianceWarJoin(
    String allianceId,
    String requestId,
    bool approve,
  ) => _applyAlliance(
    sim.voteAllianceWarJoin(
      _state,
      allianceId,
      requestId,
      _state.playerCountryId,
      approve,
    ),
  );

  sim.WarOutcome callAllyToWar(String warId, String allyId) =>
      _applyWar(sim.callAllyToWar(_state, warId, allyId));

  int allyCallChance(String warId, String allyId) =>
      sim.allyCallChance(_state, warId, allyId);

  bool get isLandlocked =>
      sim.isLandlockedCountry(_state, _state.playerCountryId);

  List<sim.StrategicTarget> strategicTargets(
    String warId,
    sim.StrategicAttackMode mode,
  ) => sim.strategicTargets(_state, warId, mode: mode);

  sim.StrategicAttackEstimate strategicAttackEstimate(
    String warId,
    String regionId,
    double troops, {
    sim.StrategicAttackMode? mode,
  }) =>
      sim.strategicAttackEstimate(_state, warId, regionId, troops, mode: mode);

  sim.StrategicAttackOutcome strategicAttack(
    String warId,
    String regionId,
    double troops, {
    sim.StrategicAttackMode? mode,
  }) {
    final outcome = sim.strategicAttack(
      _state,
      warId,
      regionId,
      troops,
      mode: mode,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  double regionalInvestmentCost(String regionId, {double amount = 5}) =>
      sim.regionalInvestmentCost(_state, regionId, amount: amount);

  sim.RegionInvestmentOutcome investInRegion(
    String regionId, {
    double amount = 5,
  }) {
    final outcome = sim.investInRegion(_state, regionId, amount: amount);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  double fortificationCost(String regionId, {double amount = 2}) =>
      sim.fortificationCost(_state, regionId, amount: amount);

  sim.FortificationOutcome buildFortification(
    String regionId, {
    double amount = 2,
  }) {
    final outcome = sim.buildFortification(_state, regionId, amount: amount);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  List<sim.RegionState> attackableRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.attackableRegions(_state, war);
  }

  sim.BattleEstimate battleEstimate(
    String warId,
    String regionId, {
    String? sourceRegionId,
    double? troops,
    String frontId = '',
  }) {
    final war = sim.warById(_state, warId);
    if (war == null) {
      return const sim.BattleEstimate(
        regionId: '',
        regionName: '',
        attackPower: 0,
        defensePower: 0,
        winChance: 0,
        cost: 0,
        canAttack: false,
        reason: 'Война не найдена',
      );
    }
    return sim.battleEstimate(
      _state,
      war,
      regionId,
      sourceRegionId: sourceRegionId,
      troops: troops,
      frontId: frontId,
    );
  }

  List<sim.Front> get playerFronts =>
      sim.frontsOf(_state, _state.playerCountryId);

  double frontTroops(sim.Front front) => sim.frontTroops(_state, front);

  List<sim.RegionState> frontAttackTargets(sim.Front front) =>
      sim.frontAttackTargets(_state, front);

  sim.BattleEstimate? frontBattleEstimate(
    sim.Front front,
    String targetRegionId,
    double troops,
  ) {
    final source = sim.frontSourceForTarget(_state, front, targetRegionId);
    if (source == null) return null;
    return battleEstimate(
      front.warId,
      targetRegionId,
      sourceRegionId: source.id,
      troops: troops,
      frontId: front.id,
    );
  }

  void setFrontStance(String frontId, sim.FrontStance stance) {
    _state = sim.setFrontStance(_state, frontId, stance);
    notifyListeners();
  }

  sim.ArmyOrderResult reinforceFront(sim.Front front) {
    final outcome = sim.formFront(
      _state,
      countryId: _state.playerCountryId,
      targetRegionIds: front.regionIds,
      warId: front.warId,
      stance: front.stance,
      share: front.share,
      keepOtherFronts: true,
      objectiveRegionId: front.objectiveRegionId,
      consumeStaff: true,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.ArmyOrderResult retreatFront(String frontId) {
    final outcome = sim.retreatFront(_state, frontId);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.WarOutcome attackFromFront(
    String frontId,
    String targetRegionId, {
    double? troops,
  }) => _applyWar(
    sim.attackFromFront(_state, frontId, targetRegionId, troops: troops),
  );

  List<sim.NegotiationSession> get negotiations => _state.negotiations;

  sim.NegotiationSession? negotiationById(String id) =>
      sim.negotiationById(_state, id);

  sim.NegotiationSession? openNegotiationWith(String countryId) =>
      sim.openNegotiationWith(_state, countryId);

  void openPeaceNegotiation(String warId) {
    _state = sim.openPeaceNegotiation(_state, warId);
    notifyListeners();
  }

  /// Превращает входящее предложение мира ИИ в обычную переговорную сессию.
  sim.NegotiationSession? convertPendingPeaceToNegotiation() {
    final pending = _state.pendingPeace;
    if (pending == null) return null;
    _state = sim.openPeaceNegotiationFromPending(_state);
    notifyListeners();
    for (final session in _state.negotiations) {
      if (session.isOpen && session.warId == pending.warId) {
        return session;
      }
    }
    return null;
  }

  void openTreatyNegotiation(String otherId, sim.TreatyType? type) {
    _state = sim.openTreatyNegotiation(_state, otherId, type);
    notifyListeners();
  }

  void openUltimatum(String otherId, sim.Deal deal, {int days = 14}) {
    _state = sim.openUltimatum(_state, otherId, deal, days: days);
    notifyListeners();
  }

  sim.NegotiationPreview previewDeal(String sessionId, sim.Deal deal) {
    final session = sim.negotiationById(_state, sessionId);
    if (session == null) {
      return const sim.NegotiationPreview(
        score: 0,
        threshold: 0,
        accepted: false,
        factors: [],
      );
    }
    return sim.previewDeal(_state, session, deal);
  }

  sim.NegotiationOutcome submitNegotiationDeal(
    String sessionId,
    sim.Deal deal,
  ) {
    final outcome = sim.submitNegotiationDeal(_state, sessionId, deal);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.NegotiationOutcome acceptNegotiationOffer(String sessionId) {
    final outcome = sim.acceptNegotiationOffer(_state, sessionId);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.NegotiationOutcome rejectNegotiation(String sessionId) {
    final outcome = sim.rejectNegotiation(_state, sessionId);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  List<sim.ForeignPolicyPosture> get posturesAgainstPlayer =>
      sim.posturesAgainst(_state, _state.playerCountryId);

  sim.ForeignPolicyPosture? postureFrom(String countryId) {
    for (final posture in _state.postures) {
      if (posture.countryId == countryId &&
          posture.targetId == _state.playerCountryId) {
        return posture;
      }
    }
    return null;
  }

  List<sim.AiInitiative> get openInitiatives =>
      sim.openInitiativesFor(_state, _state.playerCountryId);

  List<sim.Coalition> get coalitionsAgainstPlayer =>
      sim.activeCoalitionsAgainst(_state, _state.playerCountryId);

  sim.Coalition? coalitionAgainst(String countryId) {
    for (final coalition in _state.coalitions) {
      if (coalition.active && coalition.targetId == countryId) {
        return coalition;
      }
    }
    return null;
  }

  sim.InitiativeOutcome respondToInitiative(
    String initiativeId,
    sim.InitiativeResponse response,
  ) {
    final outcome = sim.respondToInitiative(_state, initiativeId, response);
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.WarCouncil? warCouncilFor(String warId) =>
      sim.councilForWar(_state, warId);

  void proposeWarGoal(
    String councilId,
    sim.WarGoalType type, {
    String regionId = '',
  }) {
    _state = sim.proposeWarGoal(_state, councilId, type, regionId: regionId);
    notifyListeners();
  }

  void voteWarGoal(String councilId, bool approve) {
    _state = sim.voteWarGoal(
      _state,
      councilId,
      _state.playerCountryId,
      approve,
    );
    notifyListeners();
  }

  void voteCouncilPeace(String councilId, bool approve) {
    _state = sim.voteCouncilPeace(
      _state,
      councilId,
      _state.playerCountryId,
      approve,
    );
    notifyListeners();
  }

  bool councilPeaceApproved(String warId) =>
      sim.councilPeaceApproved(_state, warId);

  Map<String, double> warContributionShares(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const {};
    return sim.warContributionShares(_state, war);
  }

  int warScore(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    return sim.warScoreFor(_state, war, _state.playerCountryId);
  }

  int warGoalProgress(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    return sim.warGoalProgress(_state, war, _state.playerCountryId);
  }

  int peaceChance(String warId, sim.PeaceOffer offer) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    return sim.peaceAcceptanceChance(_state, war, offer);
  }

  sim.WarOutcome attackRegion(
    String warId,
    String regionId, {
    String? sourceRegionId,
    double? troops,
  }) => _applyWar(
    sim.attackRegion(
      _state,
      warId,
      regionId,
      sourceRegionId: sourceRegionId,
      troops: troops,
    ),
  );

  sim.War? warForAttack(String sourceRegionId, String targetRegionId) =>
      sim.warForAttack(_state, sourceRegionId, targetRegionId);

  List<sim.AttackOption> attackOptionsFrom(String sourceRegionId) =>
      sim.attackOptionsFromRegion(_state, sourceRegionId);

  double get armyReserve => sim.armyReserve(_state, _state.playerCountryId);

  /// Все колонны в пути: игрока и стран ИИ.
  List<sim.ArmyMovement> get movements => _state.movements;

  List<sim.ArmyMovement> movementsOf(String countryId) => _state.movements
      .where((movement) => movement.countryId == countryId)
      .toList(growable: false);

  /// Отменяет свой марш и разворачивает колонну обратно.
  sim.ArmyOrderResult cancelMovement(String movementId) {
    final outcome = sim.cancelMovement(
      _state,
      countryId: _state.playerCountryId,
      movementId: movementId,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  /// Освобождает пленных страны [originId] без выкупа.
  sim.PowActionResult releasePows(String originId) {
    final outcome = sim.releasePows(
      _state,
      holderId: _state.playerCountryId,
      originId: originId,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  /// Продаёт пленных страны [originId] за выкуп.
  sim.PowActionResult ransomPows(String originId) {
    final outcome = sim.ransomPows(
      _state,
      holderId: _state.playerCountryId,
      originId: originId,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  /// Улучшает условия содержания всех своих пленных.
  sim.PowActionResult improvePowConditions() {
    final outcome = sim.improvePowConditions(
      _state,
      holderId: _state.playerCountryId,
    );
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  /// Объявленный фронт игрока: только ещё контролируемые регионы.
  List<String> get frontRegionIds => _state.player.frontRegionIds
      .where((id) => _state.regions[id]?.controllerId == _state.playerCountryId)
      .toList(growable: false);

  sim.ArmyOrderResult formFront(List<String> regionIds, {double share = 1.0}) {
    final playerId = _state.playerCountryId;
    final inferred = sim.warForFrontRegions(_state, playerId, regionIds);
    final selected = regionIds.toSet();
    sim.Front? existing;
    for (final front in sim.frontsOf(_state, playerId)) {
      if (front.regionIds.length == selected.length &&
          front.regionIds.every(selected.contains)) {
        existing = front;
        break;
      }
    }
    final outcome = sim.formFront(
      _state,
      countryId: playerId,
      targetRegionIds: regionIds,
      share: share,
      keepOtherFronts: true,
      warId: inferred?.id ?? existing?.warId ?? '',
      stance: existing?.stance ?? sim.FrontStance.attack,
      objectiveRegionId:
          inferred?.goal?.regionId ?? existing?.objectiveRegionId ?? '',
    );
    _state = outcome.state;
    _markOnboardingStep('onboarding-army');
    notifyListeners();
    return outcome;
  }

  String regionName(String regionId) =>
      _state.regions[regionId]?.name ?? regionId;

  sim.ArmyRecruitPlan get armyRecruitPlan =>
      sim.armyRecruitPlan(_state, _state.playerCountryId);

  void recruitArmy(double thousands) {
    if (thousands <= 0) return;
    _state = sim.recruitArmyWithNews(_state, _state.playerCountryId, thousands);
    _markOnboardingStep('onboarding-army');
    notifyListeners();
  }

  /// Можно ли сокращать постоянную армию: только в мирное время.
  bool get canDisbandArmy =>
      _state.player.army > 0.001 &&
      !_state.wars.any((war) => war.involves(_state.playerCountryId));

  /// Дневное содержание армии игрока с учётом сложности.
  double get armyUpkeepDaily => sim.armyUpkeepFor(
    _state.player,
    spendingMultiplier: sim.difficultyRulesFor(_state.aiDifficulty)
        .spendingMultiplier,
  );

  double disbandArmy(double thousands) {
    final outcome = sim.disbandArmy(
      _state,
      _state.playerCountryId,
      thousands,
      withNews: true,
    );
    final before = _state.player.army;
    _state = outcome;
    final actual = before - _state.player.army;
    if (actual > 0) {
      _markOnboardingStep('onboarding-army');
      notifyListeners();
    }
    return actual;
  }

  double get armyMovementRemaining => _state.player.armyMovementRemaining;

  double get armyMovementCapacity => _state.player.armyMovementCapacity;

  /// Регион сбора резерва: столица или крупнейший свой регион.
  String get stagingRegionId =>
      sim.stagingRegionFor(_state, _state.playerCountryId) ?? '';

  /// Оценка марша между своими регионами в днях.
  int marchDaysBetween(String fromRegionId, String toRegionId) {
    final path = sim.findArmyPath(
      _state,
      _state.playerCountryId,
      fromRegionId,
      toRegionId,
    );
    if (path == null || path.length <= 1) return 0;
    return path.length - 1;
  }

  double armyOf(String countryId) => _state.countries[countryId]?.army ?? 0;

  int militaryAlliesCount(String countryId) => sim
      .activeTreatiesOf(_state, countryId)
      .where((treaty) => treaty.type == sim.TreatyType.militaryAlliance)
      .length;

  double regionTroops(String regionId) => _state.regions[regionId]?.troops ?? 0;

  String setRegionTroops(String regionId, double troops) {
    final outcome = sim.setRegionTroops(_state, regionId, troops);
    _state = outcome.state;
    _markOnboardingStep('onboarding-army');
    notifyListeners();
    return outcome.message;
  }

  sim.RedeployOutcome redeployTroops(
    String sourceRegionId,
    String targetRegionId,
    double troops,
  ) {
    final outcome = sim.redeployTroops(
      _state,
      sourceRegionId,
      targetRegionId,
      troops,
    );
    _state = outcome.state;
    _markOnboardingStep('onboarding-army');
    notifyListeners();
    return outcome;
  }

  sim.PeaceOutcome proposePeace(String warId, sim.PeaceOffer offer) =>
      _applyPeace(sim.proposePeace(_state, warId, offer));

  List<String> get militaryAllyIds {
    final treaties = sim.activeTreatiesOf(_state, _state.playerCountryId);
    return [
      for (final treaty in treaties)
        if (treaty.type == sim.TreatyType.militaryAlliance)
          treaty.other(_state.playerCountryId),
    ];
  }

  /// Синхронный расчёт дня. Используется тестами и небольшими мирами.
  void advanceDay() {
    final result = sim.advanceDay(_state);
    _previousState = _state;
    _state = result.state;
    _lastSummary = result.summary;
    notifyListeners();
  }

  /// Асинхронный расчёт дня.
  ///
  /// Большой мир (2 000+ регионов) считается в отдельном isolate, чтобы
  /// не блокировать UI. Маленькие тестовые миры считаются синхронно:
  /// это сохраняет поведение виджет-тестов и убирает лишний спавн isolate.
  Future<void> advanceDayAsync() async {
    if (_advancing) return;
    _advancing = true;
    notifyListeners();
    try {
      // Даём кадру отрисовать индикатор хода до тяжёлого расчёта.
      await Future<void>.delayed(const Duration(milliseconds: 32));
      final watch = Stopwatch()..start();
      _previousState = _state;
      if (_preferIsolate) {
        // В isolate уходит только JSON-строка, а не весь граф WorldState.
        final encoded = jsonEncode(sim.SaveCodec.encode(_state));
        final response = await compute(_advanceEncoded, encoded);
        final payload = jsonDecode(response) as Map<String, dynamic>;
        _state = sim.SaveCodec.decode(payload['state'] as Map<String, dynamic>);
        final rawSummary = payload['summary'];
        _lastSummary = rawSummary is Map<String, dynamic>
            ? sim.DaySummary.fromJson(rawSummary)
            : null;
      } else {
        // Если расчёт на устройстве быстрый, isolate только добавляет
        // кодирование/декодирование и даёт лишнюю задержку. Первый день
        // измеряем и при медленном устройстве переключаемся на isolate.
        final result = _advanceWorld(_state);
        _state = result.state;
        _lastSummary = result.summary;
        if (watch.elapsedMilliseconds > 250) {
          _preferIsolate = true;
        }
      }
      _lastDayMs = watch.elapsedMilliseconds;
      _markOnboardingStep('onboarding-day');
    } finally {
      _advancing = false;
      notifyListeners();
    }
  }

  void replace(sim.WorldState state) {
    _state = state;
    _savedState = state;
    _lastSummary = null;
    _previousState = null;
    notifyListeners();
  }

  sim.DiplomacyOutcome _applyDiplomacy(sim.DiplomacyOutcome outcome) {
    _state = outcome.state;
    _markOnboardingStep('onboarding-diplomacy');
    _markOnboardingStep('onboarding-trade');
    notifyListeners();
    return outcome;
  }

  sim.IntelOutcome _applyIntel(sim.IntelOutcome outcome) {
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.WarOutcome _applyWar(sim.WarOutcome outcome) {
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  sim.PeaceOutcome _applyPeace(sim.PeaceOutcome outcome) {
    _state = outcome.state;
    _markOnboardingStep('onboarding-inbox');
    notifyListeners();
    return outcome;
  }

  sim.AllianceOutcome _applyAlliance(sim.AllianceOutcome outcome) {
    _state = outcome.state;
    notifyListeners();
    return outcome;
  }

  void _updatePlayer(sim.CountryState player) {
    _state = _state.copyWith(
      countries: {..._state.countries, player.id: player},
    );
    notifyListeners();
  }
}
