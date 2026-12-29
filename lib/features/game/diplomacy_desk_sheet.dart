import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/country_flag.dart';
import '../common/ui_kit.dart';
import 'diplomacy_overview_sheet.dart';

Future<void> showDiplomacyDesk(
  BuildContext context, {
  required GameController controller,
  ValueChanged<String>? onOpenCountry,
  VoidCallback? onOpenIntel,
}) {
  return showFullScreenPage<void>(
    context,
    (_) => DiplomacyDeskSheet(
      controller: controller,
      onOpenCountry: onOpenCountry,
      onOpenIntel: onOpenIntel,
    ),
  );
}

enum _DeskFilter {
  all,
  neighbors,
  allies,
  wars,
  sanctions,
  sanctionedBy,
  trade,
}

class DiplomacyDeskSheet extends StatefulWidget {
  const DiplomacyDeskSheet({
    super.key,
    required this.controller,
    this.onOpenCountry,
    this.onOpenIntel,
  });

  final GameController controller;
  final ValueChanged<String>? onOpenCountry;
  final VoidCallback? onOpenIntel;

  @override
  State<DiplomacyDeskSheet> createState() => _DiplomacyDeskSheetState();
}

class _DiplomacyDeskSheetState extends State<DiplomacyDeskSheet> {
  final TextEditingController _search = TextEditingController();
  _DeskFilter _filter = _DeskFilter.all;
  int? _overviewTab;

  GameController get controller => widget.controller;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _buildEmbeddedOverview() {
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Material(
        color: AppColors.surface,
        child: SafeArea(
          top: true,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Назад к странам',
                      onPressed: () => setState(() => _overviewTab = null),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const Expanded(
                      child: Text(
                        'Дипломатия · сводка',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: DiplomacyOverviewSheet(
                  controller: controller,
                  initialTab: _overviewTab ?? 0,
                  embedded: true,
                  onCountryTap: (id) {
                    Navigator.of(context).pop();
                    widget.onOpenCountry?.call(id);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_overviewTab != null) return _buildEmbeddedOverview();
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: true,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final state = controller.state;
              final playerId = state.playerCountryId;
              final query = _search.text.trim().toLowerCase();
              final countries =
                  state.countries.values
                      .where(
                        (country) =>
                            country.id != playerId &&
                            country.sovereign &&
                            !country.collapsed,
                      )
                      .where((country) {
                        if (query.isNotEmpty &&
                            !country.name.toLowerCase().contains(query) &&
                            !country.id.toLowerCase().contains(query)) {
                          return false;
                        }
                        return switch (_filter) {
                          _DeskFilter.all => true,
                          _DeskFilter.neighbors => sim.sharesBorder(
                            state,
                            playerId,
                            country.id,
                          ),
                          _DeskFilter.allies => state.alliances.any(
                            (alliance) =>
                                alliance.involves(playerId) &&
                                alliance.involves(country.id),
                          ),
                          _DeskFilter.wars =>
                            sim.warBetween(state, playerId, country.id) != null,
                          _DeskFilter.sanctions =>
                            sim.hasSanctionsBy(state, playerId, country.id) ||
                                sim.hasSanctionsBy(state, country.id, playerId),
                          _DeskFilter.sanctionedBy => sim.hasSanctionsBy(
                            state,
                            country.id,
                            playerId,
                          ),
                          _DeskFilter.trade => sim.hasTreaty(
                            state,
                            playerId,
                            country.id,
                            sim.TreatyType.tradeAgreement,
                          ),
                        };
                      })
                      .toList(growable: false)
                    ..sort((a, b) {
                      final byRelation = sim
                          .relationBetween(state, playerId, b.id)
                          .compareTo(
                            sim.relationBetween(state, playerId, a.id),
                          );
                      if (byRelation != 0) return byRelation;
                      return a.name.compareTo(b.name);
                    });

              final sanctionsAgainstMe = state.sanctions
                  .where(
                    (sanction) =>
                        sanction.targetId == playerId &&
                        sanction.isActiveOn(state.day),
                  )
                  .map((sanction) => sanction.senderId)
                  .toSet();

              return Column(
                children: [
                  const SizedBox(height: 10),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 6, 0),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Дипломатический стол',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          'Очки влияния ${state.influence}/${sim.WorldState.maxInfluence}',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.72),
                            fontSize: 11,
                          ),
                        ),
                        if (widget.onOpenIntel != null)
                          IconButton(
                            tooltip: 'Разведка',
                            onPressed: widget.onOpenIntel,
                            icon: const Icon(Icons.radar),
                          ),
                        IconButton(
                          tooltip: 'Сводка',
                          onPressed: () =>
                              setState(() => _overviewTab = _overviewTab == null ? 0 : null),
                          icon: const Icon(Icons.summarize_outlined),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Найти страну',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _filterChip('Все', _DeskFilter.all),
                        _filterChip('Соседи', _DeskFilter.neighbors),
                        _filterChip('Союзники', _DeskFilter.allies),
                        _filterChip('Войны', _DeskFilter.wars),
                        _filterChip('Мои санкции', _DeskFilter.sanctions),
                        _filterChip(
                          'Против меня: ${sanctionsAgainstMe.length}',
                          _DeskFilter.sanctionedBy,
                        ),
                        _filterChip('Торговля', _DeskFilter.trade),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Стран: ${countries.length}',
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.72),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: countries.isEmpty
                        ? Center(
                            child: Text(
                              'Ничего не найдено.',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.72),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: countries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) =>
                                _countryRow(state, playerId, countries[index]),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, _DeskFilter filter) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: _filter == filter,
        onSelected: (_) => setState(() => _filter = filter),
      ),
    );
  }

  Widget _countryRow(
    sim.WorldState state,
    String playerId,
    sim.CountryState country,
  ) {
    final relation = sim.relationBetween(state, playerId, country.id);
    final atWar = sim.warBetween(state, playerId, country.id) != null;
    final sanctioned =
        sim.hasSanctionsBy(state, playerId, country.id) ||
        sim.hasSanctionsBy(state, country.id, playerId);
    final trade = sim.hasTreaty(
      state,
      playerId,
      country.id,
      sim.TreatyType.tradeAgreement,
    );
    final allied = state.alliances.any(
      (alliance) =>
          alliance.involves(playerId) && alliance.involves(country.id),
    );
    return Material(
      color: AppColors.text.withValues(alpha: 0.035),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onOpenCountry == null
            ? null
            : () {
                Navigator.of(context).pop();
                widget.onOpenCountry!(country.id);
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              CountryFlag(countryId: country.id, width: 30, height: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      country.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        Text(
                          '${relation > 0 ? '+' : ''}$relation',
                          style: TextStyle(
                            color: relation >= 0
                                ? AppColors.positive
                                : AppColors.danger,
                            fontSize: 11,
                          ),
                        ),
                        if (atWar) _StatusTag('война', AppColors.danger),
                        if (allied) _StatusTag('союз', AppColors.positive),
                        if (sanctioned)
                          _StatusTag('санкции', AppColors.warning),
                        if (trade)
                          _StatusTag('торговля', AppColors.info),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.onOpenCountry != null)
                Icon(
                  Icons.chevron_right,
                  color: AppColors.text.withValues(alpha: 0.72),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
