import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/country_flag.dart';

bool _noteDialogShowing = false;

/// Показывает входящее официальное письмо ИИ и возвращает текст ответа игрока.
Future<String?> showPendingNoteDialog(
  BuildContext context,
  GameController controller,
) async {
  if (_noteDialogShowing) return null;
  final note = controller.pendingNote;
  if (note == null) return null;

  _noteDialogShowing = true;
  try {
    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _NoteDialog(controller: controller, note: note),
    );
  } finally {
    _noteDialogShowing = false;
  }
}

class _NoteDialog extends StatelessWidget {
  const _NoteDialog({required this.controller, required this.note});

  final GameController controller;
  final sim.PendingNote note;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF211D18);
    const muted = Color(0xFF6B6257);
    const paper = Color(0xFFF3EBDD);
    final state = controller.state;
    final fromName =
        state.countries[note.fromCountryId]?.name ?? note.fromCountryId;
    final isTreaty = note.kind == sim.NoteKind.treatyOffer;
    final isAlliance = note.kind == sim.NoteKind.allianceOffer;
    final treatyType = sim.TreatyType.fromCode(note.treatyCode);
    final factors = isTreaty || isAlliance
        ? const <sim.DecisionFactor>[]
        : sim.troopWarningFactors(state, note);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 640),
        child: Container(
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                blurRadius: 30,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 20, 26, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CountryFlag(
                      countryId: note.fromCountryId,
                      width: 40,
                      height: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fromName,
                            style: const TextStyle(
                              color: ink,
                              fontFamily: 'serif',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${note.kind.label} · ${_formatDate(state.date)}'
                            '${controller.queuedNotes > 0 ? ' · ещё ${controller.queuedNotes} в очереди' : ''}',
                            style: const TextStyle(
                              color: muted,
                              fontFamily: 'serif',
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(height: 1.2, color: ink),
                const SizedBox(height: 16),
                Text(
                  'Уважаемый лидер ${state.player.name}!',
                  style: const TextStyle(
                    color: ink,
                    fontFamily: 'serif',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  note.text,
                  style: const TextStyle(
                    color: ink,
                    fontFamily: 'serif',
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isTreaty || isAlliance
                        ? const Color(0xFFE8EFE4)
                        : const Color(0xFFF4DFDA),
                    border: Border.all(
                      color: isTreaty || isAlliance
                          ? const Color(0xFF7DA58A)
                          : const Color(0xFFC58A7D),
                    ),
                  ),
                  child: Text(
                    isAlliance
                        ? 'Предложение: военный союз\n'
                              'Отношения: '
                              '${sim.relationBetween(state, state.playerCountryId, note.fromCountryId)}'
                        : isTreaty
                        ? 'Предложение: '
                              '${treatyType?.label ?? 'договор'}\n'
                              'Отношения: '
                              '${sim.relationBetween(state, state.playerCountryId, note.fromCountryId)}'
                              '${note.aidShare > 0 ? '\nУсловие: помощь ${(note.aidShare * 100).toStringAsFixed(2)} % ВВП' : ''}'
                              '${note.liftSanctions ? '\nУсловие: снять санкции' : ''}'
                        : 'Ваши войска у границы: '
                              '${note.troopsAtBorder.toStringAsFixed(1)} тыс. · '
                              'их силы: ${note.opposingTroops.toStringAsFixed(1)} тыс. · '
                              'напряжённость: ${note.level}/100',
                    style: const TextStyle(
                      color: ink,
                      fontFamily: 'serif',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isTreaty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Почему мы обеспокоены',
                    style: TextStyle(
                      color: ink,
                      fontFamily: 'serif',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final factor in factors)
                    if (factor.weight != 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 26,
                              child: Text(
                                '${factor.weight > 0 ? '+' : ''}${factor.weight}',
                                style: TextStyle(
                                  color: factor.weight > 0
                                      ? const Color(0xFF9B3B2E)
                                      : const Color(0xFF3D7A4B),
                                  fontFamily: 'serif',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                factor.label,
                                style: const TextStyle(
                                  color: ink,
                                  fontFamily: 'serif',
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
                const SizedBox(height: 12),
                Container(height: 0.8, color: muted.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: isAlliance
                          ? () => _answerAlliance(context, accept: false)
                          : isTreaty
                          ? () => _answerTreaty(context, accept: false)
                          : () => _answer(context, withdraw: false),
                      style: TextButton.styleFrom(foregroundColor: ink),
                      child: Text(
                        isAlliance || isTreaty
                            ? 'Отклонить'
                            : 'Оставить войска',
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isTreaty && note.aidShare > 0)
                      TextButton(
                        onPressed: () => _counter(context),
                        style: TextButton.styleFrom(foregroundColor: ink),
                        child: const Text('Торговаться'),
                      ),
                    if (isTreaty && note.aidShare > 0) const SizedBox(width: 8),
                    FilledButton(
                      onPressed: isAlliance
                          ? () => _answerAlliance(context, accept: true)
                          : isTreaty
                          ? () => _answerTreaty(context, accept: true)
                          : () => _answer(context, withdraw: true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF3D7A4B),
                        foregroundColor: Colors.white,
                      ),
                      child: Text(
                        isAlliance || isTreaty ? 'Принять' : 'Отвести войска',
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

  void _answer(BuildContext context, {required bool withdraw}) {
    final outcome = controller.respondToNote(withdraw: withdraw);
    Navigator.of(context).pop(outcome.message);
  }

  void _answerTreaty(BuildContext context, {required bool accept}) {
    final outcome = accept
        ? controller.acceptTreatyOffer()
        : controller.declineTreatyOffer();
    Navigator.of(context).pop(outcome.message);
  }

  void _answerAlliance(BuildContext context, {required bool accept}) {
    final outcome = accept
        ? controller.acceptAllianceOffer()
        : controller.declineAllianceOffer();
    Navigator.of(context).pop(outcome.message);
  }

  void _counter(BuildContext context) {
    final outcome = controller.counterTreatyOffer();
    Navigator.of(context).pop(outcome.message);
  }
}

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
