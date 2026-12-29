import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/format.dart';
import '../common/ui_kit.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showResourcesDialog(
  BuildContext context,
  GameController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) => _ResourcesDialog(controller: controller),
  );
}

class _ResourcesDialog extends StatelessWidget {
  const _ResourcesDialog({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final playerId = controller.state.playerCountryId;
        final security = controller.resourceSecurityOf(playerId);
        final blockade = controller.blockadeAgainst(playerId);
        final myEmbargoes = controller.myEmbargoes;
        final against = sim.activeEmbargoesAgainst(controller.state, playerId);

        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: Color(0xFF3D5AFE)),
              SizedBox(width: 10),
              Text('Ресурсы и снабжение'),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SupplyHeader(security: security),
                  if (blockade != null) ...[
                    const SizedBox(height: 10),
                    _WarningCard(
                      icon: Icons.directions_boat_filled_outlined,
                      title: 'Морская блокада',
                      body:
                          '${controller.state.countries[blockade.enemyId]?.name ?? blockade.enemyId} '
                          'блокирует морские поставки: снабжение −'
                          '${blockade.supplyLossPercent}%.',
                    ),
                  ],
                  const SizedBox(height: 10),
                  _ExportCard(controller: controller),
                  const SizedBox(height: 14),
                  for (final kind in sim.ResourceKind.values) ...[
                    _ResourceCard(controller: controller, kind: kind),
                    const SizedBox(height: 10),
                  ],
                  if (myEmbargoes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    const _SectionTitle('Ваши эмбарго'),
                    const SizedBox(height: 6),
                    for (final embargo in myEmbargoes)
                      _EmbargoRow(
                        controller: controller,
                        title:
                            'Против ${controller.state.countries[embargo.targetId]?.name ?? embargo.targetId}',
                        embargo: embargo,
                      ),
                  ],
                  if (against.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const _SectionTitle('Эмбарго против вас'),
                    const SizedBox(height: 6),
                    for (final embargo in against)
                      _EmbargoRow(
                        controller: controller,
                        title:
                            'От ${controller.state.countries[embargo.senderId]?.name ?? embargo.senderId}',
                        embargo: embargo,
                        danger: true,
                      ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'Экспортёры закрывают потребность сами. Импортёры получают '
                    'ресурсы с мирового рынка и от торговых партнёров. '
                    'Санкции, эмбарго и блокада снижают снабжение и годовой рост ВВП.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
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

class _SupplyHeader extends StatelessWidget {
  const _SupplyHeader({required this.security});

  final double security;

  @override
  Widget build(BuildContext context) {
    final percent = (security * 100).round();
    final color = security >= 0.8
        ? const Color(0xFF1E8E5A)
        : security >= 0.55
        ? const Color(0xFFB26A00)
        : const Color(0xFFC0392B);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.local_shipping_outlined, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Общее снабжение: $percent%',
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sim.resourceSupplyLabel(security),
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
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
}

class _ExportCard extends StatelessWidget {
  const _ExportCard({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final breakdown = controller.resourceExportOf(
      controller.state.playerCountryId,
    );
    final total = breakdown.total;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E8E5A).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF1E8E5A).withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.sell_outlined,
                color: Color(0xFF1E8E5A),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Экспорт ресурсов',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '+${formatMoney(total)}/день',
                style: const TextStyle(
                  color: Color(0xFF1E8E5A),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (breakdown.streams.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Страна не экспортирует ресурсы: своих месторождений и '
                'отраслей пока нет.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            )
          else ...[
            const SizedBox(height: 6),
            for (final stream in breakdown.streams)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        stream.kind.label,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '+${formatMoney(stream.income)}',
                          style: const TextStyle(
                            color: Color(0xFF1E8E5A),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'спрос ${(stream.demand * 100).round()}% · '
                          'партнёров: ${stream.partners}',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.72),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Доход уже входит в бюджет страны. Войны, эмбарго, санкции '
                'и морская блокада уменьшают экспорт.',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({required this.controller, required this.kind});

  final GameController controller;
  final sim.ResourceKind kind;

  @override
  Widget build(BuildContext context) {
    final playerId = controller.state.playerCountryId;
    final supply = controller.resourceSupplyOf(playerId, kind);
    final exports = controller.exportResources.contains(kind);
    final sources = controller.resourceSourcesOf(playerId, kind);
    final color = supply >= 0.8
        ? const Color(0xFF1E8E5A)
        : supply >= 0.55
        ? const Color(0xFFB26A00)
        : const Color(0xFFC0392B);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  kind.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                exports ? 'экспорт' : '${(supply * 100).round()}%',
                style: TextStyle(
                  color: exports ? const Color(0xFF1E8E5A) : color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: supply,
              minHeight: 5,
              backgroundColor: AppColors.text.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            exports
                ? 'Собственное производство покрывает потребность полностью.'
                : '${sim.resourceSupplyLabel(supply)}; '
                      '${sources.length} источник(ов).',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 11,
              height: 1.3,
            ),
          ),
          if (!exports && sources.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final source in sources)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.text.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${source.label} ${(source.share * 100).round()}%',
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.65),
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmbargoRow extends StatelessWidget {
  const _EmbargoRow({
    required this.controller,
    required this.title,
    required this.embargo,
    this.danger = false,
  });

  final GameController controller;
  final String title;
  final sim.Embargo embargo;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final resources = embargo.resources
        .map((kind) => kind.label.toLowerCase())
        .join(', ');
    final days = (embargo.expiresDay - controller.state.day).clamp(0, 180);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            Icons.block,
            size: 16,
            color: danger ? const Color(0xFFC0392B) : const Color(0xFFB26A00),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$title · $resources · ещё $days дн.',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.65),
                fontSize: 11,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x22FF9A9A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x55FF9A9A)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFC0392B), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFFC0392B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.6),
                    fontSize: 11,
                    height: 1.3,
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => UiSectionTitle(text);
}
