import 'dart:math' as math;

import 'geography.dart';
import 'models.dart';

/// Кто в мире является экспортёром каждого ресурса.
///
/// Наборы намеренно стабильны: это стартовый профиль экономики, а не
/// ежедневно меняющийся рынок. Потоки и зависимость считаются от него.
const Map<ResourceKind, Set<String>> _exporters = {
  ResourceKind.energy: {
    'RUS',
    'SAU',
    'ARE',
    'QAT',
    'KWT',
    'NOR',
    'CAN',
    'USA',
    'IRN',
    'NGA',
    'VEN',
    'AZE',
    'KAZ',
    'TKM',
    'DZA',
    'LBY',
    'IRQ',
  },
  ResourceKind.food: {
    'BRA',
    'USA',
    'ARG',
    'CAN',
    'AUS',
    'FRA',
    'UKR',
    'RUS',
    'IND',
    'THA',
    'VNM',
  },
  ResourceKind.metals: {
    'AUS',
    'BRA',
    'CHL',
    'PER',
    'ZAF',
    'RUS',
    'CAN',
    'COD',
    'IDN',
    'MNG',
  },
  ResourceKind.technology: {
    'USA',
    'CHN',
    'JPN',
    'DEU',
    'KOR',
    'TWN',
    'CHE',
    'NLD',
    'GBR',
    'FRA',
  },
};

/// Страны с заметным внутренним, но не экспортным производством ресурса:
/// повышают самообеспеченность, но не становятся экспортёрами.
const Map<ResourceKind, Set<String>> _partialProducers = {
  ResourceKind.energy: {
    'GBR', 'BRA', 'MEX', 'ARG', 'COL', 'EGY', 'DZA', 'AGO', 'TTO', 'BOL',
    'ECU', 'VNM', 'THA', 'IND', 'CHN', 'AUS', 'IDN', 'MYS', 'UZB', 'TKM',
    'UKR', 'POL', 'ZAF',
  },
  ResourceKind.food: {
    'CHN', 'IND', 'USA', 'IDN', 'PAK', 'NGA', 'MEX', 'TUR', 'FRA', 'DEU',
    'ESP', 'ITA', 'POL', 'ROU', 'UKR', 'RUS', 'KAZ', 'AUS', 'CAN', 'ARG',
    'BRA', 'ZAF', 'EGY', 'IRN',
  },
  ResourceKind.metals: {
    'CHN', 'USA', 'IND', 'RUS', 'ZAF', 'BRA', 'AUS', 'CAN', 'CHL', 'PER',
    'MEX', 'KAZ', 'UKR', 'SWE', 'FIN', 'POL', 'TUR', 'IRN', 'IDN', 'PHL',
    'ZMB', 'COD', 'GIN', 'NAM',
  },
  ResourceKind.technology: {
    'CHN', 'USA', 'JPN', 'DEU', 'KOR', 'IND', 'FRA', 'GBR', 'CAN', 'AUS',
    'SWE', 'FIN', 'ISR', 'SGP', 'TWN', 'ITA', 'ESP', 'NLD', 'CHE', 'RUS',
    'BRA', 'MEX',
  },
};

final Expando<Map<String, Set<ResourceKind>>> _regionalExports =
    Expando<Map<String, Set<ResourceKind>>>('regionalExports');

/// Страны, у которых в принципе есть ресурсные регионы (даже если сейчас
/// они заняты). Нужен, чтобы оккупация не возвращала статический список
/// экспортёров как «запасной вариант».
final Expando<Set<String>> _regionalResourceOwners = Expando<Set<String>>(
  'regionalResourceOwners',
);

Map<String, Set<ResourceKind>> _buildRegionalExports(WorldState state) {
  final result = <String, Set<ResourceKind>>{};
  for (final region in state.regions.values) {
    final resource = region.resource;
    if (resource == null) continue;
    // Ресурс работает на того, кто контролирует регион: занятый регион
    // кормит оккупанта, а не прежнего владельца.
    result
        .putIfAbsent(region.controllerId, () => <ResourceKind>{})
        .add(resource);
  }
  return result;
}

Set<String> _resourceOwners(WorldState state) {
  final cached = _regionalResourceOwners[state];
  if (cached != null) return cached;
  final owners = <String>{
    for (final region in state.regions.values)
      if (region.resource != null) region.ownerId,
  };
  _regionalResourceOwners[state] = owners;
  return owners;
}

