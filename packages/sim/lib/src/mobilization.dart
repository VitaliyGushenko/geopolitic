import 'dart:math' as math;

import 'models.dart';
import 'war.dart';

/// Сколько дней должно пройти между мобилизациями одной страны.
const int mobilizationCooldownDays = 30;

/// Какая доля доступных людских ресурсов призывается при всеобщей мобилизации.
const double mobilizationManpowerShare = 0.5;

/// Какая доля доступных людских ресурсов призывается при частичной мобилизации.
const double partialMobilizationManpowerShare = 0.25;

/// Насколько всеобщая мобилизация снижает стабильность.
const double mobilizationStabilityCost = 6;

/// Насколько частичная мобилизация снижает стабильность.
const double partialMobilizationStabilityCost = 3;

/// Минимальный призыв, который имеет смысл объявлять, тыс.
const double mobilizationMinRecruits = 1;

/// Сколько дней спокойствия нужно, чтобы ИИ свернул мобилизацию.
const int mobilizationCalmDays = 5;

/// План мобилизации: сколько можно призвать и чего это стоит.
class MobilizationPlan {
  const MobilizationPlan({
    required this.target,
    required this.current,
    required this.recruits,
    required this.cost,
    required this.stabilityCost,
    this.blockReason,
  });

  /// Уровень, который будет объявлен.
  final MobilizationLevel target;

  /// Текущий уровень мобилизации.
  final MobilizationLevel current;

  /// Сколько тысяч солдат будет призвано дополнительно.
  final double recruits;

  /// Стоимость призыва, млрд USD.
  final double cost;

  /// Потеря стабильности.
  final double stabilityCost;

  /// Причина, по которой мобилизация недоступна; null — доступна.
  final String? blockReason;

  bool get available =>
      blockReason == null && recruits >= mobilizationMinRecruits;

  /// Это повышение уже объявленной мобилизации, а не первая мобилизация.
  bool get isUpgrade =>
      current != MobilizationLevel.none && target.index > current.index;
}

MobilizationPlan _blocked(
  String reason, {
  required MobilizationLevel target,
  required MobilizationLevel current,
}) => MobilizationPlan(
  target: target,
  current: current,
  recruits: 0,
  cost: 0,
  stabilityCost: target == MobilizationLevel.partial
      ? partialMobilizationStabilityCost
      : mobilizationStabilityCost,
  blockReason: reason,
);

/// План мобилизации до уровня [target].
MobilizationPlan mobilizationPlan(
  WorldState state,
  String countryId, {
  MobilizationLevel target = MobilizationLevel.full,
  bool ignoreCooldown = false,
}) {
  final country = state.countries[countryId];
  if (country == null) {
    return _blocked(
      'Страна не найдена',
      target: target,
      current: MobilizationLevel.none,
    );
  }
  final current = country.mobilization;
  if (target == MobilizationLevel.none) {
    return _blocked(
      'Уровень мобилизации не выбран',
      target: target,
      current: current,
    );
  }
  if (target.index <= current.index) {
    return _blocked(
      current == MobilizationLevel.full
          ? 'Всеобщая мобилизация уже объявлена'
          : 'Частичная мобилизация уже объявлена',
      target: target,
      current: current,
    );
  }

  final atWar = state.wars.any((war) => war.involves(countryId));
  if (target == MobilizationLevel.full && !atWar) {
    return _blocked(
      'Всеобщая мобилизация возможна только во время войны',
      target: target,
      current: current,
    );
  }
  final recentThreat =
      country.lastThreatDay != neverThreatenedDay &&
      state.day - country.lastThreatDay <= 14;
  if (target == MobilizationLevel.partial && !atWar && !recentThreat) {
    return _blocked(
      'Частичная мобилизация возможна при угрозе у границы или войне',
      target: target,
      current: current,
    );
  }

  // Повышение частичной мобилизации до всеобщей не ждёт кулдаун:
  // это продолжение уже начатого призыва.
  if (current == MobilizationLevel.none && !ignoreCooldown) {
    final since = state.day - country.mobilizedDay;
    if (since < mobilizationCooldownDays) {
      return _blocked(
        'Мобилизация была $since дн. назад: повторная через '
        '${mobilizationCooldownDays - since} дн.',
        target: target,
        current: current,
      );
    }
  }
  if (country.stability < 15) {
    return _blocked(
      'Стабильность слишком низкая для мобилизации',
      target: target,
      current: current,
    );
  }

  // При переходе partial → full добираем долю от оставшихся людских
  // ресурсов так, чтобы суммарный призыв был как у всеобщей мобилизации.
  final double share;
  if (current == MobilizationLevel.none) {
    share = target.manpowerShare;
  } else {
    share =
        (MobilizationLevel.full.manpowerShare - current.manpowerShare) /
        (1 - current.manpowerShare);
  }

  final costPerThousand = math.max(0.0005, country.gdp * 0.00002);
  final byManpower = country.manpower * 1000 * share;
  final byArmy = math.max(0.0, country.population * 20 - country.army);
  final byTreasury = country.treasury / costPerThousand;
  final recruits = math.max(
    0.0,
    math.min(math.min(byManpower, byArmy), byTreasury),
  );
  if (recruits < mobilizationMinRecruits) {
    return _blocked(
      'Нет людских ресурсов или средств в казне',
      target: target,
      current: current,
    );
  }
  return MobilizationPlan(
    target: target,
    current: current,
    recruits: recruits,
    cost: recruits * costPerThousand,
    stabilityCost: target == MobilizationLevel.partial
        ? partialMobilizationStabilityCost
        : mobilizationStabilityCost,
  );
}

