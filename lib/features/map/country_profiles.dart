import 'dart:convert';

import 'package:flutter/services.dart';

/// Стартовый профиль страны из открытых данных (Всемирный банк, МВФ)
/// с прозрачным fallback для стран без ряда.
class CountryProfile {
  const CountryProfile({
    required this.taxRate,
    required this.militaryShare,
    required this.socialShare,
    required this.intelShare,
    required this.infraShare,
    required this.researchShare,
    required this.debtRatio,
    required this.treasuryRatio,
    required this.stability,
    required this.corruption,
    required this.infrastructure,
    required this.tech,
    required this.armyShare,
    required this.manpowerShare,
    required this.government,
    required this.researchFocus,
    this.unemployment,
  });

  final double taxRate;
  final double militaryShare;
  final double socialShare;
  final double intelShare;
  final double infraShare;
  final double researchShare;
  final double debtRatio;
  final double treasuryRatio;
  final double stability;
  final double corruption;
  final double infrastructure;
  final double tech;

  /// Доля вооружённых сил от населения (0.002 = 0.2%).
  final double armyShare;

  /// Доля людских резервов от населения.
  final double manpowerShare;

  /// 'democracy', 'authoritarian' или 'hybrid'.
  final String government;

  /// 'balanced', 'technology', 'economy', 'infrastructure',
  /// 'military', 'intelligence'.
  final String researchFocus;

  final double? unemployment;

  factory CountryProfile.fromJson(Map<String, dynamic> json) {
    double read(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;

    return CountryProfile(
      taxRate: read('taxRate', 0.28),
      militaryShare: read('militaryShare', 0.02),
      socialShare: read('socialShare', 0.12),
      intelShare: read('intelShare', 0.005),
      infraShare: read('infraShare', 0.03),
      researchShare: read('researchShare', 0.01),
      debtRatio: read('debtRatio', 0.4),
      treasuryRatio: read('treasuryRatio', 0.03),
      stability: read('stability', 70),
      corruption: read('corruption', 15),
      infrastructure: read('infrastructure', 65),
      tech: read('tech', 5),
      armyShare: read('armyShare', 0.002),
      manpowerShare: read('manpowerShare', 0.005),
      government: json['government']?.toString() ?? 'hybrid',
      researchFocus: json['researchFocus']?.toString() ?? 'balanced',
      unemployment: (json['unemployment'] as num?)?.toDouble(),
    );
  }
}

/// Набор стартовых профилей всех стран карты.
class CountryProfiles {
  const CountryProfiles(this.countries);

  final Map<String, CountryProfile> countries;

  CountryProfile? profileOf(String countryId) => countries[countryId];

  factory CountryProfiles.fromJson(Map<String, dynamic> json) {
    final raw = json['countries'] as Map<String, dynamic>? ?? {};
    final result = <String, CountryProfile>{};
    raw.forEach((id, value) {
      if (value is Map<String, dynamic>) {
        result[id] = CountryProfile.fromJson(value);
      }
    });
    return CountryProfiles(result);
  }

  static Future<CountryProfiles> load() async {
    final source = await rootBundle.loadString(
      'assets/map/country_profiles.json',
    );
    return CountryProfiles.fromJson(jsonDecode(source) as Map<String, dynamic>);
  }
}