Set<ResourceKind> resourceExports(String countryId, {WorldState? state}) {
  if (state != null) {
    final cache = _regionalExports[state] ??= _buildRegionalExports(state);
    final regional = cache[countryId];
    if (regional != null) return regional;
    if (_resourceOwners(state).contains(countryId)) {
      return const <ResourceKind>{};
    }
  }
  return {
    for (final entry in _exporters.entries)
      if (entry.value.contains(countryId)) entry.key,
  };
}

Set<ResourceKind> resourceImports(String countryId, {WorldState? state}) {
  final exports = resourceExports(countryId, state: state);
  return {
    for (final kind in ResourceKind.values)
      if (!exports.contains(kind)) kind,
  };
}

final Expando<Map<String, Map<ResourceKind, double>>> _productionSharesCache =
    Expando<Map<String, Map<ResourceKind, double>>>('productionShares');

Map<String, Map<ResourceKind, double>> _buildProductionShares(
  WorldState state,
) {
  final totals = <String, Map<ResourceKind, int>>{};
  final controlled = <String, Map<ResourceKind, int>>{};
  void bump(Map<String, Map<ResourceKind, int>> map, String id, ResourceKind k) {
    final byKind = map.putIfAbsent(id, () => <ResourceKind, int>{});
    byKind[k] = (byKind[k] ?? 0) + 1;
  }

  for (final region in state.regions.values) {
    final kind = region.resource;
    if (kind == null) continue;
    final owner = region.ownerId;
    final controller = region.controllerId;
    bump(totals, owner, kind);
    if (controller == owner) {
      bump(controlled, owner, kind);
    } else {
      bump(totals, controller, kind);
      bump(controlled, controller, kind);
    }
  }
  final result = <String, Map<ResourceKind, double>>{};
  for (final entry in totals.entries) {
    final shares = <ResourceKind, double>{};
    for (final kindEntry in entry.value.entries) {
      final total = kindEntry.value;
      final ctrl = controlled[entry.key]?[kindEntry.key] ?? 0;
      shares[kindEntry.key] = total > 0
          ? (ctrl / total).clamp(0.0, 1.0).toDouble()
          : 0.0;
    }
    result[entry.key] = shares;
  }
  return result;
}

/// Доля ресурсных регионов страны, которые она реально контролирует.
///
/// Производственная матрица: каждый ресурс привязан к конкретным регионам.
/// Потеря или оккупация региона снижает производство, а занятый регион
/// учитывается у того, кто им управляет.
double resourceProductionShare(
  WorldState state,
  String countryId,
  ResourceKind kind,
) {
  final matrix = _productionSharesCache[state] ??= _buildProductionShares(state);
  final share = matrix[countryId]?[kind];
  if (share != null) return share;
  return resourceExports(countryId, state: state).contains(kind) ? 1.0 : 0.0;
}

/// 0 — страна ни от чего не зависит, 1 — импортирует всё.
double resourceDependence(String countryId, {WorldState? state}) {
  return resourceImports(countryId, state: state).length /
      ResourceKind.values.length;
}

/// Насколько страны полезны друг другу как торговые партнёры.
double resourceComplementarity(String a, String b, {WorldState? state}) {
  final exportsA = resourceExports(a, state: state);
  final exportsB = resourceExports(b, state: state);
  var score = 0;
  for (final kind in ResourceKind.values) {
    if (exportsA.contains(kind) && !exportsB.contains(kind)) score += 1;
    if (exportsB.contains(kind) && !exportsA.contains(kind)) score += 1;
  }
  return 1 + score * 0.06;
}

/// Санкции сильнее бьют по стране, которая зависит от импорта ресурсов
/// отправителя.
double resourceSanctionMultiplier(
  WorldState state,
  String senderId,
  String targetId,
) {
  final senderExports = resourceExports(senderId, state: state);
  final targetImports = resourceImports(targetId, state: state);
  final overlap = senderExports.intersection(targetImports).length;
  return 1 + overlap * 0.2;
}

String resourceProfileLabel(String countryId, {WorldState? state}) {
  final exports = resourceExports(countryId, state: state);
  if (exports.isEmpty) return 'Импортёр ресурсов';
  return 'Экспорт: ${exports.map((kind) => kind.label.toLowerCase()).join(', ')}';
}

