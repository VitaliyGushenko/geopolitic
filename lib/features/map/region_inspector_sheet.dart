import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';
import '../common/format.dart';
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
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: AppColors.surface,
    barrierColor: Colors.black.withValues(alpha: 0.25),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _RegionInspectorSheet(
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
      heightFactor: 0.82,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final state = controller.state;
              final region = state.regions[regionId];
              final meta = data.regionsById[regionId];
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
                              '${meta?.country ?? region.ownerId} · '
                              '${owner?.name ?? region.ownerId}',
                              style: TextStyle(
                                color: AppColors.text.withValues(alpha: 0.5),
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
                  Wrap(
                    spacing: 22,
                    runSpacing: 10,
                    children: [
                      _Metric(label: 'ВВП', value: formatMoney(region.gdp)),
                      _Metric(
                        label: 'Население',
                        value:
                            '${formatNumber(region.population, digits: 1)} млн',
                      ),
                      _Metric(
                        label: 'Развитие',
                        value: region.development.toStringAsFixed(0),
                      ),
                      _Metric(
                        label: 'Недовольство',
                        value: intelKnown
                            ? '${region.unrest.toStringAsFixed(0)}%'
                            : 'скрыто',
                        danger: intelKnown && region.unrest > 60,
                      ),
                      _Metric(
                        label: 'Укрепления',
                        value: intelKnown
                            ? region.fortification.toStringAsFixed(0)
                            : 'скрыто',
                      ),
                      _Metric(
                        label: 'Разрушения',
                        value: '${region.destruction.toStringAsFixed(0)}%',
                        danger: region.destruction > 50,
                      ),
                      _Metric(
                        label: 'Беженцы',
                        value:
                            '${formatNumber(region.refugees, digits: 2)} млн',
                        danger: region.refugees > region.population * 0.1,
                      ),
                      _Metric(
                        label: 'Сепаратизм',
                        value: intelKnown
                            ? '${region.separatism.toStringAsFixed(0)}%'
                            : 'скрыто',
                        danger: intelKnown && region.separatism > 60,
                      ),
                      _Metric(
                        label: 'Лояльность',
                        value: intelKnown
                            ? '${region.loyalty.toStringAsFixed(0)}%'
                            : 'скрыто',
                        danger: intelKnown && region.loyalty < 35,
                      ),
                      if (region.rebelControl)
                        _Metric(
                          label: 'Повстанцы',
                          value: '${region.rebelStrength.toStringAsFixed(0)}%',
                          danger: true,
                        ),
                      _Metric(
                        label: 'Гарнизон',
                        value: intelKnown
                            ? '${formatNumber(region.troops, digits: 1)} тыс.'
                            : region.troops <= 0
                            ? '≈0'
                            : '≈${(region.troops / 10).round() * 10} тыс.',
                      ),
                      _Metric(
                        label: 'Ресурс',
                        value: region.resource?.label ?? 'нет',
                        accent: region.resource != null,
                      ),
                      _Metric(label: 'Рельеф', value: region.terrain.label),
                      if (region.cityName.isNotEmpty)
                        _Metric(
                          label: 'Город',
                          value: region.cityPopulation > 0
                              ? '${region.cityName} · ${formatNumber(region.cityPopulation / 1000000, digits: 2)} млн'
                              : region.cityName,
                          accent: true,
                        ),
                      if (region.isCapital)
                        const _Metric(
                          label: 'Столица',
                          value: 'да',
                          accent: true,
                        ),
                      if (region.isPort)
                        const _Metric(
                          label: 'Морской порт',
                          value: 'да',
                          accent: true,
                        ),
                      if (region.isCoastal)
                        const _Metric(label: 'Берег', value: 'да'),
                      _Metric(
                        label: 'Контроль',
                        value: controllerCountry?.name ?? region.controllerId,
                        danger: !isPlayer && region.isOccupied,
                      ),
                      if (region.isOccupied)
                        _Metric(
                          label: 'Закрепление',
                          value:
                              '${region.control.toStringAsFixed(0)}%'
                              '${region.isConsolidated ? '' : ' · не закреплён'}',
                          danger: !region.isConsolidated,
                        ),
                    ],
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
                        color: AppColors.text.withValues(alpha: 0.5),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  if (localNews.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Последние события',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in localNews)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'День ${item.day + 1}: ${item.title}',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.6),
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

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.danger = false,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool danger;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? const Color(0xFFC0392B)
        : accent
        ? const Color(0xFF3D5AFE)
        : AppColors.text;
    return SizedBox(
      width: 130,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
