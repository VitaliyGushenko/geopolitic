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
    stabilityBonus: -sim.intelStabilityPenalty(_state, _state.playerCountryId),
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

  void _updatePlayer(sim.CountryState player) {
    _state = _state.copyWith(
      countries: {..._state.countries, player.id: player},
    );
    notifyListeners();
  }
}