/// Доля импорта, которую страна может получить на открытом мировом рынке.
const double resourceMarketSupply = 0.62;

const double _tradePartnerSupply = 0.12;
const double _economicUnionSupply = 0.16;
const double _tradeAllianceSupply = 0.08;
const double _sanctionSupplyLoss = 0.10;
const double _embargoSupplyLoss = 0.18;
const double _warSupplyLoss = 0.06;
const double _blockadeSupplyLoss = 0.45;

/// Источник поставки ресурса: мировой рынок, конкретный партнёр или
/// собственное производство.
class ResourceSupplySource {
  const ResourceSupplySource({
    required this.kind,
    required this.share,
    required this.label,
    this.partnerId,
    this.market = false,
  });

  final ResourceKind kind;
  final double share;
  final String label;

  /// `null` для мирового рынка и внутреннего производства.
  final String? partnerId;

  /// Источник — открытый мировой рынок (а не собственное производство).
  /// Признак хранится явно, чтобы не зависеть от локализованной подписи.
  final bool market;

  bool get isMarket => market;
}

/// Оценка морской блокады: кто блокирует и насколько сильно.
class BlockadeInfo {
  const BlockadeInfo({required this.enemyId, required this.pressure});

  final String enemyId;

  /// 0…1: отношение военной мощи блокирующего к силе цели.
  final double pressure;

  /// Во сколько раз падает морской импорт.
  double get supplyMultiplier => 1 - _blockadeSupplyLoss * pressure;

  /// На сколько процентов сокращается снабжение.
  int get supplyLossPercent => ((1 - supplyMultiplier) * 100).round();
}

List<Embargo> activeEmbargoesBy(WorldState state, String senderId) {
  return state.embargoes
      .where(
        (embargo) =>
            embargo.senderId == senderId && embargo.isActiveOn(state.day),
      )
      .toList(growable: false);
}

List<Embargo> activeEmbargoesAgainst(WorldState state, String targetId) {
  return state.embargoes
      .where(
        (embargo) =>
            embargo.targetId == targetId && embargo.isActiveOn(state.day),
      )
      .toList(growable: false);
}

bool hasEmbargoBy(WorldState state, String senderId, String targetId) {
  return state.embargoes.any(
    (embargo) =>
        embargo.senderId == senderId &&
        embargo.targetId == targetId &&
        embargo.isActiveOn(state.day),
  );
}

bool isEmbargoedFor(
  WorldState state,
  String senderId,
  String targetId,
  ResourceKind kind,
) {
  return state.embargoes.any(
    (embargo) =>
        embargo.senderId == senderId &&
        embargo.targetId == targetId &&
        embargo.isActiveOn(state.day) &&
        embargo.covers(kind),
  );
}

bool _atWar(WorldState state, String a, String b) {
  return state.wars.any(
    (war) =>
        (war.isAttackerSide(a) && war.isDefenderSide(b)) ||
        (war.isDefenderSide(a) && war.isAttackerSide(b)),
  );
}

bool _broadSanction(WorldState state, String senderId, String targetId) {
  return state.sanctions.any(
    (sanction) =>
        sanction.senderId == senderId &&
        sanction.targetId == targetId &&
        sanction.isActiveOn(state.day),
  );
}

bool _partnerBlockedForKind(
  WorldState state,
  String partnerId,
  String countryId,
  ResourceKind kind,
) {
  if (_atWar(state, partnerId, countryId)) return true;
  if (_broadSanction(state, partnerId, countryId)) return true;
  return isEmbargoedFor(state, partnerId, countryId, kind);
}

