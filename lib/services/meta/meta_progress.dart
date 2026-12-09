import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import '../game/seed_code.dart';

/// Одна завершённая партия в локальной истории.
class RunRecord {
  const RunRecord({
    required this.id,
    required this.date,
    required this.countryId,
    required this.countryName,
    required this.ambition,
    required this.difficulty,
    required this.endReason,
    required this.seedCode,
    required this.scenario,
    required this.challenge,
    required this.horizonDays,
    required this.days,
    required this.rank,
    required this.totalCountries,
    required this.score,
    required this.success,
    required this.gdp,
    required this.regions,
    required this.stability,
    required this.wars,
    required this.alliances,
    required this.debtRatio,
  });

  final String id;
  final String date;
  final String countryId;
  final String countryName;
  final String ambition;
  final String difficulty;
  final String endReason;
  final String seedCode;
  final String scenario;
  final String challenge;
  final int horizonDays;
  final int days;
  final int rank;
  final int totalCountries;
  final double score;
  final bool success;
  final double gdp;
  final int regions;
  final double stability;
  final int wars;
  final int alliances;
  final double debtRatio;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'countryId': countryId,
    'countryName': countryName,
    'ambition': ambition,
    'difficulty': difficulty,
    'endReason': endReason,
    'seedCode': seedCode,
    'scenario': scenario,
    'challenge': challenge,
    'horizonDays': horizonDays,
    'days': days,
    'rank': rank,
    'totalCountries': totalCountries,
    'score': score,
    'success': success,
    'gdp': gdp,
    'regions': regions,
    'stability': stability,
    'wars': wars,
    'alliances': alliances,
    'debtRatio': debtRatio,
  };

  factory RunRecord.fromJson(Map<String, dynamic> json) {
    double number(String key) => (json[key] as num?)?.toDouble() ?? 0;
    int integer(String key) => (json[key] as num?)?.toInt() ?? 0;
    return RunRecord(
      id: json['id']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      countryId: json['countryId']?.toString() ?? '',
      countryName: json['countryName']?.toString() ?? '',
      ambition: json['ambition']?.toString() ?? '',
      difficulty: json['difficulty']?.toString() ?? '',
      endReason: json['endReason']?.toString() ?? '',
      seedCode: json['seedCode']?.toString() ?? '',
      scenario: json['scenario']?.toString() ?? '',
      challenge: json['challenge']?.toString() ?? '',
      horizonDays: integer('horizonDays'),
      days: integer('days'),
      rank: integer('rank'),
      totalCountries: integer('totalCountries'),
      score: number('score'),
      success: json['success'] == true,
      gdp: number('gdp'),
      regions: integer('regions'),
      stability: number('stability'),
      wars: integer('wars'),
      alliances: integer('alliances'),
      debtRatio: number('debtRatio'),
    );
  }
}

/// Описание достижения.
class AchievementDefinition {
  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.body,
  });

  final String id;
  final String title;
  final String body;
}

