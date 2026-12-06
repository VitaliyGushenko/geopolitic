import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../../services/game/save_repository.dart';
import '../diplomacy/note_dialog.dart';
import '../endgame/game_end_dialog.dart';
import '../events/event_dialog.dart';
import '../news/newspaper_dialog.dart';
import '../tutorial/tutorial_dialog.dart';
import '../war/peace_dialog.dart';

/// Единый поток оверлеев после хода.
///
/// Карта и экран экономики используют одну и ту же очередь, поэтому один и
/// тот же ход даёт одинаковый набор диалогов и не открывает их дважды.
Future<void> showGameOverlays(
  BuildContext context, {
  required GameController controller,
  required SaveRepository saves,
  bool tutorialPending = false,
  VoidCallback? onNewGame,
}) async {
  if (controller.state.gameEnd != null &&
      !controller.state.gameEndAcknowledged) {
    final newGame = await showGameEndDialog(context, controller);
    if (!context.mounted) return;
    controller.acknowledgeGameEnd();
    await saves.autosave(controller.state);
    controller.markSaved();
    if (newGame) {
      if (!context.mounted) return;
      (onNewGame ?? () => Navigator.of(context).popUntil((r) => r.isFirst))();
      return;
    }
  }

  while (controller.state.pendingPeace != null) {
    if (!context.mounted) return;
    await showPendingPeaceDialog(context, controller);
    if (!context.mounted) return;
    await saves.autosave(controller.state);
    controller.markSaved();
  }

  if (controller.state.pendingNote != null) {
    if (!context.mounted) return;
    final message = await showPendingNoteDialog(context, controller);
    if (!context.mounted) return;
    await saves.autosave(controller.state);
    controller.markSaved();
    if (message != null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  if (controller.state.pendingEvent != null) {
    if (!context.mounted) return;
    await showPendingEventDialog(context, controller);
    if (!context.mounted) return;
    await saves.autosave(controller.state);
    controller.markSaved();
  }

  if (controller.newspaperIssue != null) {
    if (!context.mounted) return;
    await showNewspaperDialog(context, controller);
    if (!context.mounted) return;
    await saves.autosave(controller.state);
    controller.markSaved();
  }

  if (tutorialPending && !controller.state.tutorialDone) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => TutorialDialog(
        onFinish: () {
          controller.completeTutorial();
          saves.autosave(controller.state);
          controller.markSaved();
        },
      ),
    );
  }
}