/// Считает снабжение ресурсом и при необходимости собирает источники.
///
/// Функция детерминирована: потоки не хранятся в сохранении, а выводятся
/// из договоров, союзов, санкций, эмбарго и войн.
double _resourceSupplyInternal(
  WorldState state,
  String countryId,
  ResourceKind kind, {
  List<ResourceSupplySource>? collector,
}) {
  if (resourceExports(countryId, state: state).contains(kind)) {
    collector?.add(
      ResourceSupplySource(
        kind: kind,
        share: 1,
        label: 'Собственное производство',
      ),
    );
    return 1;
  }

  final blockade = blockadeAgainst(state, countryId);
  final multiplier = blockade == null ? 1.0 : blockade.supplyMultiplier;
  final seenPartners = <String>{};
  var partnerTotal = 0.0;

  // Даже страна-импортёр частично закрывает потребность своим производством:
  // полной зависимости «всё или ничего» не бывает.
  final country = state.countries[countryId];
  var domestic = 0.0;
  if (country != null) {
    final base = switch (kind) {
      ResourceKind.food => 0.22,
      ResourceKind.energy => 0.14,
      ResourceKind.metals => 0.12,
      ResourceKind.technology => 0.06,
    };
    final incomeBonus = (country.gdpPerCapita / 120000).clamp(0.0, 0.12);
    final sizeBonus = country.population >= 50 ? 0.05 : 0.0;
    final partialBonus =
        _partialProducers[kind]?.contains(countryId) == true ? 0.12 : 0.0;
    domestic = (base + incomeBonus + sizeBonus + partialBonus)
        .clamp(0.0, 0.55)
        .toDouble();
    collector?.add(
      ResourceSupplySource(
        kind: kind,
        share: domestic,
        label: 'Внутреннее производство',
      ),
    );
  }

  void addPartner(String partnerId, double share) {
    if (partnerId == countryId) return;
    final partner = state.countries[partnerId];
    if (partner == null || partner.collapsed || !partner.sovereign) return;
    if (!resourceExports(partnerId, state: state).contains(kind)) return;
    if (_partnerBlockedForKind(state, partnerId, countryId, kind)) return;
    if (!seenPartners.add(partnerId)) return;
    final scaled = share * multiplier;
    partnerTotal += scaled;
    collector?.add(
      ResourceSupplySource(
        kind: kind,
        share: scaled,
        partnerId: partnerId,
        label: partner.name,
      ),
    );
  }

  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    final share = switch (treaty.type) {
      TreatyType.tradeAgreement => _tradePartnerSupply,
      TreatyType.economicUnion => _economicUnionSupply,
      _ => 0.0,
    };
    if (share <= 0) continue;
    addPartner(treaty.other(countryId), share);
  }

  for (final alliance in state.alliances) {
    if (alliance.type != AllianceType.trade || !alliance.involves(countryId)) {
      continue;
    }
    for (final partnerId in alliance.members) {
      if (partnerId == countryId) continue;
      addPartner(partnerId, _tradeAllianceSupply);
    }
  }

  var marketLoss = 0.0;

  for (final sanction in state.sanctions) {
    if (!sanction.isActiveOn(state.day) ||
        sanction.targetId != countryId ||
        sanction.senderId == countryId) {
      continue;
    }
    if (resourceExports(sanction.senderId, state: state).contains(kind)) {
      marketLoss += _sanctionSupplyLoss;
    }
  }

  for (final embargo in state.embargoes) {
    if (!embargo.isActiveOn(state.day) ||
        embargo.targetId != countryId ||
        embargo.senderId == countryId ||
        !embargo.covers(kind)) {
      continue;
    }
    if (resourceExports(embargo.senderId, state: state).contains(kind)) {
      marketLoss += _embargoSupplyLoss;
    }
  }

  for (final war in state.wars) {
    if (!war.involves(countryId)) continue;
    final enemies = war.isAttackerSide(countryId)
        ? war.defenderSide
        : war.attackerSide;
    for (final enemyId in enemies) {
      if (resourceExports(enemyId, state: state).contains(kind)) {
        marketLoss += _warSupplyLoss;
      }
    }
  }

  final market =
      (resourceMarketSupply - marketLoss)
          .clamp(0.0, resourceMarketSupply)
          .toDouble() *
      multiplier;

  if (market > 0.001) {
    collector?.add(
      ResourceSupplySource(
        kind: kind,
        share: market,
        label: 'Мировой рынок',
        market: true,
      ),
    );
  }

  return (domestic + partnerTotal + market).clamp(0.0, 1.0).toDouble();
}

/// Все источники поставки ресурса [kind] для страны [countryId].
List<ResourceSupplySource> resourceSupplySources(
  WorldState state,
  String countryId,
  ResourceKind kind,
) {
  final sources = <ResourceSupplySource>[];
  _resourceSupplyInternal(state, countryId, kind, collector: sources);
  return sources;
}

/// 0…1: насколько полно страна закрывает потребность в ресурсе.
double resourceSupply(WorldState state, String countryId, ResourceKind kind) =>
    _resourceSupplyInternal(state, countryId, kind);

