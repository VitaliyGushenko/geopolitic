import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/ui_kit.dart';
import '../endgame/game_end_dialog.dart';
import '../events/event_dialog.dart';
import '../diplomacy/note_dialog.dart';
import '../diplomacy/negotiation_sheet.dart';
import '../diplomacy/initiative_dialog.dart';
import '../news/newspaper_dialog.dart';
import '../tutorial/onboarding_checklist_dialog.dart';
import '../war/peace_dialog.dart';
import 'command_center.dart';
import 'politics_dialog.dart';
import 'war_room_sheet.dart';
import 'war_sheet.dart';

import 'package:geopolitica/features/common/app_colors.dart';

/// Единый инбокс: события, письма, мир, кризисы, выборы и войны.
///
/// Приоритеты показывают, что действительно требует решения, а что можно
/// прочитать позже. Модальные окна больше не появляются «штормом»: их можно
/// перечитать здесь в любой момент.
Future<void> showInboxSheet(
  BuildContext context, {
  required GameController controller,
  ValueChanged<GameSection>? onSection,
}) {
  return showFullScreenPage<void>(
    context,
    (context) => InboxSheet(controller: controller, onSection: onSection),
  );
}

class InboxSheet extends StatelessWidget {
  const InboxSheet({super.key, required this.controller, this.onSection});

  final GameController controller;
  final ValueChanged<GameSection>? onSection;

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
              final items = controller.inboxItems;
              return Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.text.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.inbox_outlined,
                          color: Color(0xFF3D5AFE),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Входящие',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${items.where((item) => item.requiresAction).length} '
                          'требуют решения',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.55),
                            fontSize: 12,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  if (controller.queuedNotes > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Ещё ${controller.queuedNotes} писем ждут ответа '
                          'после текущего.',
                          style: TextStyle(
                            color: AppColors.text.withValues(alpha: 0.55),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: items.isEmpty
                        ? const _InboxEmpty()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) => _InboxTile(
                              item: items[index],
                              onTap: () => _open(context, items[index]),
                            ),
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

  Future<void> _open(BuildContext context, InboxItem item) async {
    await _resolve(context, item);
    if (!context.mounted) return;
    _showNextStep(context);
  }

  void _showNextStep(BuildContext context) {
    final hint = controller.advisorHint;
    if (hint == null) return;
    final section = switch (hint.action) {
      AdvisorAction.budget ||
      AdvisorAction.politics ||
      AdvisorAction.resources ||
      AdvisorAction.finishGame => GameSection.country,
      AdvisorAction.diplomacy => GameSection.diplomacy,
      AdvisorAction.war => GameSection.war,
      AdvisorAction.inbox => null,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Дальше: ${hint.title}'),
          action: SnackBarAction(
            label: section == null ? 'Закрыть' : 'Открыть',
            onPressed: () {
              Navigator.of(context).pop();
              if (section != null) onSection?.call(section);
            },
          ),
        ),
      );
  }

  Future<void> _resolve(BuildContext context, InboxItem item) async {
    switch (item.kind) {
      case InboxKind.gameEnd:
        await showGameEndDialog(context, controller);
        return;
      case InboxKind.peace:
        await showPendingPeaceDialog(context, controller);
        return;
      case InboxKind.note:
        await showPendingNoteDialog(context, controller);
        return;
      case InboxKind.event:
        await showPendingEventDialog(context, controller);
        return;
      case InboxKind.newspaper:
        await showNewspaperDialog(context, controller);
        return;
      case InboxKind.crisis:
        await showPoliticsDialog(context, controller);
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.war:
        final warId = item.id.startsWith('war-')
            ? item.id.substring('war-'.length)
            : null;
        await showFullScreenPage<void>(
          context,
          (_) => WarRoomSheet(controller: controller, initialWarId: warId),
        );
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.alliance:
        await showFullScreenPage<void>(
          context,
          (_) => WarSheet(controller: controller, initialIndex: 2),
        );
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.negotiation:
        final sessionId = item.id.substring('negotiation-'.length);
        await showNegotiationSheet(
          context,
          controller: controller,
          sessionId: sessionId,
        );
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.initiative:
        final initiativeId = item.id.substring('initiative-'.length);
        await showInitiativeDialog(
          context,
          controller: controller,
          initiativeId: initiativeId,
        );
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.coalition:
        final coalitionId = item.id.substring('coalition-'.length);
        await showCoalitionDialog(
          context,
          controller: controller,
          coalitionId: coalitionId,
        );
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.election:
        await showPoliticsDialog(context, controller);
        if (context.mounted) Navigator.of(context).pop();
        return;
      case InboxKind.unrest:
      case InboxKind.economy:
        Navigator.of(context).pop();
        onSection?.call(GameSection.country);
        return;
      case InboxKind.onboarding:
        await showOnboardingChecklist(context, controller);
        return;
    }
  }
}

class _InboxTile extends StatelessWidget {
  const _InboxTile({required this.item, required this.onTap});

  final InboxItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (item.priority) {
      InboxPriority.critical => (const Color(0xFFC0392B), Icons.priority_high),
      InboxPriority.high => (const Color(0xFFB26A00), Icons.error_outline),
      InboxPriority.normal => (const Color(0xFF3D5AFE), Icons.info_outline),
      InboxPriority.low => (
        AppColors.text.withValues(alpha: 0.54),
        Icons.notes,
      ),
    };
    return Semantics(
      button: true,
      label:
          '${_priorityLabel(item.priority)}: ${item.title}. ${item.body}'
          '${item.actionLabel.isNotEmpty ? ' Действие: ${item.actionLabel}.' : ''}',
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_kindIcon(item.kind), color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (item.priority == InboxPriority.critical ||
                              item.priority == InboxPriority.high)
                            Icon(icon, color: color, size: 15),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.55),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.actionLabel.isNotEmpty)
                      FilledButton.tonal(
                        onPressed: onTap,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                        child: Text(
                          item.actionLabel,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _priorityLabel(InboxPriority priority) {
  return switch (priority) {
    InboxPriority.critical => 'Критично',
    InboxPriority.high => 'Важно',
    InboxPriority.normal => 'Обычное',
    InboxPriority.low => 'Низкий приоритет',
  };
}

class _InboxEmpty extends StatelessWidget {
  const _InboxEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.mark_email_read_outlined,
            size: 44,
            color: AppColors.text.withValues(alpha: 0.35),
          ),
          const SizedBox(height: 10),
          Text(
            'Входящие пусты. Мир спокоен — пока.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.5),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _kindIcon(InboxKind kind) {
  return switch (kind) {
    InboxKind.gameEnd => Icons.emoji_events_outlined,
    InboxKind.peace => Icons.handshake_outlined,
    InboxKind.note => Icons.mail_outline,
    InboxKind.event => Icons.bolt_outlined,
    InboxKind.newspaper => Icons.newspaper,
    InboxKind.crisis => Icons.warning_amber_outlined,
    InboxKind.election => Icons.how_to_vote_outlined,
    InboxKind.war => Icons.military_tech_outlined,
    InboxKind.alliance => Icons.diversity_3,
    InboxKind.negotiation => Icons.handshake_outlined,
    InboxKind.initiative => Icons.campaign_outlined,
    InboxKind.coalition => Icons.groups_3_outlined,
    InboxKind.unrest => Icons.groups_outlined,
    InboxKind.economy => Icons.account_balance_wallet_outlined,
    InboxKind.onboarding => Icons.school_outlined,
  };
}
