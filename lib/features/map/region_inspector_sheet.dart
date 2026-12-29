import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
import '../common/ui_kit.dart';
import 'map_data.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Карточка региона на карте: локальные показатели и действия.
Future<void> showRegionInspector(
  BuildContext context, {
  required GameController controller,
  required WorldMapData data,
  required String regionId,
  VoidCallback? onOpenEconomy,
}) {
  return showFullScreenPage<void>(
    context,
    (context) => _RegionInspectorSheet(
      controller: controller,
      data: data,
      regionId: regionId,
      onOpenEconomy: onOpenEconomy,
    ),
  );
}

class _RegionInspectorSheet extends StatelessWidget {
  const _RegionInspectorSheet({
    required this.controller,
    required this.data,
    required this.regionId,
    this.onOpenEconomy,
  });

  final GameController controller;
  final WorldMapData data;
  final String regionId;
  final VoidCallback? onOpenEconomy;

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
            listenable: controller,
            builder: (context, _) {
              final state = controller.state;
              final region = state.regions[regionId];
              if (region == null) {
                return const Center(child: Text('Регион не найден'));
              }
              final owner = state.countries[region.ownerId];
              final controllerCountry = state.countries[region.controllerId];
              final localNews = state.news
                  .where(
                    (item) =>
                        item.body.contains(region.name) ||
                        item.body.contains(owner?.name ?? ''),
                  )
                  .take(4)
                  .toList(growable: false);
              final isPlayer = region.controllerId == state.playerCountryId;
              final intelKnown =
                  isPlayer || controller.isIntelRevealed(region.controllerId);
              final investCost = controller.regionalInvestmentCost(region.id);
              final fortCost = controller.fortificationCost(region.id);

              return ListView(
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
                      if (owner != null)
                        CountryFlag(countryId: owner.id, width: 40, height: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              region.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              owner?.name ?? region.ownerId,
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.72),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  UiCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const UiSectionTitle(
                          'Экономика',
                          icon: Icons.account_balance_outlined,
                        ),
                        const SizedBox(height: 6),
                        UiMetricGrid(
                          metrics: [
                            UiMetric(
                              label: 'ВВП',
                              value: formatMoney(region.gdp),
                              tip:
                                  'ВВП региона. Сумма регионов страны равна её ВВП; '
                                  'оккупация и разрушения снижают вклад.',
                            ),
                            UiMetric(
                              label: 'Население',
                              value:
                                  '${formatNumber(region.population, digits: 1)} млн',
                              tip:
                                  'Городское население региона плюс доля сельского, '
                                  'распределённая по площади.',
                            ),
                            UiMetric(
                              label: 'Развитие',
                              value: region.development.toStringAsFixed(0),
                              tip:
                                  'Уровень развития: инфраструктура страны, '
                                  'урбанизация и доход региона. Влияет на ВВП и рост.',
                            ),
                            UiMetric(
                              label: 'Ресурс',
                              value: region.resource?.label ?? 'нет',
                              accent: region.resource != null,
                              tip:
                                  'Ресурсная специализация региона. Экспорт зависит '
                                  'от того, кто контролирует регион.',
                            ),
                            UiMetric(
                              label: 'Рельеф',
                              value: region.terrain.label,
                            ),
                            if (region.cityName.isNotEmpty)
                              UiMetric(
                                label: 'Город',
                                value: region.cityPopulation > 0
                                    ? '${region.cityName} · ${formatNumber(region.cityPopulation / 1000000, digits: 2)} млн'
                                    : region.cityName,
                                accent: true,
                              ),
                            if (region.isCapital)
                              const UiMetric(
                                label: 'Столица',
                                value: 'да',
                                accent: true,
                              ),
                            if (region.isPort)
                              const UiMetric(
                                label: 'Морской порт',
                                value: 'да',
                                accent: true,
                              ),
                            if (region.isCoastal)
                              const UiMetric(label: 'Берег', value: 'да'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const UiSectionTitle(
                          'Безопасность',
                          icon: Icons.shield_outlined,
                        ),
                        const SizedBox(height: 6),
                        UiMetricGrid(
                          metrics: [
                            UiMetric(
                              label: 'Укрепления',
                              value: intelKnown
                                  ? region.fortification.toStringAsFixed(0)
                                  : 'скрыто',
                              tip:
                                  'Уровень фортификаций (максимум 12). Каждый уровень '
                                  'даёт +8% к обороне, стоимость растёт с уровнем.',
                            ),
                            UiMetric(
                              label: 'Гарнизон',
                              value: intelKnown
                                  ? '${formatNumber(region.troops, digits: 1)} тыс.'
                                  : region.troops <= 0
                                  ? '≈0'
                                  : '≈${(region.troops / 10).round() * 10} тыс.',
                              tip:
                                  'Войска в регионе. Без разведки точная численность '
                                  'скрыта и показывается приблизительно.',
                            ),
                            UiMetric(
                              label: 'Разрушения',
                              value:
                                  '${region.destruction.toStringAsFixed(0)}%',
                              danger: region.destruction > 50,
                            ),
                            if (region.rebelControl)
                              UiMetric(
                                label: 'Повстанцы',
                                value:
                                    '${region.rebelStrength.toStringAsFixed(0)}%',
                                danger: true,
                              ),
                            UiMetric(
                              label: 'Контроль',
                              value:
                                  controllerCountry?.name ??
                                  region.controllerId,
                              danger: !isPlayer && region.isOccupied,
                            ),
                            if (region.isOccupied)
                              UiMetric(
                                label: 'Закрепление',
                                value:
                                    '${region.control.toStringAsFixed(0)}%'
                                    '${region.isConsolidated ? '' : ' · не закреплён'}',
                                danger: !region.isConsolidated,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const UiSectionTitle(
                          'Люди',
                          icon: Icons.groups_outlined,
                        ),
                        const SizedBox(height: 6),
                        UiMetricGrid(
                          metrics: [
                            UiMetric(
                              label: 'Недовольство',
                              value: intelKnown
                                  ? '${region.unrest.toStringAsFixed(0)}%'
                                  : 'скрыто',
                              danger: intelKnown && region.unrest > 60,
                              tip:
                                  'Растёт от войн, бедности и оккупации. Высокое '
                                  'недовольство повышает риск мятежа и сепаратизма.',
                            ),
                            UiMetric(
                              label: 'Лояльность',
                              value: intelKnown
                                  ? '${region.loyalty.toStringAsFixed(0)}%'
                                  : 'скрыто',
                              danger: intelKnown && region.loyalty < 35,
                              tip:
                                  'Поддержка центральной власти регионом. Падает от '
                                  'недовольства и неэффективного управления.',
                            ),
                            UiMetric(
                              label: 'Сепаратизм',
                              value: intelKnown
                                  ? '${region.separatism.toStringAsFixed(0)}%'
                                  : 'скрыто',
                              danger: intelKnown && region.separatism > 60,
                              tip:
                                  'Стремление региона отделиться. Растёт при высоком '
                                  'недовольстве и слабой стабильности страны.',
                            ),
                            UiMetric(
                              label: 'Беженцы',
                              value:
                                  '${formatNumber(region.refugees, digits: 2)} млн',
                              danger: region.refugees > region.population * 0.1,
                              tip:
                                  'Люди, покинувшие регион из-за войны и разрушений. '
                                  'Снижают население и ВВП региона.',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (isPlayer) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (region.rebelControl)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              final message = controller.suppressRebels(
                                region.id,
                              );
                              _showMessage(context, message);
                            },
                            icon: const Icon(Icons.gavel, size: 18),
                            label: const Text('Подавить мятеж'),
                          ),
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final outcome = controller.investInRegion(
                              region.id,
                            );
                            _showMessage(context, outcome.message);
                          },
                          icon: const Icon(Icons.trending_up, size: 18),
                          label: Text(
                            'Инвестировать · ${formatMoney(investCost)}',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final outcome = controller.buildFortification(
                              region.id,
                            );
                            _showMessage(context, outcome.message);
                          },
                          icon: const Icon(Icons.shield_outlined, size: 18),
                          label: Text('Укрепить · ${formatMoney(fortCost)}'),
                        ),
                        if (region.destruction > 1 || region.refugees > 0.001)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              controller.reconstructRegion(region.id);
                              final updated =
                                  controller.state.regions[region.id];
                              _showMessage(
                                context,
                                updated == null
                                    ? 'Регион не найден'
                                    : 'Восстановление: разрушения '
                                          '${updated.destruction.toStringAsFixed(0)}%, '
                                          'беженцы ${formatNumber(updated.refugees, digits: 2)} млн',
                              );
                            },
                            icon: const Icon(
                              Icons.construction_outlined,
                              size: 18,
                            ),
                            label: const Text('Восстановить'),
                          ),
                        if (onOpenEconomy != null)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              onOpenEconomy!();
                            },
                            icon: const Icon(
                              Icons.account_balance_outlined,
                              size: 18,
                            ),
                            label: const Text('Экономика страны'),
                          ),
                      ],
                    ),
                  ] else
                    Text(
                      'Регион контролируется другой страной. '
                      'Действия доступны через дипломатию или в войне.',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  if (localNews.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const UiSectionTitle('Последние события'),
                    const SizedBox(height: 6),
                    for (final item in localNews)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'День ${item.day + 1}: ${item.title}',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.72),
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