/// Средняя обеспеченность всеми ресурсами. 1 — полное снабжение.
double resourceSecurity(WorldState state, String countryId) {
  if (state.countries[countryId] == null) return 1;
  var total = 0.0;
  for (final kind in ResourceKind.values) {
    total += resourceSupply(state, countryId, kind);
  }
  return total / ResourceKind.values.length;
}

/// Вклад дефицита ресурсов в годовой рост ВВП: от 0 до −2%.
double resourceGrowthBonus(WorldState state, String countryId) {
  final security = resourceSecurity(state, countryId);
  if (security >= 0.999) return 0;
  return -((1 - security) * 0.02).clamp(0.0, 0.02).toDouble();
}

/// Базовая доля ВВП в год, которую даёт экспорт одного типа ресурса.
const double _resourceExportAnnualShare = 0.004;

/// Насколько дороже/ценнее ресурс на мировом рынке.
const Map<ResourceKind, double> _resourceExportPrice = {
  ResourceKind.energy: 1.2,
  ResourceKind.food: 0.9,
  ResourceKind.metals: 1.0,
  ResourceKind.technology: 1.5,
};

/// Относительный объём производства ресурса страной-экспортёром.
///
/// Крупные производители получают больше дохода на единицу ВВП, мелкие —
/// меньше; для стран без записи действует средний коэффициент 1.0.
const Map<String, Map<ResourceKind, double>> _exportScale = {
  'SAU': {ResourceKind.energy: 2.2},
  'RUS': {
    ResourceKind.energy: 1.8,
    ResourceKind.food: 1.2,
    ResourceKind.metals: 1.3,
  },
  'USA': {
    ResourceKind.energy: 1.5,
    ResourceKind.food: 1.6,
    ResourceKind.technology: 1.8,
    ResourceKind.metals: 0.8,
  },
  'ARE': {ResourceKind.energy: 1.2},
  'QAT': {ResourceKind.energy: 1.3},
  'KWT': {ResourceKind.energy: 1.0},
  'IRN': {ResourceKind.energy: 1.4},
  'IRQ': {ResourceKind.energy: 1.1},
  'NOR': {ResourceKind.energy: 1.3},
  'NGA': {ResourceKind.energy: 1.4},
  'VEN': {ResourceKind.energy: 1.2},
  'KAZ': {ResourceKind.energy: 1.2},
  'DZA': {ResourceKind.energy: 1.1},
  'AZE': {ResourceKind.energy: 0.8},
  'TKM': {ResourceKind.energy: 0.8},
  'CAN': {
    ResourceKind.energy: 1.2,
    ResourceKind.food: 1.2,
    ResourceKind.metals: 1.1,
  },
  'AUS': {ResourceKind.metals: 1.5, ResourceKind.food: 1.2},
  'BRA': {ResourceKind.food: 1.7, ResourceKind.metals: 1.3},
  'ARG': {ResourceKind.food: 1.4},
  'UKR': {ResourceKind.food: 1.4},
  'FRA': {ResourceKind.food: 1.3},
  'IND': {ResourceKind.food: 1.3},
  'THA': {ResourceKind.food: 1.1},
  'VNM': {ResourceKind.food: 1.1},
  'CHN': {ResourceKind.technology: 1.6, ResourceKind.metals: 1.1},
  'JPN': {ResourceKind.technology: 1.5},
  'DEU': {ResourceKind.technology: 1.4},
  'KOR': {ResourceKind.technology: 1.3},
  'TWN': {ResourceKind.technology: 1.3},
  'CHE': {ResourceKind.technology: 1.2},
  'NLD': {ResourceKind.technology: 1.2},
  'GBR': {ResourceKind.technology: 1.2},
  'CHL': {ResourceKind.metals: 1.5},
  'PER': {ResourceKind.metals: 1.2},
  'COD': {ResourceKind.metals: 1.2},
  'ZAF': {ResourceKind.metals: 1.2},
  'MNG': {ResourceKind.metals: 1.1},
  'IDN': {ResourceKind.metals: 1.1},
};

/// Бонус за каждого активного торгового партнёра, которому нужен ресурс.
const double _resourceExportPartnerBonus = 0.08;
const double _resourceExportPartnerBonusCap = 0.8;

final Expando<Map<ResourceKind, double>> _resourceDemandCache =
    Expando<Map<ResourceKind, double>>('resourceDemand');

