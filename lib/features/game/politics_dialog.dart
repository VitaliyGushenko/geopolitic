import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';

import 'package:geopolitica/features/common/app_colors.dart';
import 'package:geopolitica/features/common/leader_monogram.dart';

Future<void> showPoliticsDialog(
  BuildContext context,
  GameController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) => _PoliticsDialog(controller: controller),
  );
}

class _PoliticsDialog extends StatelessWidget {
  const _PoliticsDialog({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final country = controller.country;
        final election = controller.daysToElection;
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.account_balance, color: Color(0xFF3D5AFE)),
              SizedBox(width: 10),
              Text('Внутренняя политика'),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${country.government.label} · ${country.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (!country.leader.isEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        LeaderMonogram(
                          name: country.leader.displayName,
                          size: 44,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${country.leader.displayName} · '
                            '${country.leader.title} · '
                            '${country.leader.trait.label} · '
                            '«${country.leader.party}»',
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.65),
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      _Metric(
                        label: 'Легитимность',
                        value: country.legitimacy.toStringAsFixed(0),
                        color: const Color(0xFF1E8E5A),
                      ),
                      _Metric(
                        label: 'Элиты',
                        value: country.eliteSupport.toStringAsFixed(0),
                        color: country.eliteSupport < 25
                            ? const Color(0xFFC0392B)
                            : const Color(0xFFB26A00),
                      ),
                      _Metric(
                        label: 'Коррупция',
                        value: country.corruption.toStringAsFixed(0),
                        color: country.corruption > 50
                            ? const Color(0xFFC0392B)
                            : const Color(0xFF3D5AFE),
                      ),
                      _Metric(
                        label: 'Стабильность',
                        value: country.stability.toStringAsFixed(0),
                        color: const Color(0xFF3D5AFE),
                      ),
                      _Metric(
                        label: 'Реваншизм',
                        value: country.revanchism.toStringAsFixed(0),
                        color: country.revanchism > 50
                            ? const Color(0xFFC0392B)
                            : AppColors.text.withValues(alpha: 0.7),
                      ),
                      _Metric(
                        label: 'Выборы',
                        value: election == null ? 'нет' : 'через $election дн.',
                        color: election != null && election <= 30
                            ? const Color(0xFFB26A00)
                            : AppColors.text.withValues(alpha: 0.7),
                      ),
                      _Metric(
                        label: 'Армия',
                        value: sim
                            .factionSupport(country, 'army')
                            .toStringAsFixed(0),
                        color: const Color(0xFFC0392B),
                      ),
                      _Metric(
                        label: 'Бизнес',
                        value: sim
                            .factionSupport(country, 'business')
                            .toStringAsFixed(0),
                        color: const Color(0xFF1E8E5A),
                      ),
                      _Metric(
                        label: 'Общество',
                        value: sim
                            .factionSupport(country, 'society')
                            .toStringAsFixed(0),
                        color: const Color(0xFF3D5AFE),
                      ),
                      _Metric(
                        label: 'Регионы',
                        value: sim
                            .factionSupport(country, 'regions')
                            .toStringAsFixed(0),
                        color: const Color(0xFFB26A00),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Партии и коалиция',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  for (final party in sim.PoliticalParty.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 190,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  party.label,
                                  style: TextStyle(
                                    color: AppColors.text.withValues(
                                      alpha: 0.65,
                                    ),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  sim.partyProgram(party),
                                  style: TextStyle(
                                    color: AppColors.text.withValues(
                                      alpha: 0.4,
                                    ),
                                    fontSize: 11,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                minHeight: 8,
                                value:
                                    (country.partySupport[party.code] ?? 0) /
                                    100,
                                backgroundColor: AppColors.border,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '${(country.partySupport[party.code] ?? 0).toStringAsFixed(0)}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    'Коалиция: ${country.coalition.isEmpty ? 'нет' : country.coalition.map((code) => sim.PoliticalParty.fromCode(code).label).join(" + ")}',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.6),
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    'Курс: рост +${(sim.coalitionGrowthBonus(country) * 100).toStringAsFixed(2)} % в год · '
                    'стабильность +${(sim.coalitionStabilityBonus(country) * 30).toStringAsFixed(2)} в месяц',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                    ),
                  ),
                  if (country.civilWar) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Гражданская война: '
                      '${controller.state.regions.values.where((region) => region.ownerId == country.id && region.rebelControl).length} '
                      'регион(ов) под контролем повстанцев.',
                      style: TextStyle(
                        color: const Color(0xFFC0392B),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    _politicalHint(country),
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  if (controller.playerCrisis != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x22FF6B6B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x55FF6B6B)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Политический кризис: '
                            '${controller.playerCrisis!.stage.label} · '
                            '${controller.playerCrisis!.severity.round()}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFC0392B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Причина: '
                            '${controller.playerCrisis!.cause.label.toLowerCase()}. '
                            'Нужно выбрать ответ.',
                            style: TextStyle(
                              color: AppColors.text.withValues(alpha: 0.6),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final response
                                  in sim.PoliticalCrisisResponse.values)
                                FilledButton.tonal(
                                  onPressed: () {
                                    controller.resolvePlayerCrisis(response);
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${response.label}: принято.',
                                          ),
                                        ),
                                      );
                                  },
                                  child: Text(response.label),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final action in sim.PoliticalAction.values) ...[
                    _ActionCard(
                      controller: controller,
                      action: action,
                      amount: controller.politicalActionCost(action),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        );
      },
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.controller,
    required this.action,
    required this.amount,
  });

