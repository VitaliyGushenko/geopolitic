import 'package:material_ui/material_ui.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

import '../../services/game/game_controller.dart';
import '../../services/game/save_repository.dart';
import '../../services/meta/meta_progress.dart';
import '../diplomacy/note_dialog.dart';
import '../endgame/game_end_dialog.dart';
import '../events/event_dialog.dart';
import '../news/newspaper_dialog.dart';
import '../tutorial/tutorial_dialog.dart';
import '../war/peace_dialog.dart';

/// Сохранение в фоне: большой мир не должен задерживать следующий диалог
/// или закрытие газеты. Состояние фиксируется на момент вызова.
void _backgroundSave(SaveRepository saves, GameController controller) {
  final snapshot = controller.state;
  saves
      .autosave(snapshot)
      .then((_) {
        if (identical(controller.state, snapshot)) controller.markSaved();
      })
      .catchError((_) {});
}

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
  VoidCallback? onReplayWorld,
  ValueChanged<String>? onOpenCountry,
  ValueChanged<String>? onOpenWar,
}) async {
  if (controller.state.gameEnd != null &&
      !controller.state.gameEndAcknowledged) {
    final repository = MetaProgressRepository();
    final before = await repository.load();
    final after = await repository.recordRun(controller.state);
    final unlockedNow = after.unlocked.difference(before.unlocked);
    final newAchievements = [
      for (final definition in achievementDefinitions)
        if (unlockedNow.contains(definition.id)) definition.title,
    ];
    sim.GameChallenge? nextChallenge;
    final completed = after.completedChallenges;
    for (final challenge in sim.GameChallenge.values) {
      if (challenge == sim.GameChallenge.none) continue;
      if (!completed.contains(challenge.label)) {
        nextChallenge = challenge;
        break;
      }
    }
    if (!context.mounted) return;
    final choice = await showGameEndDialog(
      context,
      controller,
      newAchievements: newAchievements,
      nextChallenge: nextChallenge?.label,
      allowReplay: onReplayWorld != null,
    );
    if (!context.mounted) return;
    controller.acknowledgeGameEnd();
    if (choice == GameEndChoice.replayWorld && onReplayWorld != null) {
      onReplayWorld();
      return;
    }
    _backgroundSave(saves, controller);
    if (choice == GameEndChoice.newGame) {
      if (!context.mounted) return;
      (onNewGame ?? () => Navigator.of(context).popUntil((r) => r.isFirst))();
      return;
    }
  }

  while (controller.state.pendingPeace != null) {
    if (!context.mounted) return;
    await showPendingPeaceDialog(context, controller);
    if (!context.mounted) return;
    _backgroundSave(saves, controller);
  }

  if (controller.state.pendingNote != null) {
    if (!context.mounted) return;
    final message = await showPendingNoteDialog(context, controller);
    if (!context.mounted) return;
    _backgroundSave(saves, controller);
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
    _backgroundSave(saves, controller);
  }

  if (controller.newspaperIssue != null) {
    if (!context.mounted) return;
    await showNewspaperDialog(
      context,
      controller,
      onOpenCountry: onOpenCountry,
      onOpenWar: onOpenWar,
    );
    if (!context.mounted) return;
    // Чтение газеты не меняет мир: не сохраняем весь мир из-за флага.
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