Map<ResourceKind, double> _worldResourceDemand(WorldState state) {
  final cached = _resourceDemandCache[state];
  if (cached != null) return cached;

  var totalGdp = 0.0;
  final importerGdp = <ResourceKind, double>{
    for (final kind in ResourceKind.values) kind: 0.0,
  };
  for (final country in state.countries.values) {
    if (country.collapsed) continue;
    final gdp = math.max(0.0, country.gdp);
    totalGdp += gdp;
    final exports = resourceExports(country.id, state: state);
    for (final kind in ResourceKind.values) {
      if (!exports.contains(kind)) {
        importerGdp[kind] = (importerGdp[kind] ?? 0) + gdp;
      }
    }
  }

  final result = <ResourceKind, double>{};
  for (final kind in ResourceKind.values) {
    final share = totalGdp > 0 ? (importerGdp[kind] ?? 0) / totalGdp : 0.0;
    // Спрос выше, когда большая часть мирового ВВП вынуждена импортировать
    // этот ресурс. Диапазон фактора — примерно 0,8…1,3.
    result[kind] = (0.8 + share * 0.5).clamp(0.8, 1.3).toDouble();
  }
  _resourceDemandCache[state] = result;
  return result;
}

bool _exportRouteBlocked(
  WorldState state,
  String a,
  String b,
  ResourceKind kind,
) {
  if (state.wars.any(
    (war) =>
        (war.isAttackerSide(a) && war.isDefenderSide(b)) ||
        (war.isDefenderSide(a) && war.isAttackerSide(b)),
  )) {
    return true;
  }
  if (state.embargoes.any(
    (embargo) =>
        embargo.isActiveOn(state.day) &&
        embargo.covers(kind) &&
        ((embargo.senderId == a && embargo.targetId == b) ||
            (embargo.senderId == b && embargo.targetId == a)),
  )) {
    return true;
  }
  return state.sanctions.any(
    (sanction) =>
        sanction.isActiveOn(state.day) &&
        ((sanction.senderId == a && sanction.targetId == b) ||
            (sanction.senderId == b && sanction.targetId == a)),
  );
}

/// Партнёры, которым страна реально может продать ресурс [kind].
List<String> resourceExportPartners(
  WorldState state,
  String countryId,
  ResourceKind kind,
) {
  final partners = <String>{};

  void add(String partnerId) {
    if (partnerId == countryId) return;
    final partner = state.countries[partnerId];
    if (partner == null || partner.collapsed) return;
    if (resourceExports(partnerId, state: state).contains(kind)) return;
    if (_exportRouteBlocked(state, countryId, partnerId, kind)) return;
    partners.add(partnerId);
  }

  for (final treaty in state.treaties) {
    if (!treaty.isActiveOn(state.day) || !treaty.involves(countryId)) continue;
    if (treaty.type != TreatyType.tradeAgreement &&
        treaty.type != TreatyType.economicUnion) {
      continue;
    }
    add(treaty.other(countryId));
  }
  for (final alliance in state.alliances) {
    if (alliance.type != AllianceType.trade || !alliance.involves(countryId)) {
      continue;
    }
    for (final partnerId in alliance.members) {
      add(partnerId);
    }
  }
  return partners.toList(growable: false);
}

/// Один ресурсный экспортный поток страны.
class ResourceExportStream {
  const ResourceExportStream({
    required this.kind,
    required this.baseIncome,
    required this.demand,
    required this.priceFactor,
    required this.partners,
    required this.partnerFactor,
    required this.blockadeFactor,
    required this.income,
  });

  final ResourceKind kind;
  final double baseIncome;
  final double demand;
  final double priceFactor;
  final int partners;
  final double partnerFactor;
  final double blockadeFactor;
  final double income;
}

/// Расшифровка экспорта ресурсов: сколько даёт каждый ресурс и почему.
class ResourceExportBreakdown {
  const ResourceExportBreakdown({required this.streams});

  final List<ResourceExportStream> streams;

  double get total =>
      streams.fold<double>(0, (sum, stream) => sum + stream.income);

  double incomeFor(ResourceKind kind) {
    for (final stream in streams) {
      if (stream.kind == kind) return stream.income;
    }
    return 0;
  }

  int get partnerTotal =>
      streams.fold<int>(0, (sum, stream) => sum + stream.partners);
}

