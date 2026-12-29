import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';
import 'diplomacy_overview_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Сводка дипломатии внутри мирового хаба: договоры, санкции, союзы,
/// ключевые отношения и институты.
class WorldDiplomacyTab extends StatelessWidget {
  const WorldDiplomacyTab({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final playerId = state.playerCountryId;
    final treaties = sim.activeTreatiesOf(state, playerId);
    final mySanctions = sim.sanctionsBy(state, playerId);
    final against = sim.sanctionsAgainst(state, playerId);
    final alliances = state.alliances
        .where((alliance) => alliance.involves(playerId))
        .toList(growable: false);
    final relations =
        state.countries.values
            .where(
              (country) =>
                  country.id != playerId &&
                  country.sovereign &&
                  !country.collapsed,
            )
            .map(
              (country) => (
                country: country,
                relation: sim.relationWithMemory(
                  state,
                  playerId,
                  country.id,
                  sim.relationBetween(state, playerId, country.id),
                ),
              ),
            )
            .toList(growable: false)
          ..sort((a, b) => b.relation.abs().compareTo(a.relation.abs()));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            _Stat(label: 'Договоры', value: '${treaties.length}'),
            _Stat(
              label: 'Санкции',
              value: '${mySanctions.length} / ${against.length}',
            ),
            _Stat(label: 'Союзы', value: '${alliances.length}'),
            _Stat(label: 'Очки влияния', value: '${state.influence}'),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => showFullScreenPage<void>(
            context,
            (context) => DiplomacyOverviewSheet(controller: controller),
          ),
          icon: const Icon(Icons.handshake_outlined, size: 18),
          label: const Text('Открыть дипломатию'),
        ),
        const SizedBox(height: 16),
        Text(
          'Ключевые отношения',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.55),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final item in relations.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                CountryFlag(countryId: item.country.id, width: 30, height: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.country.name,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  '${item.relation >= 0 ? '+' : ''}${item.relation}',
                  style: TextStyle(
                    color: item.relation >= 0
                        ? AppColors.positive
                        : AppColors.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        if (relations.isEmpty)
          Text(
            'Нет доступных стран.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 12,
            ),
          ),
        const SizedBox(height: 10),
        Text(
          'Институты',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.55),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final alliance in alliances)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.text.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alliance.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (sim.institutionLabel(alliance.institution).isNotEmpty)
                    Text(
                      sim.institutionLabel(alliance.institution),
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.55),
                        fontSize: 12,
                      ),
                    ),
                  if (sim
                      .institutionEffectLabel(alliance.institution)
                      .isNotEmpty)
                    Text(
                      sim.institutionEffectLabel(alliance.institution),
                      style: const TextStyle(
                        color: Color(0xFFB26A00),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.45),
            fontSize: 12,
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
