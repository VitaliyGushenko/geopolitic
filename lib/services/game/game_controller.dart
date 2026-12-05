import 'package:flutter/foundation.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

class GameController extends ChangeNotifier {
  GameController(this._state);

  sim.WorldState _state;
  sim.DaySummary? _lastSummary;

  sim.WorldState get state => _state;

  sim.CountryState get country => _state.player;

  sim.DaySummary? get lastSummary => _lastSummary;

  sim.DaySummary get preview => sim.previewCountryDay(
    _state.player,
    _state.config,
    day: _state.day + 1,
    growthBonus:
        sim.diplomacyGrowthBonus(_state, _state.playerCountryId) -
        sim.intelGrowthPenalty(_state, _state.playerCountryId),
    techBonus: sim.diplomacyTechBonus(_state, _state.playerCountryId),
    stabilityBonus:
        -sim.intelStabilityPenalty(_state, _state.playerCountryId) -
        sim.warWeariness(_state, _state.playerCountryId),
    extraRevenue: sim.occupationIncome(_state, _state.playerCountryId),
    extraSpending: sim.occupationLoss(_state, _state.playerCountryId),
  );

  void setTaxRate(double value) {
    _updatePlayer(_state.player.copyWith(taxRate: value.clamp(0.15, 0.45)));
  }

  void setMilitaryShare(double value) {
    _updatePlayer(
      _state.player.copyWith(militaryShare: value.clamp(0.01, 0.10)),
    );
  }

  void setSocialShare(double value) {
    _updatePlayer(_state.player.copyWith(socialShare: value.clamp(0.05, 0.25)));
  }

  void setIntelShare(double value) {
    _updatePlayer(_state.player.copyWith(intelShare: value.clamp(0.002, 0.02)));
  }

  void setInfraShare(double value) {
    _updatePlayer(_state.player.copyWith(infraShare: value.clamp(0.01, 0.08)));
  }

  int get influence => _state.influence;

  int get maxInfluence => sim.WorldState.maxInfluence;

  sim.PendingEvent? get pendingEvent => _state.pendingEvent;

  sim.PendingPeace? get pendingPeace => _state.pendingPeace;

  sim.PendingNote? get pendingNote => _state.pendingNote;

  sim.NoteOutcome respondToNote({required bool withdraw}) {
    final outcome = sim.respondToNote(_state, withdraw: withdraw);
    _state = outcome.state;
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

  sim.WorldRanking get worldRanking => sim.buildWorldRanking(_state);

  sim.CountryScore? get playerScore =>
      worldRanking.scoreOf(_state.playerCountryId);

  sim.AmbitionResult get ambitionResult =>
      sim.evaluateAmbition(_state, worldRanking);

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
    notifyListeners();
  }

  sim.PeaceOutcome acceptPeaceOffer() =>
      _applyPeace(sim.acceptAiPeaceOffer(_state));

  void rejectPeaceOffer() {
    _state = sim.rejectAiPeaceOffer(_state);
    notifyListeners();
  }

  void completeTutorial() {
    if (_state.tutorialDone) return;
    _state = _state.copyWith(tutorialDone: true);
    notifyListeners();
  }

  int relationWith(String other) =>
      sim.relationBetween(_state, _state.playerCountryId, other);

  sim.DiplomacyOutcome improveRelations(String other) =>
      _applyDiplomacy(sim.improveRelations(_state, other));

  sim.DiplomacyOutcome sendAid(String other) =>
      _applyDiplomacy(sim.sendAid(_state, other));

  sim.DiplomacyOutcome condemn(String other) =>
      _applyDiplomacy(sim.condemn(_state, other));

  sim.DiplomacyOutcome proposeTreaty(String other, sim.TreatyType type) =>
      _applyDiplomacy(sim.proposeTreaty(_state, other, type));

  sim.DiplomacyOutcome imposeSanctions(String other) =>
      _applyDiplomacy(sim.imposeSanctions(_state, other));

  sim.DiplomacyOutcome liftSanctions(String other) =>
      _applyDiplomacy(sim.liftSanctions(_state, other));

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

  sim.IntelOutcome runIntelOperation(
    String other,
    sim.IntelOperationType type,
  ) => _applyIntel(sim.runIntelOperation(_state, other, type));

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

  sim.War? warWith(String other) =>
      sim.warBetween(_state, _state.playerCountryId, other);

  sim.War? warById(String warId) => sim.warById(_state, warId);

  String? warDeclarationBlock(String other) =>
      sim.warDeclarationBlock(_state, other);

  sim.CasusBelli casusBelliFor(String other) =>
      sim.casusBelliFor(_state, _state.playerCountryId, other);

  sim.WarOutcome declareWar(String other) {
    final outcome = sim.declareWar(_state, other);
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

  List<sim.RegionState> attackableRegions(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return const [];
    return sim.attackableRegions(_state, war);
  }

  sim.BattleEstimate battleEstimate(
    String warId,
    String regionId, {
    String? sourceRegionId,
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
    );
  }

  int warScore(String warId) {
    final war = sim.warById(_state, warId);
    if (war == null) return 0;
    return sim.warScoreFor(_state, war, _state.playerCountryId);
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
  }) => _applyWar(
    sim.attackRegion(_state, warId, regionId, sourceRegionId: sourceRegionId),
  );

  sim.War? warForAttack(String sourceRegionId, String targetRegionId) =>
      sim.warForAttack(_state, sourceRegionId, targetRegionId);

  List<sim.AttackOption> attackOptionsFrom(String sourceRegionId) =>
      sim.attackOptionsFromRegion(_state, sourceRegionId);

  double get armyReserve => sim.armyReserve(_state, _state.playerCountryId);

  sim.ArmyRecruitPlan get armyRecruitPlan =>
      sim.armyRecruitPlan(_state, _state.playerCountryId);

  void recruitArmy(double thousands) {
    if (thousands <= 0) return;
    _state = sim.recruitArmyWithNews(_state, _state.playerCountryId, thousands);
    notifyListeners();
  }

  double get armyMovementRemaining => _state.player.armyMovementRemaining;

  double get armyMovementCapacity => _state.player.armyMovementCapacity;

  double armyOf(String countryId) => _state.countries[countryId]?.army ?? 0;

  int militaryAlliesCount(String countryId) => sim
      .activeTreatiesOf(_state, countryId)
      .where((treaty) => treaty.type == sim.TreatyType.militaryAlliance)
      .length;

  double regionTroops(String regionId) => _state.regions[regionId]?.troops ?? 0;

  void setRegionTroops(String regionId, double troops) {
    _state = sim.setRegionTroops(_state, regionId, troops);
    notifyListeners();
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

  void advanceDay() {
    final result = sim.advanceDay(_state);
    _state = result.state;
    _lastSummary = result.summary;
    notifyListeners();
  }

  void replace(sim.WorldState state) {
    _state = state;
    _lastSummary = null;
    notifyListeners();
  }

  sim.DiplomacyOutcome _applyDiplomacy(sim.DiplomacyOutcome outcome) {
    _state = outcome.state;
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
