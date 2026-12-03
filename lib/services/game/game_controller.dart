import 'package:flutter/foundation.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

class GameController extends ChangeNotifier {
  GameController(this._state);

  sim.WorldState _state;
  sim.DaySummary? _lastSummary;

  sim.WorldState get state => _state;

  sim.CountryState get country => _state.player;

  sim.DaySummary? get lastSummary => _lastSummary;

  sim.DaySummary get preview =>
      sim.previewCountryDay(_state.player, _state.config, day: _state.day + 1);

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

  bool improveRelations(String other) {
    if (_state.influence <= 0) return false;
    _changeRelation(other, 5);
    return true;
  }

  bool worsenRelations(String other) {
    if (_state.influence <= 0) return false;
    _changeRelation(other, -5);
    return true;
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

  void _changeRelation(String other, int delta) {
    if (_state.influence <= 0) return;
    final key = sim.relationKey(_state.playerCountryId, other);
    final value = (((_state.relations[key] ?? 0) + delta).clamp(
      -100,
      100,
    )).toInt();
    final target = _state.countries[other]?.name ?? other;
    final news = [
      sim.NewsItem(
        day: _state.day,
        title: 'Дипломатия',
        body: 'Отношения с $target: $value. Влияние: ${_state.influence - 1}.',
        type: 'diplomacy',
      ),
      ..._state.news,
    ].take(80).toList(growable: false);

    _state = _state.copyWith(
      relations: {..._state.relations, key: value},
      news: news,
      influence: _state.influence - 1,
    );
    notifyListeners();
  }

  void _updatePlayer(sim.CountryState player) {
    _state = _state.copyWith(
      countries: {..._state.countries, player.id: player},
    );
    notifyListeners();
  }
}