const List<AchievementDefinition> achievementDefinitions = [
  AchievementDefinition(
    id: 'first_run',
    title: 'Первая партия',
    body: 'Завершить хотя бы одну партию.',
  ),
  AchievementDefinition(
    id: 'first_win',
    title: 'Первая победа',
    body: 'Выполнить национальную цель.',
  ),
  AchievementDefinition(
    id: 'top_10',
    title: 'Великая держава',
    body: 'Войти в топ-10 мира.',
  ),
  AchievementDefinition(
    id: 'top_1',
    title: 'Гегемон',
    body: 'Занять первое место в мире.',
  ),
  AchievementDefinition(
    id: 'small_power',
    title: 'Мал, да удал',
    body: 'Победить страной с ВВП меньше 100 млрд.',
  ),
  AchievementDefinition(
    id: 'pacifist',
    title: 'Тихая гавань',
    body: 'Выполнить цель, не участвуя в войнах.',
  ),
  AchievementDefinition(
    id: 'coalition_builder',
    title: 'Союзник',
    body: 'Иметь 5 и более союзов одновременно.',
  ),
  AchievementDefinition(
    id: 'debt_free',
    title: 'Без долгов',
    body: 'Завершить партию с долгом меньше 20% ВВП.',
  ),
  AchievementDefinition(
    id: 'stable',
    title: 'Стабильность',
    body: 'Завершить партию со стабильностью 90+.',
  ),
  AchievementDefinition(
    id: 'marathon',
    title: 'Марафон',
    body: 'Дойти до конца пятилетки.',
  ),
  AchievementDefinition(
    id: 'trade_empire',
    title: 'Торговая держава',
    body: 'Победить с амбицией «Торговая держава».',
  ),
  AchievementDefinition(
    id: 'regional_leader',
    title: 'Региональный лидер',
    body: 'Победить с амбицией «Региональный лидер».',
  ),
  AchievementDefinition(
    id: 'rich_win',
    title: 'Экономическое чудо',
    body: 'Победить с ВВП 2 000 млрд и выше.',
  ),
  AchievementDefinition(
    id: 'tiny_win',
    title: 'Карлик-победитель',
    body: 'Победить с ВВП меньше 50 млрд.',
  ),
  AchievementDefinition(
    id: 'high_score',
    title: 'Высокий результат',
    body: 'Завершить партию с индексом влияния 80+.',
  ),
  AchievementDefinition(
    id: 'fast_win',
    title: 'Быстрая смена',
    body: 'Выполнить цель за первый год.',
  ),
  AchievementDefinition(
    id: 'war_veteran',
    title: 'Ветеран',
    body: 'Участвовать в трёх войнах за партию.',
  ),
  AchievementDefinition(
    id: 'peaceful_long',
    title: 'Пять лет мира',
    body: 'Дойти до конца пятилетки без войн.',
  ),
  AchievementDefinition(
    id: 'low_debt_win',
    title: 'Кредит доверия',
    body: 'Победить с долгом не выше 30% ВВП.',
  ),
  AchievementDefinition(
    id: 'stability_win',
    title: 'Твёрдая рука',
    body: 'Победить со стабильностью 85+.',
  ),
  AchievementDefinition(
    id: 'alliance_win',
    title: 'Хороший партнёр',
    body: 'Победить, имея три союза.',
  ),
  AchievementDefinition(
    id: 'top_5',
    title: 'Пятёрка сильнейших',
    body: 'Войти в топ-5 мира.',
  ),
  AchievementDefinition(
    id: 'five_runs',
    title: 'Пять партий',
    body: 'Завершить пять партий.',
  ),
  AchievementDefinition(
    id: 'all_ambitions',
    title: 'Все дороги',
    body: 'Победить с каждой из четырёх амбиций.',
  ),
  AchievementDefinition(
    id: 'first_challenge',
    title: 'Первый вызов',
    body: 'Пройти любое испытание.',
  ),
  AchievementDefinition(
    id: 'challenge_master',
    title: 'Мастер вызовов',
    body: 'Пройти пять разных испытаний.',
  ),
  AchievementDefinition(
    id: 'short_win',
    title: 'Короткая смена',
    body: 'Победить в партии длиной 365 дней.',
  ),
  AchievementDefinition(
    id: 'marathon_win',
    title: 'Марафонец',
    body: 'Победить в партии длиной 3650 дней.',
  ),
];

class MetaProgress {
  const MetaProgress({required this.runs, required this.unlocked});

  final List<RunRecord> runs;
  final Set<String> unlocked;

  bool has(String id) => unlocked.contains(id);

  int get unlockedCount =>
      achievementDefinitions.where((item) => has(item.id)).length;

  /// Лучший результат по каждой паре «страна + сложность».
  List<RunRecord> get countryRecords {
    final best = <String, RunRecord>{};
    for (final run in runs) {
      final key = '${run.countryId}|${run.difficulty}';
      final current = best[key];
      if (current == null || run.score > current.score) best[key] = run;
    }
    final records = best.values.toList(growable: false);
    return records..sort((a, b) => b.score.compareTo(a.score));
  }

  /// Испытания, которые уже пройдены хотя бы раз.
  Set<String> get completedChallenges => {
    for (final run in runs)
      if (run.success && run.challenge.isNotEmpty) run.challenge,
  };
}

/// Локальная история партий и достижения. Не требует облака.
class MetaProgressRepository {
  MetaProgressRepository({Directory? directory})
    : _directoryOverride = directory;

  static const String _fileName = 'meta_progress.json';
  static const MethodChannel _channel = MethodChannel('geopolitica/updater');
  final Directory? _directoryOverride;

