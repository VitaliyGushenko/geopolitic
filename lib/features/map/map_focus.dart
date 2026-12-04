import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

/// Запрос на подсветку объекта на карте из шторки мировой политики.
class MapFocusRequest {
  const MapFocusRequest.war(this.war) : alliance = null;
  const MapFocusRequest.alliance(this.alliance) : war = null;

  final sim.War? war;
  final sim.Alliance? alliance;
}