/// Объявляет мобилизацию: разовый крупный призыв за счёт казны и стабильности.
WorldState mobilizeCountry(
  WorldState state,
  String countryId, {
  MobilizationLevel target = MobilizationLevel.full,
  bool withNews = true,
  bool ignoreCooldown = false,
}) {
  final plan = mobilizationPlan(
    state,
    countryId,
    target: target,
    ignoreCooldown: ignoreCooldown,
  );
  if (!plan.available) return state;
  final country = state.countries[countryId]!;
  final updated = country.copyWith(
    army: country.army + plan.recruits,
    manpower: math.max(0.0, country.manpower - plan.recruits / 1000),
    treasury: math.max(0.0, country.treasury - plan.cost),
    stability: (country.stability - plan.stabilityCost).clamp(0.0, 100.0),
    mobilizedDay: state.day,
    mobilization: target,
    mobilizationRaised: country.mobilizationRaised + plan.recruits,
  );
  var next = state.copyWith(
    countries: {...state.countries, countryId: updated},
  );
  if (withNews) {
    next = next.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: plan.isUpgrade
              ? 'Всеобщая мобилизация'
              : target == MobilizationLevel.partial
              ? 'Частичная мобилизация'
              : 'Всеобщая мобилизация',
          body:
              '${country.name} объявила ${target == MobilizationLevel.partial ? 'частичную' : 'всеобщую'} '
              'мобилизацию: в армию призвано '
              '${plan.recruits.toStringAsFixed(1)} тыс. солдат. '
              'Экономика несёт повышенные расходы, пока мобилизация '
              'не будет отменена.',
          type: 'military',
          importance: NewsImportance.major,
        ),
        ...next.news,
      ].take(80).toList(growable: false),
    );
  }
  return next;
}

/// Отменяет мобилизацию: призванные возвращаются к мирной жизни.
WorldState demobilizeCountry(
  WorldState state,
  String countryId, {
  bool withNews = true,
}) {
  final country = state.countries[countryId];
  if (country == null || !country.mobilization.isActive) return state;
  return _releaseMobilized(
    state,
    countryId,
    release: country.mobilizationRaised,
    level: MobilizationLevel.none,
    title: 'Демобилизация',
    body:
        '${country.name} свернула мобилизацию: '
        'RELEASED тыс. солдат возвращены к мирной жизни. '
        'Нагрузка на экономику снижена.',
    withNews: withNews,
  );
}

/// Понижает всеобщую мобилизацию до частичной, если война кончилась,
/// но у границы всё ещё есть чужие войска.
WorldState demoteMobilization(
  WorldState state,
  String countryId, {
  bool withNews = true,
}) {
  final country = state.countries[countryId];
  if (country == null || country.mobilization != MobilizationLevel.full) {
    return state;
  }
  return _releaseMobilized(
    state,
    countryId,
    release: country.mobilizationRaised * 0.5,
    level: MobilizationLevel.partial,
    title: 'Частичная демобилизация',
    body:
        '${country.name} свернула всеобщую мобилизацию до частичной: '
        'RELEASED тыс. солдат возвращены к мирной жизни. '
        'Нагрузка на экономику снижена.',
    withNews: withNews,
  );
}