/// Ежедневный доход от экспорта ресурсов.
///
/// Простой вариант: страна экспортирует все типы ресурсов, которые у неё есть.
/// Мировой рынок даёт базовый спрос, а торговые партнёры — надбавку. Войны,
/// эмбарго, санкции и морская блокада уменьшают доход.
ResourceExportBreakdown resourceExportBreakdown(
  WorldState state,
  String countryId,
) {
  final country = state.countries[countryId];
  if (country == null || country.collapsed) {
    return const ResourceExportBreakdown(streams: []);
  }
  final exports = resourceExports(countryId, state: state);
  if (exports.isEmpty) return const ResourceExportBreakdown(streams: []);

  final demandByKind = _worldResourceDemand(state);
  final blockade = blockadeAgainst(state, countryId);
  final blockadeFactor = blockade?.supplyMultiplier ?? 1.0;
  final streams = <ResourceExportStream>[];
  for (final kind in exports) {
    final priceFactor = _resourceExportPrice[kind] ?? 1.0;
    final demand = demandByKind[kind] ?? 1.0;
    final partners = resourceExportPartners(state, countryId, kind);
    final partnerFactor =
        (1 +
                math.min(
                  _resourceExportPartnerBonusCap,
                  partners.length * _resourceExportPartnerBonus,
                ))
            .toDouble();
    final productionScale = _exportScale[countryId]?[kind] ?? 1.0;
    final productionShare = resourceProductionShare(state, countryId, kind);
    final baseIncome =
        country.gdp *
        _resourceExportAnnualShare *
        productionScale *
        (0.25 + 0.75 * productionShare) /
        365 *
        priceFactor;
    final income = baseIncome * demand * partnerFactor * blockadeFactor;
    if (income <= 0) continue;
    streams.add(
      ResourceExportStream(
        kind: kind,
        baseIncome: baseIncome,
        demand: demand,
        priceFactor: priceFactor,
        partners: partners.length,
        partnerFactor: partnerFactor,
        blockadeFactor: blockadeFactor,
        income: income,
      ),
    );
  }
  streams.sort((a, b) => b.income.compareTo(a.income));
  return ResourceExportBreakdown(streams: streams);
}

/// Суммарный ежедневный доход от экспорта ресурсов.
double resourceExportIncome(WorldState state, String countryId) =>
    resourceExportBreakdown(state, countryId).total;

/// Сильнейшая морская блокада против страны, если она есть.
BlockadeInfo? blockadeAgainst(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return null;
  if (isLandlockedCountry(state, countryId)) return null;

  BlockadeInfo? best;
  for (final war in state.wars) {
    if (!war.involves(countryId)) continue;
    final enemies = war.isAttackerSide(countryId)
        ? war.defenderSide
        : war.attackerSide;
    for (final enemyId in enemies) {
      final enemy = state.countries[enemyId];
      if (enemy == null || enemy.collapsed) continue;
      if (isLandlockedCountry(state, enemyId)) continue;
      // Блокада — это прежде всего флот и технологии, а не просто размер
      // армии: сильная сухопутная страна без флота давит слабее.
      final enemyNavy = (enemy.armyComposition['navy'] ?? 0.02).clamp(
        0.0,
        0.5,
      );
      final ownNavy = (country.armyComposition['navy'] ?? 0.02).clamp(
        0.0,
        0.5,
      );
      final blockPower =
          enemy.army *
          (0.25 + enemyNavy * 6.0) *
          (0.8 + enemy.tech * 0.04);
      final ownPower =
          country.army *
          (0.35 + ownNavy * 5.0) *
          (0.8 + country.tech * 0.04);
      final pressure = (blockPower /
              math.max(0.1, blockPower + ownPower))
          .clamp(0.0, 1.0)
          .toDouble();
      if (pressure <= 0.05) continue;
      if (best == null || pressure > best.pressure) {
        best = BlockadeInfo(enemyId: enemyId, pressure: pressure);
      }
    }
  }
  return best;
}

String resourceSupplyLabel(double supply) {
  if (supply >= 0.95) return 'Полное снабжение';
  if (supply >= 0.8) return 'Небольшой дефицит';
  if (supply >= 0.6) return 'Заметный дефицит';
  if (supply >= 0.4) return 'Сильный дефицит';
  return 'Критический дефицит';
}
