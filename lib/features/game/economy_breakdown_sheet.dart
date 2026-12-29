import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/localization/app_strings.dart';
import '../common/app_colors.dart';
import '../common/format.dart';
import '../common/ui_kit.dart';
import '../start/difficulty_ui.dart';

/// Полная расшифровка экономики: доходы, расходы, долг, санкции и торговля.
///
/// По умолчанию открывает последний рассчитанный день. Если хода ещё не было
/// или пользователь переключил вкладку — показывает прогноз на следующий день.
Future<void> showEconomyBreakdown(
  BuildContext context, {
  required GameController controller,
  bool forecast = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EconomyBreakdownSheet(
      controller: controller,
      initialForecast: forecast,
    ),
  );
}

class _EconomyBreakdownSheet extends StatefulWidget {
  const _EconomyBreakdownSheet({
    required this.controller,
    required this.initialForecast,
  });

  final GameController controller;
  final bool initialForecast;

  @override
  State<_EconomyBreakdownSheet> createState() => _EconomyBreakdownSheetState();
}

class _EconomyBreakdownSheetState extends State<_EconomyBreakdownSheet> {
  late bool _forecast;

  @override
  void initState() {
    super.initState();
    _forecast = widget.initialForecast || widget.controller.lastSummary == null;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = controller.state;
    final player = state.player;
    final actual = controller.lastSummary;
    final summary = _forecast
        ? controller.preview
        : (actual ?? controller.preview);
    final canShowActual = actual != null;

    final sanctions = sim.activeSanctionsAgainst(state, player.id);
    final ownSanctions = sim.activeSanctionsBy(state, player.id);
    final trade = sim.tradeBreakdown(state, player.id);
    final sanctionPenalty = sim.sanctionGrowthPenalty(state, player.id);

    final postLines = summary.postDayLines;
    final postTotal = postLines.fold<double>(
      0,
      (sum, line) => sum + line.amount,
    );

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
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
                            'Расшифровка экономики',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                          tooltip: 'Закрыть',
                        ),
                      ],
                    ),
                    if (canShowActual) ...[
                      SegmentedTabs(
                        tabs: const [UiTab('Факт'), UiTab('Прогноз')],
                        selectedIndex: _forecast ? 1 : 0,
                        onSelected: (index) =>
                            setState(() => _forecast = index == 1),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.flag_outlined,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${AppStrings.difficultyLocked}: '
                              '${difficultyLabel(state.aiDifficulty)} · '
                              '${difficultyEconomyLines(state.aiDifficulty).join(' · ')}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.8),
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    _TreasuryCard(
                      summary: summary,
                      player: player,
                      forecast: _forecast,
                    ),
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Доходы',
                      child: Column(
                        children: [
                          for (final line in summary.revenueLines)
                            _MoneyRow(
                              label: line.label,
                              amount: line.amount,
                              note: _revenueNote(line.code, player.id, state),
                            ),
                          _TotalRow(
                            label: 'Итого доходов',
                            amount: summary.revenue,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Расходы',
                      child: Column(
                        children: [
                          for (final line in summary.spendingLines)
                            _MoneyRow(
                              label: line.label,
                              amount: -line.amount.abs(),
                              note: _spendingNote(line.code, player, state),
                            ),
                          _TotalRow(
                            label: 'Итого расходов',
                            amount: -summary.totalSpending,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Итог дня',
                      child: Column(
                        children: [
                          _MoneyRow(
                            label: 'Операционный баланс',
                            amount: summary.balance,
                            bold: true,
                          ),
                          if (summary.debtRepaid > 0)
                            _MoneyRow(
                              label: 'Погашение долга из профицита',
                              amount: -summary.debtRepaid,
                            ),
                          if (summary.debtAdded > 0)
                            _MoneyRow(
                              label: 'Дефицит добавлен в долг',
                              amount: -summary.debtAdded,
                              note: 'казна уже пуста',
                            ),
                          if (summary.debtRestructured > 0)
                            _MoneyRow(
                              label: 'Реструктуризация долга',
                              amount: summary.debtRestructured,
                              note: 'списано 30% долга при кризисе платежей',
                            ),
                          _MoneyRow(
                            label: _forecast
                                ? 'Ожидаемое изменение казны от бюджета'
                                : 'Изменение казны от бюджета',
                            amount: summary.treasuryChangeFromEconomy,
                          ),
                          if (!_forecast && postLines.isNotEmpty)
                            _MoneyRow(
                              label: 'Операции после расчёта дня',
                              amount: postTotal,
                              note: 'войны, события, политика и ИИ',
                            ),
                          const Divider(height: 18),
                          _MoneyRow(
                            label: _forecast
                                ? 'Ожидаемое изменение казны'
                                : 'Фактическое изменение казны',
                            amount: _forecast
                                ? summary.treasuryChangeFromEconomy
                                : summary.treasuryChange,
                            bold: true,
                            large: true,
                          ),
                          if (!_forecast && summary.hasReconciliation)
                            _InfoText(
                              'Казна на начало дня: '
                              '${formatMoney(summary.treasuryOpening)} · '
                              'на конец: ${formatMoney(summary.treasuryClosing)}',
                            ),
                          if (summary.debtOpening > 0 ||
                              summary.debtClosing > 0)
                            _InfoText(
                              'Долг: ${formatMoney(summary.debtOpening)} → '
                              '${formatMoney(summary.debtClosing)}',
                            ),
                        ],
                      ),
                    ),
                    if (!_forecast && postLines.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _Section(
                        title: 'После расчёта дня',
                        child: Column(
                          children: [
                            for (final line in postLines)
                              _MoneyRow(label: line.label, amount: line.amount),
                            _TotalRow(
                              label: 'Итого после расчёта',
                              amount: postTotal,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _SanctionsSection(
                      state: state,
                      player: player,
                      sanctions: sanctions,
                      ownSanctions: ownSanctions,
                      sanctionPenalty: sanctionPenalty,
                      trade: trade,
                    ),
                    const SizedBox(height: 12),
                    _TradeSection(state: state, trade: trade),
                    const SizedBox(height: 14),
                    _InfoText(
                      'Почему «баланс плюс», а казна может уменьшиться?\n'
                      'Операционный баланс считается до случайных событий. '
                      'Затем содержание пленных, приказы армии, войны, '
                      'ИИ-дипломатия, внутренняя политика и события могут '
                      'списать средства. Все такие списания показаны отдельной '
                      'строкой, поэтому итог всегда сходится с казной.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _revenueNote(String code, String countryId, sim.WorldState state) {
    final country = state.countries[countryId];
    if (country == null) return '';
    return switch (code) {
      'taxes' =>
        'ставка ${(country.taxRate * 100).toStringAsFixed(0)}% ВВП · '
            'стабильность ${country.stability.toStringAsFixed(0)}, '
            'легитимность ${country.legitimacy.toStringAsFixed(0)}, '
            'коррупция ${country.corruption.toStringAsFixed(0)}',
      'trade' => 'торговые договоры и союзы',
      'resources' => 'экспорт энергии, продовольствия, металлов и технологий',
      'occupation' => '30% ВВП оккупированных регионов в год',
      _ => '',
    };
  }

  String _spendingNote(
    String code,
    sim.CountryState country,
    sim.WorldState state,
  ) {
    String pct(double share) =>
        '${(share * 100).toStringAsFixed(1)}% ВВП в год';
    return switch (code) {
      'military' => pct(country.militaryShare),
      'army_upkeep' =>
        '${country.army.toStringAsFixed(0)} тыс. солдат · '
            '${(sim.armyUpkeepFor(country) * 365 / country.gdp * 100).toStringAsFixed(1)}% ВВП в год',
      'social' => pct(country.socialShare),
      'intel' => pct(country.intelShare),
      'infrastructure' => pct(country.infraShare),
      'research' => pct(country.researchShare),
      'mobilization' => pct(country.mobilization.spendingShare),
      'interest' =>
        '${(state.config.interestRate * 100).toStringAsFixed(0)}% годовых '
            'от долга ${formatMoney(country.debt)}',
      'occupation_cost' => 'потеря ВВП оккупированных регионов и гарнизоны',
      'rebels' => 'регионы под контролем мятежников',
      _ => '',
    };
  }
}

class _TreasuryCard extends StatelessWidget {
  const _TreasuryCard({
    required this.summary,
    required this.player,
    required this.forecast,
  });

  final sim.DaySummary summary;
  final sim.CountryState player;
  final bool forecast;

  @override
  Widget build(BuildContext context) {
    final delta = forecast
        ? summary.treasuryChangeFromEconomy
        : summary.treasuryChange;
    final positive = delta >= 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  forecast
                      ? 'Прогноз на ${formatNumber(summary.day.toDouble(), digits: 0)}-й день'
                      : '${formatNumber(summary.day.toDouble(), digits: 0)}-й день',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatMoney(
                    forecast ? player.treasury : summary.treasuryClosing,
                  ),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  forecast ? 'казна сейчас' : 'казна на конец дня',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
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
                '${positive ? '+' : ''}${formatMoney(delta)}',
                style: TextStyle(
                  color: positive ? AppColors.positive : AppColors.danger,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                forecast ? 'за день без событий' : 'факт за день',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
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

class _SanctionsSection extends StatelessWidget {
  const _SanctionsSection({
    required this.state,
    required this.player,
    required this.sanctions,
    required this.ownSanctions,
    required this.sanctionPenalty,
    required this.trade,
  });

  final sim.WorldState state;
  final sim.CountryState player;
  final List<sim.Sanction> sanctions;
  final List<sim.Sanction> ownSanctions;
  final double sanctionPenalty;
  final sim.TradeBreakdown trade;

  @override
  Widget build(BuildContext context) {
    final rows = <String>[
      for (final sanction in sanctions)
        '${state.countries[sanction.senderId]?.name ?? sanction.senderId}: '
            'рост ВВП '
            '${_signedPercent(-sanction.severity * 0.01 * sim.resourceSanctionMultiplier(state, sanction.senderId, player.id))} '
            'п.п. в год · до дня ${sanction.expiresDay}',
    ];
    return _Section(
      title: 'Санкции',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sanctions.isEmpty)
            const _InfoText('Против вас нет действующих санкций.')
          else
            _InfoText(rows.join('\n')),
          if (sanctionPenalty.abs() > 1e-9)
            _InfoText(
              'Общее влияние на рост ВВП: ${_signedPercent(sanctionPenalty)} п.п. в год. '
              'Это не списание из казны: санкции замедляют экономику, '
              'поэтому доходы будущих дней ниже.',
            ),
          if (trade.sanctionLoss > 0)
            _InfoText(
              'Прямые потери торговли из-за санкций: '
              '${formatMoney(trade.sanctionLoss)} в день.',
            ),
          if (ownSanctions.isNotEmpty)
            _InfoText(
              'Ваши санкции: ${ownSanctions.length}. Они тоже замедляют '
              'собственную экономику на '
              '${_signedPercent(0.005 * ownSanctions.length)} п.п. в год.',
            ),
        ],
      ),
    );
  }
}

class _TradeSection extends StatelessWidget {
  const _TradeSection({required this.state, required this.trade});

  final sim.WorldState state;
  final sim.TradeBreakdown trade;

  @override
  Widget build(BuildContext context) {
    final routes = [...trade.routes]
      ..sort((a, b) => b.potential.compareTo(a.potential));
    return _Section(
      title: 'Торговля',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MoneyRow(
            label: 'Фактический доход',
            amount: trade.actual,
            bold: true,
          ),
          _MoneyRow(
            label: 'Потенциал без блокировок',
            amount: trade.potential,
            note: 'если бы не войны, эмбарго и санкции',
          ),
          if (trade.sanctionLoss > 0)
            _MoneyRow(
              label: 'Потери из-за санкций',
              amount: -trade.sanctionLoss,
            ),
          if (trade.embargoLoss > 0)
            _MoneyRow(
              label: 'Потери из-за эмбарго',
              amount: -trade.embargoLoss,
            ),
          if (trade.warLoss > 0)
            _MoneyRow(label: 'Потери из-за войн', amount: -trade.warLoss),
          if (routes.isEmpty)
            const _InfoText(
              'Нет торговых договоров и торговых союзов. Заключайте '
              'соглашения в дипломатии, чтобы получать торговый доход.',
            )
          else ...[
            const SizedBox(height: 6),
            for (final route in routes.take(10))
              _MoneyRow(
                label: route.partnerName,
                amount: route.actual,
                note: route.blocked
                    ? '${route.channel} · ${route.blockedLabel}'
                    : route.channel,
              ),
            if (routes.length > 10)
              _InfoText(
                'Показаны 10 крупнейших маршрутов из ${routes.length}.',
              ),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.amount,
    this.note = '',
    this.bold = false,
    this.large = false,
  });

  final String label;
  final double amount;
  final String note;
  final bool bold;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final positive = amount >= 0;
    final color = amount.abs() < 1e-9
        ? AppColors.text.withValues(alpha: 0.72)
        : (positive ? AppColors.positive : AppColors.danger);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: large ? 14 : 12,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                if (note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      note,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${positive ? '+' : ''}${formatMoney(amount)}',
            style: TextStyle(
              color: color,
              fontSize: large ? 16 : 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.amount});

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final positive = amount >= 0;
    final color = amount.abs() < 1e-9
        ? AppColors.text.withValues(alpha: 0.72)
        : (positive ? AppColors.positive : AppColors.danger);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            '${positive ? '+' : ''}${formatMoney(amount)}',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoText extends StatelessWidget {
  const _InfoText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.72),
          fontSize: 11,
          height: 1.35,
        ),
      ),
    );
  }
}

String _signedPercent(double fraction) {
  final value = fraction * 100;
  return '${value > 0 ? '+' : ''}${value.toStringAsFixed(1)}';
}
