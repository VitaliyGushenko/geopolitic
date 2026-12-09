import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Рейтинг стран по индексу влияния с поиском и динамикой.
class WorldRankingTab extends StatefulWidget {
  const WorldRankingTab({
    super.key,
    required this.controller,
    this.onOpenCountry,
  });

  final GameController controller;
  final ValueChanged<String>? onOpenCountry;

  @override
  State<WorldRankingTab> createState() => _WorldRankingTabState();
}

class _WorldRankingTabState extends State<WorldRankingTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() => _query = _search.text));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final ranking = controller.worldRanking;
        final playerId = controller.state.playerCountryId;
        final query = _query.trim().toLowerCase();
        final entries = ranking.entries
            .where((entry) {
              if (query.isEmpty) return true;
              final country = controller.state.countries[entry.countryId];
              if (country == null) return false;
              return country.name.toLowerCase().contains(query) ||
                  country.id.toLowerCase().contains(query);
            })
            .take(60)
            .toList(growable: false);
        final player = ranking.scoreOf(playerId);
        final playerShown = entries.any((entry) => entry.countryId == playerId);

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Text(
              'Индекс влияния · ${ranking.total} стран',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Абсолютная экономика и армия, технологии, союзы и стабильность. '
              'Штрафы — за оккупацию, санкции, долг и войны.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.4),
                fontSize: 11,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 18),
                hintText: 'Найти страну в рейтинге',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
              ),
            ),
            if (player != null) ...[
              const SizedBox(height: 8),
              Text(
                'Ваше место: #${player.rank} · индекс '
                '${player.score.toStringAsFixed(1)}',
                style: const TextStyle(
                  color: Color(0xFF3D5AFE),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (entries.isEmpty)
              Text(
                'Страна не найдена.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.5),
                  fontSize: 12,
                ),
              ),
            for (final entry in entries) ...[
              _RankingRow(
                entry: entry,
                state: controller.state,
                isPlayer: entry.countryId == playerId,
                onTap: widget.onOpenCountry == null
                    ? null
                    : () => widget.onOpenCountry!(entry.countryId),
              ),
              const SizedBox(height: 8),
            ],
            if (player != null && !playerShown && query.isEmpty) ...[
              const SizedBox(height: 4),
              Divider(color: AppColors.text.withValues(alpha: 0.24)),
              _RankingRow(
                entry: player,
                state: controller.state,
                isPlayer: true,
                onTap: widget.onOpenCountry == null
                    ? null
                    : () => widget.onOpenCountry!(player.countryId),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.entry,
    required this.state,
    required this.isPlayer,
    this.onTap,
  });

  final sim.CountryScore entry;
  final sim.WorldState state;
  final bool isPlayer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final country = state.countries[entry.countryId];
    if (country == null) return const SizedBox.shrink();
    final rankColor = switch (entry.rank) {
      1 => const Color(0xFFB26A00),
      2 => const Color(0xFFC9D7E8),
      3 => const Color(0xFFD6A77A),
      _ => AppColors.text.withValues(alpha: 0.55),
    };

    return Semantics(
      button: onTap != null,
      label:
          'Место ${entry.rank} из ${state.countries.length}: '
          '${country.name}. Индекс влияния ${entry.score.toStringAsFixed(1)}.'
          '${isPlayer ? ' Это ваша страна.' : ''}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
            decoration: BoxDecoration(
              color: isPlayer ? const Color(0x1F9DB8FF) : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isPlayer
                    ? const Color(0x889DB8FF)
                    : AppColors.text.withValues(alpha: 0.05),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${entry.rank}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: rankColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                CountryFlag(countryId: country.id, width: 30, height: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        country.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isPlayer
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_money(country.gdp)} · армия ${_num(country.army, 0)} тыс. · '
                        'технологии ${country.tech.toStringAsFixed(1)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.45),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.score.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isPlayer ? 'вы' : 'индекс',
                      style: TextStyle(
                        color: isPlayer
                            ? const Color(0xFF3D5AFE)
                            : AppColors.text.withValues(alpha: 0.35),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.text.withValues(alpha: 0.35),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _money(double value) => formatMoney(value);

String _num(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  final parts = text.split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return parts.length > 1 ? '$integer,${parts[1]}' : integer;
}
