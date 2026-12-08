import 'models.dart';

/// Сколько писем может ждать ответа одновременно.
const int maxPendingNotes = 3;

int _notePriority(NoteKind kind) {
  return switch (kind) {
    NoteKind.troopWarning => 3,
    NoteKind.allianceOffer => 2,
    NoteKind.treatyOffer => 1,
  };
}

/// Ставит письмо в очередь, не теряя уже ожидающие ответа.
///
/// Активное письмо остаётся первым, но более важное письмо (например,
/// предупреждение о войсках) может его потеснить. Остальные ждут в очереди:
/// одно письмо больше не блокирует дипломатию на месяцы.
WorldState enqueueNote(WorldState state, PendingNote note) {
  final current = state.pendingNote;
  if (current == null) {
    return state.copyWith(pendingNote: note);
  }
  if (current.id == note.id ||
      state.noteQueue.any((queued) => queued.id == note.id)) {
    return state;
  }

  if (_notePriority(note.kind) > _notePriority(current.kind)) {
    final queue = [current, ...state.noteQueue].take(maxPendingNotes).toList();
    return state.copyWith(pendingNote: note, noteQueue: queue);
  }

  final queue = [...state.noteQueue, note]
    ..sort((a, b) {
      final byPriority = _notePriority(b.kind).compareTo(_notePriority(a.kind));
      if (byPriority != 0) return byPriority;
      return b.day.compareTo(a.day);
    });
  return state.copyWith(
    noteQueue: queue.take(maxPendingNotes).toList(growable: false),
  );
}
