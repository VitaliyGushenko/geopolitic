import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/charts.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Краткая сводка мира: экономика, войны, союзы, динамика и хроника.
class WorldDashboardTab extends StatefulWidget {
  const WorldDashboardTab({super.key, required this.controller});

  final GameController controller;

  @override
  State<WorldDashboardTab> createState() => _WorldDashboardTabState();
}

class _WorldDashboardTabState extends State<WorldDashboardTab> {
  int _rangeDays = 365;

  GameController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final countries = state.countries.values.where(
          (country) => !country.collapsed,
        );
        var worldGdp = 0.0;
        var stability = 0.0;
        var count = 0;
        for (final country in countries) {
          worldGdp += country.gdp;
          stability += country.stability;
          count += 1;
        }
        final ranking = controller.worldRanking;
        final player = ranking.scoreOf(state.playerCountryId);
        final topEconomies =
            state.countries.values
                .where((country) => !country.collapsed)
                .toList(growable: false)
              ..sort((a, b) => b.gdp.compareTo(a.gdp));
        final topArmies =
            state.countries.values
                .where((country) => !country.collapsed)
                .toList(growable: false)
              ..sort((a, b) => b.army.compareTo(a.army));
        final majorNews = state.news
            .where(
              (item) =>
                  item.importance.weight >= sim.NewsImportance.major.weight,
            )
            .take(8)
            .toList(growable: false);
        final cutoff = state.day - _rangeDays;
        final history = state.worldHistory
            .where((point) => point.day >= cutoff)
            .toList(growable: false);
        final playerShare = worldGdp > 0
            ? state.player.gdp / worldGdp * 100
            : 0.0;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Text(
              'Мир в цифрах',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatCard(
                  label: 'Мировой ВВП',
                  value: formatMoney(worldGdp),
                  icon: Icons.public,
                ),
                _StatCard(
                  label: 'Стран',
                  value: '$count',
                  icon: Icons.flag_outlined,
                ),
                _StatCard(
                  label: 'Войны',
                  value: '${state.wars.length}',
                  icon: Icons.local_fire_department_outlined,
                  color: const Color(0xFFC0392B),
                ),
                _StatCard(
                  label: 'Союзы',
                  value: '${state.alliances.length}',
                  icon: Icons.diversity_3,
                  color: const Color(0xFF7FD1B9),
                ),
                _StatCard(
                  label: 'Санкции',
                  value: '${state.sanctions.length}',
                  icon: Icons.gavel,
                  color: const Color(0xFFB26A00),
                ),
                _StatCard(
                  label: 'Эмбарго',
                  value: '${state.embargoes.length}',
                  icon: Icons.block,
                  color: const Color(0xFFC7A8FF),
                ),
                _StatCard(
                  label: 'Кризисы',
                  value: '${state.crises.length}',
                  icon: Icons.warning_amber_outlined,
                  color: const Color(0xFFFFB07A),
                ),
                _StatCard(
                  label: 'Средняя стабильность',
                  value: count == 0
                      ? '—'
                      : (stability / count).toStringAsFixed(0),
                  icon: Icons.favorite_outline,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (player != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1F9DB8FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x559DB8FF)),
                ),
                child: Text(
                  '${state.player.name}: место #${player.rank} из '
                  '${ranking.total}, индекс ${player.score.toStringAsFixed(1)} '
                  '· доля ВВП ${playerShare.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Динамика мира',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final days in const [30, 90, 365, 1825])
                  ChoiceChip(
                    label: Text(_rangeLabel(days)),
                    selected: _rangeDays == days,
                    onSelected: (_) => setState(() => _rangeDays = days),
                    visualDensity: VisualDensity.compact,
                    labelStyle: const TextStyle(fontSize: 11),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (history.isEmpty)
              Text(
                'История мира начнёт накапливаться после первого дня.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.4),
                  fontSize: 11,
                ),
              )
            else ...[
              LineChartCard(
                title: 'Мировой ВВП',
                series: [
                  ChartSeries(
                    label: 'ВВП',
                    color: const Color(0xFF3D5AFE),
                    values: [for (final point in history) point.worldGdp],
                  ),
                ],
                format: formatMoney,
              ),
              const SizedBox(height: 10),
              LineChartCard(
                title: 'Средняя стабильность',
                series: [
                  ChartSeries(
                    label: 'Стабильность',
                    color: const Color(0xFF1E8E5A),
                    values: [
                      for (final point in history) point.averageStability,
                    ],
                  ),
                ],
                minOverride: 0,
                maxOverride: 100,
                format: (value) => value.toStringAsFixed(0),
              ),
              const SizedBox(height: 10),
              LineChartCard(
                title: 'Войны и кризисы',
                series: [
                  ChartSeries(
                    label: 'Войны',
                    color: const Color(0xFFC0392B),
                    values: [
                      for (final point in history) point.wars.toDouble(),
                    ],
                  ),
                  ChartSeries(
                    label: 'Кризисы',
                    color: const Color(0xFFFFB07A),
                    values: [
                      for (final point in history) point.crises.toDouble(),
                    ],
                  ),
                ],
                minOverride: 0,
                format: (value) => value.round().toString(),
              ),
              const SizedBox(height: 10),
              LineChartCard(
                title: 'Союзы, санкции и эмбарго',
                series: [
                  ChartSeries(
                    label: 'Союзы',
                    color: const Color(0xFF7FD1B9),
                    values: [
                      for (final point in history) point.alliances.toDouble(),
                    ],
                  ),
                  ChartSeries(
                    label: 'Санкции',
                    color: const Color(0xFFB26A00),
                    values: [
                      for (final point in history) point.sanctions.toDouble(),
                    ],
                  ),
                  ChartSeries(
                    label: 'Эмбарго',
                    color: const Color(0xFFC7A8FF),
                    values: [
                      for (final point in history) point.embargoes.toDouble(),
                    ],
                  ),
                ],
                minOverride: 0,
                format: (value) => value.round().toString(),
              ),
              const SizedBox(height: 10),
              LineChartCard(
                title: 'Доля игрока в мировом ВВП',
                series: [
                  ChartSeries(
                    label: 'Доля',
                    color: const Color(0xFFB26A00),
                    values: [
                      for (final point in history) point.playerShare * 100,
                    ],
                  ),
                ],
                minOverride: 0,
                format: (value) => '${value.toStringAsFixed(1)}%',
              ),
            ],
            const SizedBox(height: 16),
            _TopList(
              title: 'Крупнейшие экономики',
              countries: topEconomies.take(5).toList(growable: false),
              value: (country) => formatMoney(country.gdp),
            ),
            const SizedBox(height: 14),
            _TopList(
              title: 'Сильнейшие армии',
              countries: topArmies.take(5).toList(growable: false),
              value: (country) => '${_num(country.army, 0)} тыс.',
            ),
            if (state.crises.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Политические кризисы',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.65),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 8),
              for (final crisis in state.crises.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${state.countries[crisis.countryId]?.name ?? crisis.countryId} — '
                    '${crisis.stage.label.toLowerCase()}, '
                    '${crisis.severity.round()}% · '
                    '${crisis.cause.label.toLowerCase()}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.6),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Text(
              'Хроника',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            if (majorNews.isEmpty)
              Text(
                'Крупных событий пока нет.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.4),
                  fontSize: 11,
                ),
              )
            else
              for (final item in majorNews)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.day + 1} дн.',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.35),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.color = const Color(0xFF3D5AFE),
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopList extends StatelessWidget {
  const _TopList({
    required this.title,
    required this.countries,
    required this.value,
  });

  final String title;
  final List<sim.CountryState> countries;
  final String Function(sim.CountryState country) value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.65),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        for (var index = 0; index < countries.length; index += 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.35),
                      fontSize: 11,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    countries[index].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                Text(
                  value(countries[index]),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String _rangeLabel(int days) {
  return switch (days) {
    30 => '30 дн.',
    90 => '90 дн.',
    365 => '1 год',
    1825 => '5 лет',
    _ => '$days дн.',
  };
}

String _num(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  final parts = text.split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return parts.length > 1 ? '$integer,${parts[1]}' : integer;
}
