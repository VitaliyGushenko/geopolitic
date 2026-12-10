import 'dart:math' as math;

import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/settings/app_settings.dart';
import '../../services/settings/feedback_service.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/leader_monogram.dart';
import '../common/labels.dart';
import '../common/ui_kit.dart';
import '../diplomacy/official_letter_dialog.dart';
import '../diplomacy/negotiation_sheet.dart';
import '../war/pow_exchange_dialog.dart';
import 'intel_section.dart';
import 'map_data.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Карточка чужой страны: отношения, договоры и санкции.
class ForeignCountrySheet extends StatefulWidget {
  const ForeignCountrySheet({
    super.key,
    required this.game,
    required this.data,
    required this.countryId,
  });

  final GameController game;
  final WorldMapData data;
  final String countryId;

  @override
  State<ForeignCountrySheet> createState() => _ForeignCountrySheetState();
}

class _ForeignCountrySheetState extends State<ForeignCountrySheet> {
  final ScrollController _scroll = ScrollController();
  String? _message;
  bool _messageOk = true;
  int _tab = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  GameController get game => widget.game;
  WorldMapData get data => widget.data;
  String get countryId => widget.countryId;

  String _decisionLabel(String action) => aiActionLabel(action);

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 1.0,
      widthFactor: 1.0,
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface),
        child: SafeArea(
          top: true,
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) {
              final meta = data.country(countryId);
              final country = game.state.countries[countryId];
              if (country == null) {
                return const Center(child: Text('Страна не найдена'));
              }

              final relation = game.relationWith(countryId);
              final continent = continentLabel(meta?.continent ?? '');
              final influence = game.influence;
              final activeWar = game.warWith(countryId);
              final ourPows = sim.powsHeldBy(
                game.state,
                country.id,
                origins: {game.state.playerCountryId},
              );
              final theirPows = sim.powsHeldBy(
                game.state,
                game.state.playerCountryId,
                origins: {country.id},
              );
              final revealed = game.isIntelRevealed(countryId);
              final crisis = game.politicalCrisisOf(country.id);
              final chain = game.eventChainOf(country.id);
              final plan =
                  country.aiPlan ?? sim.nationalPlanFor(game.state, country.id);
              final topGrudge = country.memory.grudges.isEmpty
                  ? null
                  : country.memory.grudges.entries.reduce(
                      (a, b) => a.value >= b.value ? a : b,
                    );
              final relationColor = relation > 20
                  ? const Color(0xFF1E8E5A)
                  : relation < -20
                  ? const Color(0xFFC0392B)
                  : AppColors.text.withValues(alpha: 0.7);

              final top = <Widget>[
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
                    CountryFlag(countryId: countryId, width: 40, height: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta?.nameRu ?? country.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (continent.isNotEmpty) continent,
                              country.government.label,
                            ].join(' · '),
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                          if (country.parentId.isNotEmpty)
                            Text(
                              'Зависимость: '
                              '${game.state.countries[country.parentId]?.name ?? country.parentId}',
                              style: const TextStyle(
                                color: Color(0xFFB26A00),
                                fontSize: 11,
                              ),
                            ),
                          if (!country.leader.isEmpty)
                            Text(
                              '${country.leader.displayName} · '
                              '${country.leader.trait.label} · '
                              '«${country.leader.party}»',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.42),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!country.leader.isEmpty) ...[
                      const SizedBox(width: 8),
                      LeaderMonogram(
                        name: country.leader.displayName,
                        size: 38,
                      ),
                    ],
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: relationColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Отношения: ${relation > 0 ? '+' : ''}$relation',
                        style: TextStyle(
                          color: relationColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (_message != null) ...[
                  const SizedBox(height: 10),
                  _buildMessage(),
                ],
              ];
              final overview = <Widget>[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    _SheetMetric(label: 'ВВП', value: _money(country.gdp)),
                    _SheetMetric(
                      label: 'Население',
                      value: '${_num(country.population)} млн',
                    ),
                    _SheetMetric(
                      label: 'Профиль ИИ',
                      value: country.aiProfile.label,
                    ),
                    _SheetMetric(label: 'Цель', value: _goalLabel(plan.goal)),
                    _SheetMetric(
                      label: 'Репутация',
                      value: country.reputation.toStringAsFixed(0),
                    ),
                    _SheetMetric(
                      label: 'Власть',
                      value: country.government.label,
                    ),
                    _SheetMetric(
                      label: 'Стабильность',
                      value: revealed
                          ? country.stability.toStringAsFixed(0)
                          : '—',
                    ),
                    _SheetMetric(
                      label: 'Технологии',
                      value: revealed ? country.tech.toStringAsFixed(1) : '—',
                    ),
                    _SheetMetric(
                      label: 'Армия',
                      value: revealed ? '${_num(country.army, 0)} тыс.' : '—',
                    ),
                    _SheetMetric(
                      label: 'Пленные',
                      value:
                          '${_num(sim.powsHeldBy(game.state, country.id), 1)} тыс.',
                    ),
                    if (country.powPressure > 0.05)
                      _SheetMetric(
                        label: 'Давление плена',
                        value: '${country.powPressure.toStringAsFixed(0)}%',
                      ),
                    _SheetMetric(
                      label: 'Казна',
                      value: revealed ? _money(country.treasury) : '—',
                    ),
                    _SheetMetric(
                      label: 'Военный бюджет',
                      value: revealed ? _pct(country.militaryShare) : '—',
                    ),
                    _SheetMetric(
                      label: 'Разведка',
                      value: revealed ? _pct(country.intelShare) : '—',
                    ),
                    _SheetMetric(
                      label: 'Влияние',
                      value: '$influence / ${game.maxInfluence}',
                    ),
                    _SheetMetric(
                      label: 'Ресурсы',
                      value: sim.resourceProfileLabel(
                        country.id,
                        state: game.state,
                      ),
                    ),
                    _SheetMetric(
                      label: 'Снабжение',
                      value:
                          '${(game.resourceSecurityOf(country.id) * 100).round()}%',
                    ),
                    if (topGrudge != null)
                      _SheetMetric(
                        label: 'Главная обида',
                        value:
                            '${game.state.countries[topGrudge.key]?.name ?? '—'} '
                            '${topGrudge.value}',
                      ),
                    if (country.memory.warWins + country.memory.warLosses > 0)
                      _SheetMetric(
                        label: 'Войны',
                        value:
                            '${country.memory.warWins} / '
                            '${country.memory.warLosses}',
                      ),
                    if (crisis != null)
                      _SheetMetric(
                        label: 'Политический кризис',
                        value:
                            '${crisis.stage.label} · ${crisis.severity.round()}%',
                      ),
                    if (chain != null)
                      _SheetMetric(
                        label: 'Сюжет',
                        value:
                            '${sim.chainById(chain.chainId)?.title ?? chain.chainId}'
                            ' · этап ${chain.stageIndex + 1}',
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'План: ${plan.reason}'
                  '${plan.targetId.isEmpty ? '' : ' · цель: ${game.state.countries[plan.targetId]?.name ?? plan.targetId}'}',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.62),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                if (plan.step.isNotEmpty || plan.progress > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Шаг: ${plan.step.isEmpty ? 'в работе' : plan.step}'
                      ' · прогресс ${plan.progress}%',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.55),
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (country.warPreparationDay >= 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Подготовка к войне: '
                      '${game.state.day - country.warPreparationDay} дн.',
                      style: TextStyle(
                        color: AppColors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (!revealed) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Точные данные об экономике и армии скрыты. '
                    'Запусти разведку ниже.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
                if (game.postureFrom(countryId) != null) ...[
                  const SizedBox(height: 18),
                  _SectionTitle('Намерения'),
                  const SizedBox(height: 8),
                  _buildPostureCard(game.postureFrom(countryId)!),
                ],
                if (game.coalitionAgainst(countryId) != null) ...[
                  const SizedBox(height: 18),
                  _SectionTitle('Коалиция против'),
                  const SizedBox(height: 8),
                  _buildCoalitionCard(game.coalitionAgainst(countryId)!),
                ],
                if (game.aiDecisionsFor(countryId).isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _SectionTitle('Последние решения'),
                  const SizedBox(height: 8),
                  for (final decision in game.aiDecisionsFor(countryId))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.text.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'День ${decision.day + 1} · '
                              '${_decisionLabel(decision.action)}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.45),
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              decision.summary,
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (decision.factors.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 2,
                                  children: [
                                    for (final factor in decision.factors)
                                      Text(
                                        '${factor.label}: '
                                        '${factor.weight > 0 ? '+' : ''}'
                                        '${factor.weight}',
                                        style: TextStyle(
                                          color: factor.weight >= 0
                                              ? const Color(0xFF1E8E5A)
                                              : const Color(0xFFC0392B),
                                          fontSize: 11,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ];
              final actions = <Widget>[
                _SectionTitle('Отношения'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: influence > 0
                          ? () =>
                                _run(context, game.improveRelations(countryId))
                          : null,
                      icon: const Icon(Icons.handshake_outlined, size: 18),
                      label: Text(
                        'Улучшить +8 · 1 влияние · '
                        '${_money(game.improveRelationsCost)}',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: influence > 0
                          ? () => _run(context, game.sendAid(countryId))
                          : null,
                      icon: const Icon(Icons.volunteer_activism, size: 18),
                      label: Text(
                        'Помощь +15 · 1 влияние · ${_money(game.aidCost)}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: influence > 0
                          ? () => _run(context, game.condemn(countryId))
                          : null,
                      icon: const Icon(Icons.thumb_down_alt_outlined, size: 18),
                      label: const Text('Осудить −15 · 1 влияние'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Деньги списываются из казны сразу: делегация — '
                  '${_money(game.improveRelationsCost)}, помощь — '
                  '${_money(game.aidCost)}. Дополнительно тратится '
                  '1 очко влияния. Осуждение стоит только влияние.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.55),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                if (ourPows > 0.001 || theirPows > 0.001) ...[
                  const SizedBox(height: 18),
                  _SectionTitle('Пленные'),
                  const SizedBox(height: 6),
                  Text(
                    'Наши у ${country.name}: ${_num(ourPows, 1)} тыс. · '
                    'их у нас: ${_num(theirPows, 1)} тыс.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.65),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => activeWar != null
                        ? showPowExchangeDialog(context, game, activeWar)
                        : showPeacetimePowExchangeDialog(
                            context,
                            game,
                            country.id,
                          ),
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Быстрый обмен'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Деньги за пленных и другие условия — в разделе '
                    '«Переговоры» ниже.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.5),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _SectionTitle('Переговоры'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _openUnifiedNegotiation(context),
                      icon: const Icon(Icons.handshake_outlined, size: 18),
                      label: const Text('Переговоры'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _SectionTitle('Чего хочет страна'),
                const SizedBox(height: 8),
                _buildWantsCard(),
                const SizedBox(height: 18),
                Row(
                  children: [const Expanded(child: _SectionTitle('Договоры'))],
                ),
                const SizedBox(height: 8),
                _actionGrid([
                  for (final type in sim.TreatyType.values)
                    _buildTreatyRow(context, type, relation, influence),
                ]),
                const SizedBox(height: 8),
                _SectionTitle('Санкции'),
                const SizedBox(height: 8),
                _actionGrid(
                  _buildSanctions(context, influence),
                  minItemWidth: 300,
                ),
                const SizedBox(height: 18),
                _SectionTitle('Граница'),
                const SizedBox(height: 8),
                _buildBorderSection(context, revealed),
                const SizedBox(height: 18),
                _SectionTitle('Война'),
                const SizedBox(height: 8),
                _buildWarSection(context, influence),
                const SizedBox(height: 18),
                IntelSection(
                  game: game,
                  countryId: countryId,
                  onResult: _runIntel,
                ),
                const SizedBox(height: 14),
                Text(
                  influence > 0
                      ? 'Действия стоят очки влияния: +3 в день, максимум '
                            '${game.maxInfluence}. Страна оценивает договор по '
                            'отношениям, силе сторон и обязательствам.'
                      : 'Очки влияния закончились. Заверши день, чтобы '
                            'восстановить их.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.4),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ];
              return LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  if (!wide) {
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: top,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: SegmentedTabs(
                            tabs: const [
                              UiTab('Обзор', icon: Icons.analytics_outlined),
                              UiTab('Действия', icon: Icons.tune),
                            ],
                            selectedIndex: _tab,
                            onSelected: (index) {
                              setState(() => _tab = index);
                              if (_scroll.hasClients) _scroll.jumpTo(0);
                            },
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: SingleChildScrollView(
                            key: ValueKey('country-tab-$_tab'),
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _tab == 0 ? overview : actions,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...top,
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: overview,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: actions,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndRun(
    BuildContext context, {
    required String title,
    required String body,
    required Future<void> Function() action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Подтвердить'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) await action();
  }

  Widget _buildPostureCard(sim.ForeignPolicyPosture posture) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${posture.stage.label} · ${postureGoalLabel(posture.goal)}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Уверенность: ${posture.confidence}%',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          if (posture.evidence.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final evidence in posture.evidence)
              Text(
                '• $evidence',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoalitionCard(sim.Coalition coalition) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${coalition.name} · ${coalition.members.length} участников',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            coalition.members
                .take(6)
                .map((id) => game.state.countries[id]?.name ?? id)
                .join(', '),
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWantsCard() {
    sim.TreatyType? bestType;
    sim.DiplomaticDecision? bestDecision;
    for (final type in sim.TreatyType.values) {
      final decision = game.treatyDecisionWith(countryId, type);
      if (bestDecision == null ||
          decision.confidence > bestDecision.confidence) {
        bestType = type;
        bestDecision = decision;
      }
    }
    if (bestType == null || bestDecision == null) {
      return Text(
        'Недостаточно данных о предпочтениях страны.',
        style: TextStyle(
          color: AppColors.text.withValues(alpha: 0.5),
          fontSize: 11,
        ),
      );
    }
    final positives = bestDecision.positiveFactors.take(3).toList();
    final negatives = bestDecision.negativeFactors.take(2).toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF3D5AFE).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Сейчас вероятнее всего: ${bestType.label} · '
            'шанс ${bestDecision.confidence}%',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          if (positives.isEmpty && negatives.isEmpty)
            Text(
              'Страна нейтральна: решают отношения и сила.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.5),
                fontSize: 11,
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final factor in positives)
                  Text(
                    '+ ${factor.label} (${factor.weight})',
                    style: const TextStyle(
                      color: Color(0xFF1E8E5A),
                      fontSize: 11,
                    ),
                  ),
                for (final factor in negatives)
                  Text(
                    '− ${factor.label} (${factor.weight.abs()})',
                    style: const TextStyle(
                      color: Color(0xFFC0392B),
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _actionGrid(
    List<Widget> children, {
    double minItemWidth = 280,
    double spacing = 8,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite || available <= 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }
        if (children.isEmpty) return const SizedBox.shrink();
        final maxColumns = math.max(
          1,
          ((available + spacing) / (minItemWidth + spacing)).floor(),
        );
        final columns = math.min(children.length, maxColumns);
        final itemWidth = (available - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }

  Widget _buildTreatyRow(
    BuildContext context,
    sim.TreatyType type,
    int relation,
    int influence,
  ) {
    sim.Treaty? active;
    for (final treaty in game.treatiesWith(countryId)) {
      if (treaty.type == type) {
        active = treaty;
        break;
      }
    }

    final blocked = _proposalBlock(type, active);
    final subtitle = active != null
        ? (active.expiresDay == null
              ? 'Бессрочно'
              : 'Действует до ${_formatDate(_dateForDay(active.expiresDay!))}')
        : blocked ??
              'Шанс: ${game.treatyChance(countryId, type)}% · '
                  'отношения ≥ ${type.relationThreshold}';

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active != null
              ? const Color(0x559FE3B0)
              : AppColors.text.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                _treatyIcon(type),
                size: 19,
                color: active != null
                    ? const Color(0xFF1E8E5A)
                    : AppColors.text.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  type.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (active != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x229FE3B0),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Действует',
                    style: TextStyle(
                      color: Color(0xFF1E8E5A),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  'шанс ${game.treatyChance(countryId, type)}%',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.45),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active != null
                  ? const Color(0xFF1E8E5A)
                  : AppColors.text.withValues(alpha: 0.5),
              fontSize: 11,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          if (active == null)
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed:
                        blocked == null && influence >= type.influenceCost
                        ? () =>
                              _run(context, game.proposeTreaty(countryId, type))
                        : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(fontSize: 11),
                    ),
                    child: Text('Предложить · ${type.influenceCost} влияние'),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: 'Договор с пакетом помощи',
                  onPressed: blocked == null && influence >= type.influenceCost
                      ? () => _run(
                          context,
                          game.proposeTreatyPackage(countryId, type),
                        )
                      : null,
                  icon: const Icon(Icons.volunteer_activism, size: 16),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  List<Widget> _buildSanctions(BuildContext context, int influence) {
    final widgets = <Widget>[];
    final mySanctions = game.mySanctionsAgainst(countryId);
    final sanctionedByTarget = game.isSanctionedBy(countryId);

    for (final sanction in mySanctions) {
      widgets.add(
        _SanctionCard(
          icon: Icons.gavel,
          title: 'Ваши санкции действуют',
          subtitle:
              'до ${_formatDate(_dateForDay(sanction.expiresDay))} · '
              'урон −${sanction.severity}% роста ВВП',
          action: OutlinedButton(
            onPressed: influence > 0
                ? () => _run(context, game.liftSanctions(countryId))
                : null,
            child: const Text('Снять · 1 влияние'),
          ),
        ),
      );
    }

    if (sanctionedByTarget) {
      widgets.add(
        _SanctionCard(
          icon: Icons.report_gmailerrorred,
          title: 'Санкции против вас',
          subtitle: 'Страна ограничивает вашу торговлю и рост экономики.',
          color: const Color(0xFFC0392B),
          action: OutlinedButton(
            onPressed: influence > 0 && game.warWith(countryId) == null
                ? () => _run(context, game.requestLiftSanctions(countryId))
                : null,
            child: const Text('Попросить снять · 1 влияние'),
          ),
        ),
      );
    }

    if (mySanctions.isEmpty) {
      widgets.add(
        _SanctionCard(
          icon: Icons.gavel,
          title: 'Ввести санкции',
          subtitle:
              'Урон −1…−3% роста ВВП цели. Торговое соглашение и союз '
              'будут разорваны.',
          action: FilledButton.tonal(
            onPressed: influence > 0
                ? () => _confirmAndRun(
                    context,
                    title: 'Ввести санкции?',
                    body:
                        'Санкции ударят по росту ВВП цели, но ухудшат отношения '
                        'и разорвут торговое соглашение.',
                    action: () =>
                        _run(context, game.imposeSanctions(countryId)),
                  )
                : null,
            child: const Text('Ввести · 1 влияние'),
          ),
        ),
      );
    }

    sim.Embargo? myEmbargo;
    for (final embargo in game.myEmbargoes) {
      if (embargo.targetId == countryId) {
        myEmbargo = embargo;
        break;
      }
    }
    if (myEmbargo != null) {
      final resources = myEmbargo.resources
          .map((kind) => kind.label.toLowerCase())
          .join(', ');
      widgets.add(
        _SanctionCard(
          icon: Icons.block,
          title: 'Эмбарго действует',
          subtitle:
              'до ${_formatDate(_dateForDay(myEmbargo.expiresDay))} · $resources',
          action: OutlinedButton(
            onPressed: influence > 0
                ? () => _run(context, game.liftEmbargo(countryId))
                : null,
            child: const Text('Снять · 1 влияние'),
          ),
        ),
      );
    } else if (game.exportResources.isNotEmpty) {
      final resources = game.exportResources
          .map((kind) => kind.label.toLowerCase())
          .join(', ');
      widgets.add(
        _SanctionCard(
          icon: Icons.block,
          title: 'Ввести эмбарго',
          subtitle:
              'Запрет экспорта: $resources. Снижает снабжение цели '
              'и её рост, но обрывает торговлю.',
          action: FilledButton.tonal(
            onPressed: influence > 0
                ? () => _confirmAndRun(
                    context,
                    title: 'Ввести эмбарго?',
                    body:
                        'Эмбарго снизит снабжение цели, но обернётся потерей '
                        'торговли и ухудшением отношений.',
                    action: () => _run(context, game.imposeEmbargo(countryId)),
                  )
                : null,
            child: const Text('Эмбарго · 1 влияние'),
          ),
        ),
      );
    }

    if (game.isEmbargoedBy(countryId)) {
      widgets.add(
        _SanctionCard(
          icon: Icons.report_gmailerrorred,
          title: 'Эмбарго против вас',
          subtitle: 'Страна ограничивает поставки ресурсов и рост экономики.',
          color: const Color(0xFFC0392B),
          action: OutlinedButton(
            onPressed: influence > 0 && game.warWith(countryId) == null
                ? () => _run(context, game.requestLiftEmbargo(countryId))
                : null,
            child: const Text('Попросить снять · 1 влияние'),
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _buildBorderSection(BuildContext context, bool revealed) {
    final to = game.borderTensionTo(countryId);
    final from = game.borderTensionFrom(countryId);
    final lines = <String>[];
    if (to.troops > 0) {
      lines.add(
        'Ваши войска у границы: ${_num(to.troops, 1)} тыс. '
        '(${(to.share * 100).round()}% армии).',
      );
      lines.add(
        to.isThreat
            ? 'Это сосредоточение сил: сосед стянет войска навстречу и может '
                  'начать частичную мобилизацию.'
            : to.isAlert
            ? 'Сосед уже заметил сосредоточение и может прислать официальное '
                  'письмо с требованием отвести войска.'
            : 'Обычный гарнизон, угрозы для соседа нет.',
      );
    } else {
      lines.add('У границы нет ваших войск.');
    }
    if (!revealed) {
      lines.add(
        'Войска соседа у вашей границы известны только после разведки.',
      );
    } else if (from.troops > 0) {
      lines.add(
        'Их войска у вашей границы: ${_num(from.troops, 1)} тыс.'
        '${from.isThreat
            ? ' — сосредоточение сил против вас.'
            : from.isAlert
            ? ' — сосредоточение, за которым следят.'
            : '.'}',
      );
    }
    if (game.mobilizationLevel.isActive) {
      lines.add(
        'Ваша мобилизация: '
        '${game.mobilizationLevel.label.toLowerCase()}. '
        'Пока она активна, экономика несёт повышенные расходы.',
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: to.isAlert || (revealed && from.isAlert)
              ? const Color(0x55FFD166)
              : AppColors.text.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          if (to.troops > 0) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                game.withdrawTroopsFromBorder(countryId);
                _showMessage(
                  'Войска отведены от границы. Отношения улучшились на 5.',
                  true,
                );
              },
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Отвести войска'),
            ),
          ],
          if (game.mobilizationLevel == sim.MobilizationLevel.none &&
              (to.isAlert || (revealed && from.isAlert))) ...[
            const SizedBox(height: 6),
            FilledButton.tonalIcon(
              onPressed: game.partialMobilizationPlan.available
                  ? () {
                      final plan = game.partialMobilizationPlan;
                      game.mobilize(target: sim.MobilizationLevel.partial);
                      _showMessage(
                        'Частичная мобилизация: призвано '
                        '${_num(plan.recruits, 1)} тыс. солдат.',
                        true,
                      );
                    }
                  : null,
              icon: const Icon(Icons.groups_2_outlined, size: 18),
              label: const Text('Частичная мобилизация'),
            ),
          ],
          if (game.mobilizationLevel.isActive) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                game.demobilize();
                _showMessage(
                  'Мобилизация отменена. Нагрузка на экономику снижена.',
                  true,
                );
              },
              icon: const Icon(Icons.person_remove_outlined, size: 18),
              label: const Text('Отменить мобилизацию'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWarSection(BuildContext context, int influence) {
    final war = game.warWith(countryId);
    if (war != null) {
      final score = game.warScore(war.id);
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0x15FF9A9A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x55FF9A9A)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.military_tech_outlined,
              size: 20,
              color: Color(0xFFC0392B),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Война идёт',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Военный счёт: ${score > 0 ? '+' : ''}$score. '
                    'Бои и мир — в штабе войны.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final block = game.warDeclarationBlock(countryId);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.military_tech_outlined,
            size: 20,
            color: AppColors.text.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Объявление войны',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  block ??
                      'Есть общая граница. Война ударит по отношениям '
                          'и стабильности. Стоимость: 1 влияние.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: block != null
                        ? const Color(0xFFC0392B)
                        : AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: block == null && influence > 0
                ? () => _confirmWar(context)
                : null,
            child: const Text('Объявить войну'),
          ),
        ],
      ),
    );
  }

  Future<void> _openUnifiedNegotiation(BuildContext context) async {
    final war = game.warWith(countryId);
    var session = game.openNegotiationWith(countryId);
    if (session == null) {
      if (war != null) {
        game.openPeaceNegotiation(war.id);
        for (final item in game.negotiations) {
          if (item.isOpen && item.warId == war.id) {
            session = item;
            break;
          }
        }
      } else {
        game.openTreatyNegotiation(countryId, null);
        for (final item in game.negotiations) {
          if (item.isOpen &&
              item.context == sim.NegotiationContext.treaty &&
              item.responderId == countryId) {
            session = item;
            break;
          }
        }
      }
    }
    if (session == null || !mounted) return;
    await showNegotiationSheet(
      context,
      controller: game,
      sessionId: session.id,
    );
  }

  Future<void> _confirmWar(BuildContext context) async {
    final name = game.state.countries[countryId]?.name ?? countryId;
    final playerId = game.state.playerCountryId;
    final yourArmy = game.armyOf(playerId);
    final known = game.isIntelRevealed(countryId);
    final enemyArmy = game.armyOf(countryId);
    final yourAllies = game.militaryAlliesCount(playerId);
    final enemyAllies = game.militaryAlliesCount(countryId);
    final ratio = known && enemyArmy > 0 ? yourArmy / enemyArmy : null;
    final assessment = ratio == null
        ? 'Силы противника неизвестны. Проведи разведку, '
              'чтобы увидеть его армию.'
        : ratio >= 1.5
        ? 'Вы заметно сильнее.'
        : ratio >= 1.1
        ? 'У вас небольшое преимущество.'
        : ratio >= 0.9
        ? 'Силы примерно равны.'
        : ratio >= 0.6
        ? 'Противник сильнее вас.'
        : 'Противник значительно сильнее.';

    final cause = game.casusBelliFor(countryId);
    final preview = game.warDeclarationPreview(countryId);
    final frontRatio = preview.enemyFront > 0
        ? preview.ownFront / preview.enemyFront
        : null;
    final frontAssessment = frontRatio == null
        ? null
        : frontRatio >= 1.5
        ? 'На фронте у вас заметный перевес.'
        : frontRatio >= 1.15
        ? 'На фронте у вас небольшой перевес.'
        : frontRatio >= 0.9
        ? 'На фронте примерное равенство.'
        : 'На фронте противник сильнее вас.';
    final defenderRegions =
        game.state.regions.values
            .where((region) => region.ownerId == countryId)
            .toList(growable: false)
          ..sort((a, b) => b.gdp.compareTo(a.gdp));
    var selectedGoal = sim.WarGoalType.territory;
    String? selectedRegionId = defenderRegions.isEmpty
        ? null
        : defenderRegions.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          title: Text('Объявить войну: $name?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Вся армия: ${_num(yourArmy, 0)} тыс.'),
                const SizedBox(height: 4),
                Text(
                  known
                      ? 'Армия противника: ${_num(enemyArmy, 0)} тыс.'
                      : 'Армия противника: неизвестна',
                ),
                const SizedBox(height: 4),
                Text(
                  'На общей границе: ${_num(preview.ownFront, 1)} тыс. '
                  'против ${_num(preview.enemyFront, 1)} тыс.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (frontAssessment != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    frontAssessment,
                    style: TextStyle(
                      color: preview.frontAdvantage
                          ? const Color(0xFF1E8E5A)
                          : const Color(0xFFC0392B),
                      fontSize: 12,
                    ),
                  ),
                ],
                if (preview.frontWarning != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    preview.frontWarning!,
                    style: const TextStyle(
                      color: Color(0xFFC0392B),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'Военные союзники: у вас $yourAllies, у противника $enemyAllies',
                ),
                if (preview.enemyAllyNames.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'За противника могут вступить: '
                    '${preview.enemyAllyNames.take(4).join(', ')}'
                    '${preview.enemyAllyNames.length > 4 ? ' и другие' : ''}.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.6),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
                if (preview.expectedCondemnations > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Ожидаемая реакция: ~${preview.expectedCondemnations} '
                    'стран осудят'
                    '${preview.expectedSanctions > 0 ? ', ~${preview.expectedSanctions} могут ввести санкции' : ''}.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.6),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  assessment,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ratio != null && ratio < 0.9
                        ? const Color(0xFFC0392B)
                        : const Color(0xFF1E8E5A),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Причина войны: ${cause.type.label.toLowerCase()}. '
                  '${cause.text}',
                  style: const TextStyle(
                    color: Color(0xFFB26A00),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<sim.WarGoalType>(
                  key: ValueKey(selectedGoal),
                  initialValue: selectedGoal,
                  decoration: const InputDecoration(
                    labelText: 'Цель войны',
                    isDense: true,
                  ),
                  items: [
                    for (final type in sim.WarGoalType.values)
                      DropdownMenuItem(
                        value: type,
                        child: Text(
                          type.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setLocalState(() {
                      selectedGoal = value;
                      if (value == sim.WarGoalType.territory &&
                          selectedRegionId == null &&
                          defenderRegions.isNotEmpty) {
                        selectedRegionId = defenderRegions.first.id;
                      }
                    });
                  },
                ),
                if (selectedGoal == sim.WarGoalType.territory) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    key: ValueKey('$selectedGoal-$selectedRegionId'),
                    initialValue: selectedRegionId,
                    decoration: const InputDecoration(
                      labelText: 'Регион требования',
                      isDense: true,
                    ),
                    items: [
                      for (final region in defenderRegions.take(30))
                        DropdownMenuItem(
                          value: region.id,
                          child: Text(
                            '${region.name} · ${formatMoney(region.gdp)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setLocalState(() => selectedRegionId = value);
                    },
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Война ухудшит отношения, снизит стабильность и начнёт '
                  'бои за регионы. Союзники противника могут вступить.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Объявить'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      _runWar(
        game.declareWar(
          countryId,
          goalType: selectedGoal,
          goalRegionId: selectedGoal == sim.WarGoalType.territory
              ? selectedRegionId
              : null,
        ),
      );
    }
  }

  String? _proposalBlock(sim.TreatyType type, sim.Treaty? active) {
    if (active != null) return 'Уже действует';
    if (type == sim.TreatyType.economicUnion) {
      return 'Создаётся в разделе «Союзы»: доход, рост ВВП и ресурсы';
    }
    if (type == sim.TreatyType.militaryAlliance) {
      return 'Создаётся в разделе «Союзы»';
    }
    if (type == sim.TreatyType.nonAggressionPact &&
        game
            .treatiesWith(countryId)
            .any((treaty) => treaty.type == sim.TreatyType.militaryAlliance)) {
      return 'Военный союз уже даёт гарантии';
    }
    if (game.hasSanctionsOn(countryId)) return 'Сначала снимите санкции';
    if (game.isSanctionedBy(countryId)) {
      return 'Страна ввела санкции против вас';
    }
    if (game.hasEmbargoOn(countryId)) return 'Сначала снимите эмбарго';
    if (game.isEmbargoedBy(countryId)) {
      return 'Страна ввела эмбарго против вас';
    }
    final relation = game.relationWith(countryId);
    if (relation < type.relationThreshold) {
      return 'Нужны отношения ≥ ${type.relationThreshold}';
    }
    if (game.influence < type.influenceCost) {
      return 'Нужно ${type.influenceCost} очк. влияния';
    }
    return null;
  }

  Widget _buildMessage() {
    final color = _messageOk
        ? const Color(0xFF1E8E5A)
        : const Color(0xFFC0392B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            _messageOk ? Icons.check_circle_outline : Icons.info_outline,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _message!,
              style: TextStyle(color: color, fontSize: 12, height: 1.3),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _message = null),
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            color: color,
          ),
        ],
      ),
    );
  }

  Future<void> _run(BuildContext context, sim.DiplomacyOutcome outcome) async {
    if (outcome.ok && outcome.accepted) {
      FeedbackService.success();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
    final decision = outcome.decision;
    if (decision == null || !mounted) return;
    final accepted = decision.accepted;
    final body = accepted
        ? 'Мы рассмотрели ваше предложение и готовы его принять. '
              '${outcome.message}'
        : 'Мы внимательно рассмотрели ваше предложение, но вынуждены '
              'отказать. ${outcome.message}';
    await showOfficialLetterDialog(
      context,
      state: game.state,
      fromCountryId: countryId,
      title: accepted ? 'Предложение принято' : 'Предложение отклонено',
      body: body,
      decision: decision,
    );
  }

  void _runIntel(sim.IntelOutcome outcome) {
    if (outcome.ok && outcome.success) {
      FeedbackService.success();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok && outcome.success);
  }

  void _runWar(sim.WarOutcome outcome) {
    if (outcome.ok && outcome.accepted) {
      FeedbackService.war();
    } else {
      FeedbackService.warning();
    }
    _showMessage(outcome.message, outcome.ok && outcome.accepted);
  }

  void _showMessage(String message, bool good) {
    setState(() {
      _message = message;
      _messageOk = good;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        0,
        duration: AppSettings.instance.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }
}

String _goalLabel(sim.AiGoal goal) => switch (goal) {
  sim.AiGoal.survive => 'Выжить',
  sim.AiGoal.secureBorder => 'Защитить границу',
  sim.AiGoal.secureResources => 'Обеспечить ресурсы',
  sim.AiGoal.recoverTerritory => 'Вернуть территории',
  sim.AiGoal.developEconomy => 'Развивать экономику',
  sim.AiGoal.expandInfluence => 'Расширить влияние',
  sim.AiGoal.containRival => 'Сдержать соперника',
};

class _SanctionCard extends StatelessWidget {
  const _SanctionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
    this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.text.withValues(alpha: 0.55);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: accent),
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
                    color: AppColors.text.withValues(alpha: 0.5),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.text.withValues(alpha: 0.65),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _SheetMetric extends StatelessWidget {
  const _SheetMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

IconData _treatyIcon(sim.TreatyType type) {
  return switch (type) {
    sim.TreatyType.tradeAgreement => Icons.local_shipping_outlined,
    sim.TreatyType.nonAggressionPact => Icons.shield_outlined,
    sim.TreatyType.economicUnion => Icons.hub_outlined,
    sim.TreatyType.militaryAlliance => Icons.military_tech_outlined,
  };
}

DateTime _dateForDay(int day) =>
    sim.WorldState.startDate.add(Duration(days: day));

const List<String> _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

String _formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

String _num(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  final parts = text.split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return parts.length > 1 ? '$integer,${parts[1]}' : integer;
}

String _money(double value) => formatMoney(value);

String _pct(double value) => '${(value * 100).toStringAsFixed(1)}%';