WorldState _releaseMobilized(
  WorldState state,
  String countryId, {
  required double release,
  required MobilizationLevel level,
  required String title,
  required String body,
  bool withNews = true,
}) {
  final country = state.countries[countryId];
  if (country == null) return state;

  final released = math.min(release, country.army);
  final newArmy = math.max(0.0, country.army - released);
  final regions = <String, RegionState>{...state.regions};
  var deployed = 0.0;
  for (final region in regions.values) {
    if (region.controllerId == countryId) deployed += region.troops;
  }
  if (deployed > newArmy) {
    final owned =
        regions.values
            .where((region) => region.controllerId == countryId)
            .toList()
          ..sort((a, b) => b.troops.compareTo(a.troops));
    var excess = deployed - newArmy;
    for (final region in owned) {
      if (excess <= 0) break;
      final cut = math.min(region.troops, excess);
      regions[region.id] = region.copyWith(troops: region.troops - cut);
      excess -= cut;
    }
  }

  final updated = country.copyWith(
    army: newArmy,
    manpower: math.min(
      country.population * 0.02,
      country.manpower + released / 1000,
    ),
    mobilization: level,
    mobilizationRaised: level == MobilizationLevel.none
        ? 0
        : math.max(0.0, country.mobilizationRaised - released),
    mobilizedDay: state.day,
  );
  var next = state.copyWith(
    regions: regions,
    countries: {...state.countries, countryId: updated},
  );
  if (withNews) {
    next = next.copyWith(
      news: [
        NewsItem(
          day: state.day,
          title: title,
          body: body.replaceFirst('RELEASED', released.toStringAsFixed(1)),
          type: 'military',
          importance: NewsImportance.normal,
        ),
        ...next.news,
      ].take(80).toList(growable: false),
    );
  }
  return next;
}

/// Мобилизация игрока.
WorldState mobilizePlayer(
  WorldState state, {
  MobilizationLevel target = MobilizationLevel.full,
}) {
  return mobilizeCountry(state, state.playerCountryId, target: target);
}

/// Отмена мобилизации игроком.
WorldState demobilizePlayer(WorldState state) {
  return demobilizeCountry(state, state.playerCountryId);
}

/// ИИ мобилизуется, когда проигрывает войну.
WorldState aiMobilizeIfLosing(
  WorldState state,
  String countryId, {
  int losingScore = -25,
}) {
  var losing = false;
  for (final war in state.wars) {
    if (!war.involves(countryId)) continue;
    if (warScoreFor(state, war, countryId) <= losingScore) {
      losing = true;
      break;
    }
  }
  if (!losing) return state;
  return mobilizeCountry(state, countryId);
}

/// ИИ отвечает на сосредоточение чужих войск частичной мобилизацией.
WorldState aiPartlyMobilizeIfThreatened(WorldState state, String countryId) {
  final country = state.countries[countryId];
  if (country == null) return state;
  if (country.mobilization != MobilizationLevel.none) return state;
  if (state.wars.any((war) => war.involves(countryId))) return state;
  return mobilizeCountry(state, countryId, target: MobilizationLevel.partial);
}

/// Сворачивает мобилизацию, когда войны больше нет.
/// Всеобщая после мира сразу понижается до частичной, если у границы
/// всё ещё стоят чужие войска, и снимается полностью, когда угроза ушла.
WorldState demobilizeIfCalm(
  WorldState state,
  String countryId, {
  required bool threatened,
}) {
  final country = state.countries[countryId];
  if (country == null || !country.mobilization.isActive) return state;
  if (state.wars.any((war) => war.involves(countryId))) return state;

  if (country.mobilization == MobilizationLevel.full) {
    if (threatened) return demoteMobilization(state, countryId);
    return demobilizeCountry(state, countryId);
  }

  if (threatened) return state;
  if (country.lastThreatDay != neverThreatenedDay &&
      state.day - country.lastThreatDay < mobilizationCalmDays) {
    return state;
  }
  return demobilizeCountry(state, countryId);
}