  final GameController controller;
  final sim.PoliticalAction action;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final affordable = controller.country.treasury >= amount;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(_iconFor(action), size: 20, color: const Color(0xFF3D5AFE)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _descriptionFor(action),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: affordable
                ? () {
                    final outcome = controller.performPoliticalAction(action);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(outcome.message)));
                  }
                : null,
            child: Text(formatMoney(amount)),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 105,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

String _politicalHint(sim.CountryState country) {
  if (country.eliteSupport < 20 && country.legitimacy < 35) {
    return 'Элиты и общество на грани. Возможен переворот: срочно '
        'нужны деньги на элиты или антикоррупционная кампания.';
  }
  if (country.corruption > 60) {
    return 'Коррупция разъедает бюджет и доверие. Антикоррупционная '
        'кампания ударит по элитам, но оздоровит экономику.';
  }
  if (country.government == sim.GovernmentType.democracy) {
    return 'Демократия: выборы каждые 365 дней. Поддержка элит и '
        'легитимность определяют, сохранит ли власть большинство.';
  }
  if (country.government == sim.GovernmentType.authoritarian) {
    return 'Авторитарный режим: выборов нет, но низкая поддержка элит '
        'повышает риск силового переворота.';
  }
  return 'Гибридный режим: власть держится на балансе элит, общества '
      'и силовых структур.';
}

IconData _iconFor(sim.PoliticalAction action) {
  return switch (action) {
    sim.PoliticalAction.antiCorruption => Icons.gavel,
    sim.PoliticalAction.elitePatronage => Icons.handshake_outlined,
    sim.PoliticalAction.publicCampaign => Icons.campaign_outlined,
    sim.PoliticalAction.securityCrackdown => Icons.shield_outlined,
    sim.PoliticalAction.welfarePackage => Icons.volunteer_activism,
  };
}

String _descriptionFor(sim.PoliticalAction action) {
  return switch (action) {
    sim.PoliticalAction.antiCorruption =>
      'Коррупция −8, элиты −3, легитимность +2',
    sim.PoliticalAction.elitePatronage =>
      'Элиты +8, коррупция +4, легитимность −1',
    sim.PoliticalAction.publicCampaign =>
      'Легитимность +5, элиты −1, коррупция −1',
    sim.PoliticalAction.securityCrackdown =>
      'Стабильность +4, элиты +5, легитимность −4, общество −6',
    sim.PoliticalAction.welfarePackage =>
      'Стабильность +3, легитимность +4, общество +7, бизнес −4',
  };
}
