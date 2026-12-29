import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Сводка действующих договоров и санкций игрока.
class DiplomacyOverviewSheet extends StatefulWidget {
  const DiplomacyOverviewSheet({
    super.key,
    required this.controller,
    this.onCountryTap,
    this.initialTab = 0,
    this.embedded = false,
  });

  final GameController controller;
  final ValueChanged<String>? onCountryTap;
  final int initialTab;

  /// Встроенная сводка внутри дипломатического стола: без своей шапки.
  final bool embedded;

  @override
  State<DiplomacyOverviewSheet> createState() => _DiplomacyOverviewSheetState();
}

class _DiplomacyOverviewSheetState extends State<DiplomacyOverviewSheet> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
  }

  GameController get controller => widget.controller;
  ValueChanged<String>? get onCountryTap => widget.onCountryTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: BoxDecoration(color: AppColors.surface),
      child: SafeArea(
        top: !widget.embedded,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final state = controller.state;
            final playerId = state.playerCountryId;
            final treaties = sim.activeTreatiesOf(state, playerId);
            final mySanctions = sim.sanctionsBy(state, playerId);
            final against = sim.sanctionsAgainst(state, playerId);
            final myEmbargoes = controller.myEmbargoes;
            final embargoesAgainst = controller.embargoesAgainstPlayer;

            return Column(
              children: [
                if (!widget.embedded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.text.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Дипломатия',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              'Очки влияния: ${state.influence} / ${sim.WorldState.maxInfluence}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.72),
                                fontSize: 12,
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedTabs(
                      tabs: const [
                        UiTab('Отношения'),
                        UiTab('Договоры'),
                        UiTab('Санкции'),
                      ],
                      selectedIndex: _tab,
                      onSelected: (index) => setState(() => _tab = index),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey('diplomacy-overview-tab-$_tab'),
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _tab == 0
                            ? [
                                _SectionTitle('Матрица отношений'),
                                const SizedBox(height: 8),
                                _buildRelationsMatrix(state, playerId),
                                const SizedBox(height: 18),
                              ]
                            : _tab == 1
                            ? [
                                _SectionTitle('Договоры'),
                                const SizedBox(height: 8),
                                if (treaties.isEmpty)
                                  const _EmptyRow(
                                    'Договоров пока нет. Предложи их в карточке страны.',
                                  )
                                else
                                  for (final treaty in treaties) ...[
                                    _DiplomacyRow(
                                      icon: _treatyIcon(treaty.type),
                                      flagCountryId: treaty.other(playerId),
                                      title: treaty.type.label,
                                      subtitle:
                                          '${state.countries[treaty.other(playerId)]?.name ?? treaty.other(playerId)} · '
                                          '${_expiry(treaty.expiresDay)}',
                                      color: AppColors.positive,
                                      onTap: onCountryTap == null
                                          ? null
                                          : () => onCountryTap!(
                                              treaty.other(playerId),
                                            ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                const SizedBox(height: 8),
                              ]
                            : [
                                _SectionTitle('Ваши санкции'),
                                const SizedBox(height: 8),
                                if (mySanctions.isEmpty)
                                  const _EmptyRow('Вы не вводили санкции.')
                                else
                                  for (final sanction in mySanctions) ...[
                                    _DiplomacyRow(
                                      icon: Icons.gavel,
                                      flagCountryId: sanction.targetId,
                                      title:
                                          'Против ${state.countries[sanction.targetId]?.name ?? sanction.targetId}',
                                      subtitle:
                                          '−${sanction.severity}% роста ВВП · ${_expiry(sanction.expiresDay)}',
                                      color: AppColors.warning,
                                      onTap: onCountryTap == null
                                          ? null
                                          : () => onCountryTap!(
                                              sanction.targetId,
                                            ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                const SizedBox(height: 8),
                                _SectionTitle('Санкции против вас'),
                                const SizedBox(height: 8),
                                if (against.isEmpty)
                                  const _EmptyRow(
                                    'Вас не ограничивают санкциями.',
                                  )
                                else
                                  for (final sanction in against) ...[
                                    _DiplomacyRow(
                                      icon: Icons.report_gmailerrorred,
                                      flagCountryId: sanction.senderId,
                                      title:
                                          'От ${state.countries[sanction.senderId]?.name ?? sanction.senderId}',
                                      subtitle:
                                          '−${sanction.severity}% роста ВВП · ${_expiry(sanction.expiresDay)}',
                                      color: AppColors.danger,
                                      onTap: onCountryTap == null
                                          ? null
                                          : () => onCountryTap!(
                                              sanction.senderId,
                                            ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                const SizedBox(height: 8),
                                _SectionTitle('Ваши эмбарго'),
                                const SizedBox(height: 8),
                                if (myEmbargoes.isEmpty)
                                  const _EmptyRow('Вы не вводили эмбарго.')
                                else
                                  for (final embargo in myEmbargoes) ...[
                                    _DiplomacyRow(
                                      icon: Icons.block,
                                      flagCountryId: embargo.targetId,
                                      title:
                                          'Против ${state.countries[embargo.targetId]?.name ?? embargo.targetId}',
                                      subtitle:
                                          '${embargo.resources.map((kind) => kind.label.toLowerCase()).join(', ')} · '
                                          '${_expiry(embargo.expiresDay)}',
                                      color: AppColors.warning,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                const SizedBox(height: 8),
                                _SectionTitle('Эмбарго против вас'),
                                const SizedBox(height: 8),
                                if (embargoesAgainst.isEmpty)
                                  const _EmptyRow(
                                    'Вас не ограничивают эмбарго.',
                                  )
                                else
                                  for (final embargo in embargoesAgainst) ...[
                                    _DiplomacyRow(
                                      icon: Icons.report_gmailerrorred,
                                      flagCountryId: embargo.senderId,
                                      title:
                                          'От ${state.countries[embargo.senderId]?.name ?? embargo.senderId}',
                                      subtitle:
                                          '${embargo.resources.map((kind) => kind.label.toLowerCase()).join(', ')} · '
                                          '${_expiry(embargo.expiresDay)}',
                                      color: AppColors.danger,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                              ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    if (widget.embedded) return content;
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: content,
    );
  }

  Widget _buildRelationsMatrix(sim.WorldState state, String playerId) {
    final entries =
        state.countries.values
            .where((country) => country.id != playerId && country.sovereign)
            .map(
              (country) => (
                country: country,
                relation: sim.relationBetween(state, playerId, country.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.relation.abs().compareTo(a.relation.abs()));
    final top = entries.take(8).toList(growable: false);
    if (top.isEmpty) {
      return const _EmptyRow('Пока не с кем сравнивать отношения.');
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (final entry in top)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  CountryFlag(
                    countryId: entry.country.id,
                    width: 24,
                    height: 15,
                    borderRadius: 3,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.country.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  SizedBox(
                    width: 90,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ((entry.relation + 100) / 200).clamp(0, 1),
                        minHeight: 5,
                        backgroundColor: AppColors.text.withValues(alpha: 0.08),
                        color: entry.relation >= 0
                            ? AppColors.positive
                            : AppColors.danger,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${entry.relation > 0 ? '+' : ''}${entry.relation}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: entry.relation >= 0
                            ? AppColors.positive
                            : AppColors.danger,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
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

class _DiplomacyRow extends StatelessWidget {
  const _DiplomacyRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.flagCountryId,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? flagCountryId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (flagCountryId != null)
            CountryFlag(
              countryId: flagCountryId!,
              width: 28,
              height: 18,
              borderRadius: 4,
            )
          else
            Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.text.withValues(alpha: 0.72),
            ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: content,
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 12,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => UiSectionTitle(text);
}

IconData _treatyIcon(sim.TreatyType type) {
  return switch (type) {
    sim.TreatyType.tradeAgreement => Icons.local_shipping_outlined,
    sim.TreatyType.nonAggressionPact => Icons.shield_outlined,
    sim.TreatyType.economicUnion => Icons.hub_outlined,
    sim.TreatyType.militaryAlliance => Icons.military_tech_outlined,
  };
}

String _expiry(int? day) {
  if (day == null) return 'бессрочно';
  final date = sim.WorldState.startDate.add(Duration(days: day));
  return 'до ${date.day}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