  Future<MetaProgress> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) {
        return const MetaProgress(runs: [], unlocked: {});
      }
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map<String, dynamic>) {
        return const MetaProgress(runs: [], unlocked: {});
      }
      final runs = <RunRecord>[];
      final rawRuns = raw['runs'];
      if (rawRuns is List) {
        for (final item in rawRuns) {
          if (item is Map<String, dynamic>) {
            final run = RunRecord.fromJson(item);
            if (run.id.isNotEmpty) runs.add(run);
          }
        }
      }
      final unlocked = <String>{};
      final rawUnlocked = raw['unlocked'];
      if (rawUnlocked is List) {
        for (final item in rawUnlocked) {
          final id = item?.toString() ?? '';
          if (id.isNotEmpty) unlocked.add(id);
        }
      }
      return MetaProgress(runs: runs, unlocked: unlocked);
    } catch (_) {
      return const MetaProgress(runs: [], unlocked: {});
    }
  }

  Future<MetaProgress> recordRun(sim.WorldState state) async {
    final end = state.gameEnd;
    if (end == null) return load();
    final country = state.player;
    final ranking = sim.buildWorldRanking(state);
    final ambition = sim.evaluateAmbition(state, ranking);
    final regions = state.regions.values
        .where((region) => region.ownerId == country.id)
        .length;
    final wars = state.wars.where((war) => war.involves(country.id)).length;
    final alliances = state.alliances
        .where((alliance) => alliance.involves(country.id))
        .length;
    final record = RunRecord(
      id: '${state.seed}|${country.id}|${end.day}|${end.reason.code}',
      date: DateTime.now().toIso8601String(),
      countryId: country.id,
      countryName: country.name,
      ambition: state.ambition.label,
      difficulty: state.aiDifficulty.label,
      endReason: end.reason == sim.GameEndReason.timeLimit
          ? 'Смена завершена (${state.horizonDays} дн.)'
          : end.reason.label,
      seedCode: SeedCode.encode(state.seed),
      scenario: state.scenarioCode,
      challenge: state.challenge == sim.GameChallenge.none
          ? ''
          : state.challenge.label,
      horizonDays: state.horizonDays,
      days: end.day,
      rank: end.rank,
      totalCountries: end.totalCountries,
      score: end.score,
      success: ambition.success,
      gdp: country.gdp,
      regions: regions,
      stability: country.stability,
      wars: wars,
      alliances: alliances,
      debtRatio: country.debtRatio,
    );
    final current = await load();
    if (current.runs.any((item) => item.id == record.id)) return current;
    final runs = [record, ...current.runs].take(30).toList(growable: false);
    final unlocked = <String>{...current.unlocked};
    void unlock(String id) => unlocked.add(id);
    unlock('first_run');
    if (record.success) unlock('first_win');
    if (record.rank <= 10) unlock('top_10');
    if (record.rank == 1) unlock('top_1');
    if (record.success && record.gdp < 100) unlock('small_power');
    if (record.success && record.wars == 0) unlock('pacifist');
    if (record.alliances >= 5) unlock('coalition_builder');
    if (record.debtRatio < 0.2) unlock('debt_free');
    if (record.stability >= 90) unlock('stable');
    if (record.days >= 1825) unlock('marathon');
    if (record.success && record.ambition == 'Торговая держава') {
      unlock('trade_empire');
    }
    if (record.success && record.ambition == 'Региональный лидер') {
      unlock('regional_leader');
    }
    if (record.success && record.gdp >= 2000) unlock('rich_win');
    if (record.success && record.gdp < 50) unlock('tiny_win');
    if (record.score >= 80) unlock('high_score');
    if (record.success && record.days <= 365) unlock('fast_win');
    if (record.wars >= 3) unlock('war_veteran');
    if (record.days >= 1825 && record.wars == 0) unlock('peaceful_long');
    if (record.success && record.debtRatio <= 0.3) unlock('low_debt_win');
    if (record.success && record.stability >= 85) unlock('stability_win');
    if (record.success && record.alliances >= 3) unlock('alliance_win');
    if (record.rank <= 5) unlock('top_5');
    if (runs.length >= 5) unlock('five_runs');
    final wonAmbitions = {
      for (final run in runs)
        if (run.success) run.ambition,
    };
    if (wonAmbitions.length >= 4) unlock('all_ambitions');
    final challengeWins = runs
        .where((run) => run.success && run.challenge.isNotEmpty)
        .map((run) => run.challenge)
        .toSet();
    if (challengeWins.isNotEmpty) unlock('first_challenge');
    if (challengeWins.length >= 5) unlock('challenge_master');
    if (record.success && record.horizonDays == 365) unlock('short_win');
    if (record.success && record.horizonDays == 3650) unlock('marathon_win');
    final next = MetaProgress(runs: runs, unlocked: unlocked);
    await _write(next);
    return next;
  }

  Future<void> _write(MetaProgress progress) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'runs': [for (final run in progress.runs) run.toJson()],
          'unlocked': progress.unlocked.toList(growable: false),
        }),
        flush: true,
      );
    } catch (_) {
      // История не должна ломать игру.
    }
  }

  Future<File> _file() async {
    final override = _directoryOverride;
    if (override != null) {
      await override.create(recursive: true);
      return File('${override.path}${Platform.pathSeparator}$_fileName');
    }
    String? files;
    try {
      files = await _channel.invokeMethod<String>('getFilesDir');
    } on PlatformException {
      files = null;
    }
    final base = files ?? Directory.systemTemp.path;
    final directory = Directory('$base${Platform.pathSeparator}meta');
    await directory.create(recursive: true);
    return File('${directory.path}${Platform.pathSeparator}$_fileName');
  }
}
