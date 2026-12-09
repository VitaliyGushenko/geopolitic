import 'package:material_ui/material_ui.dart';

import '../../services/meta/meta_progress.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/ui_kit.dart';

/// История партий и достижения.
Future<void> showMetaProgress(
  BuildContext context, {
  ValueChanged<String>? onReplaySeed,
}) {
  return showFullScreenPage<void>(
    context,
    (_) => _MetaProgressSheet(onReplaySeed: onReplaySeed),
  );
}

class _MetaProgressSheet extends StatefulWidget {
  const _MetaProgressSheet({this.onReplaySeed});

  final ValueChanged<String>? onReplaySeed;

  @override
  State<_MetaProgressSheet> createState() => _MetaProgressSheetState();
}

class _MetaProgressSheetState extends State<_MetaProgressSheet> {
  final MetaProgressRepository _repository = MetaProgressRepository();
  MetaProgress? _progress;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final progress = await _repository.load();
    if (mounted) setState(() => _progress = progress);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  Icon(Icons.emoji_events_outlined, color: AppColors.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Прогресс',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (progress != null)
                    Text(
                      '${progress.unlockedCount}/${achievementDefinitions.length}',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.65),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Закрыть',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: SegmentedTabs(
                tabs: const [
                  UiTab('История', icon: Icons.history),
                  UiTab('Рекорды', icon: Icons.leaderboard_outlined),
                  UiTab('Достижения', icon: Icons.military_tech_outlined),
                ],
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: progress == null
                  ? const Center(child: CircularProgressIndicator())
                  : _tab == 0
                  ? _history(progress)
                  : _tab == 1
                  ? _records(progress)
                  : _achievements(progress),
            ),
          ],
        ),
      ),
    );
  }

  Widget _history(MetaProgress progress) {
    if (progress.runs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Партий пока нет. Заверши первую — здесь появится история.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < progress.runs.length; index++) ...[
            _RunCard(
              run: progress.runs[index],
              onReplay: widget.onReplaySeed == null
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      widget.onReplaySeed!(progress.runs[index].seedCode);
                    },
            ),
            if (index != progress.runs.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _records(MetaProgress progress) {
    final records = progress.countryRecords;
    if (records.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Рекордов пока нет. Заверши партию — появится лучший результат '
            'по стране и сложности.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Лучший результат для каждой страны и сложности.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.65),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          for (var index = 0; index < records.length; index++) ...[
            _RecordCard(run: records[index], place: index + 1),
            if (index != records.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _achievements(MetaProgress progress) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Открыто ${progress.unlockedCount} из '
            '${achievementDefinitions.length}.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.65),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          for (
            var index = 0;
            index < achievementDefinitions.length;
            index++
          ) ...[
            _AchievementTile(
              achievement: achievementDefinitions[index],
              unlocked: progress.has(achievementDefinitions[index].id),
            ),
            if (index != achievementDefinitions.length - 1)
              const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _RunCard extends StatelessWidget {
  const _RunCard({required this.run, this.onReplay});

  final RunRecord run;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    final date = run.date.length >= 10 ? run.date.substring(0, 10) : run.date;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: run.success
              ? AppColors.positive.withValues(alpha: 0.25)
              : AppColors.text.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountryFlag(countryId: run.countryId, width: 38, height: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        run.countryName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      run.success ? 'цель выполнена' : 'цель не выполнена',
                      style: TextStyle(
                        color: run.success
                            ? AppColors.positive
                            : AppColors.danger,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${run.ambition} · ${run.difficulty} · ${run.endReason}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                ),
                if (run.challenge.isNotEmpty ||
                    run.scenario.isNotEmpty ||
                    run.horizonDays > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (run.scenario.isNotEmpty) _scenarioLabel(run.scenario),
                      if (run.challenge.isNotEmpty &&
                          run.challenge != 'Без испытания')
                        run.challenge,
                      if (run.horizonDays > 0)
                        '${(run.horizonDays / 365).round()} г.',
                    ].join(' · '),
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  'Место #${run.rank} из ${run.totalCountries} · '
                  '${run.score.toStringAsFixed(1)} · '
                  '${run.days} дн. · ${formatMoney(run.gdp)}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.55),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'seed ${run.seedCode} · $date',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.45),
                        fontSize: 11,
                      ),
                    ),
                    if (onReplay != null)
                      TextButton(
                        onPressed: onReplay,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 30),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Повторить мир'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.run, required this.place});

  final RunRecord run;
  final int place;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '#$place',
              style: TextStyle(
                color: place <= 3 ? AppColors.primary : AppColors.text,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          CountryFlag(countryId: run.countryId, width: 34, height: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  run.countryName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${run.difficulty} · '
                  '${run.success ? 'цель выполнена' : 'цель не выполнена'} · '
                  '${run.score.toStringAsFixed(1)}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '#${run.rank}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatMoney(run.gdp),
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _scenarioLabel(String code) {
  return switch (code) {
    'regionalCrisis' => 'Региональный кризис',
    'blocConfrontation' => 'Противостояние блоков',
    'peaceful' => 'Мирное развитие',
    _ => 'Стандарт',
  };
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.unlocked});

  final AchievementDefinition achievement;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: unlocked
            ? AppColors.positive.withValues(alpha: 0.08)
            : AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: unlocked
              ? AppColors.positive.withValues(alpha: 0.25)
              : AppColors.text.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          Icon(
            unlocked ? Icons.verified : Icons.lock_outline,
            color: unlocked
                ? AppColors.positive
                : AppColors.text.withValues(alpha: 0.4),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: unlocked
                        ? AppColors.text
                        : AppColors.text.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  achievement.body,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
