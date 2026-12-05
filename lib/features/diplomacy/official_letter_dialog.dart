import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import '../common/country_flag.dart';

Future<void> showOfficialLetterDialog(
  BuildContext context, {
  required sim.WorldState state,
  required String fromCountryId,
  required String title,
  required String body,
  required sim.DiplomaticDecision decision,
  String acceptedLabel = 'Решение: предложение принято.',
  String rejectedLabel = 'Решение: предложение отклонено.',
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _OfficialLetterDialog(
      state: state,
      fromCountryId: fromCountryId,
      title: title,
      body: body,
      decision: decision,
      acceptedLabel: acceptedLabel,
      rejectedLabel: rejectedLabel,
    ),
  );
}

class _OfficialLetterDialog extends StatelessWidget {
  const _OfficialLetterDialog({
    required this.state,
    required this.fromCountryId,
    required this.title,
    required this.body,
    required this.decision,
    required this.acceptedLabel,
    required this.rejectedLabel,
  });

  final sim.WorldState state;
  final String fromCountryId;
  final String title;
  final String body;
  final sim.DiplomaticDecision decision;
  final String acceptedLabel;
  final String rejectedLabel;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF211D18);
    const muted = Color(0xFF6B6257);
    const paper = Color(0xFFF3EBDD);
    final fromName = state.countries[fromCountryId]?.name ?? fromCountryId;
    final playerName = state.player.name;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 620),
        child: Stack(
          children: [
            Container(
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
                padding: const EdgeInsets.fromLTRB(26, 20, 26, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CountryFlag(
                          countryId: fromCountryId,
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
                                style: TextStyle(
                                  color: ink,
                                  fontFamily: 'serif',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Официальный ответ · '
                                '${_formatDate(state.date)}',
                                style: TextStyle(
                                  color: muted,
                                  fontFamily: 'serif',
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(height: 1.2, color: ink),
                    const SizedBox(height: 16),
                    Text(
                      'Уважаемый лидер $playerName!',
                      style: TextStyle(
                        color: ink,
                        fontFamily: 'serif',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      body,
                      style: TextStyle(
                        color: ink,
                        fontFamily: 'serif',
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: decision.accepted
                            ? const Color(0xFFDFF0E2)
                            : const Color(0xFFF4DFDA),
                        border: Border.all(
                          color: decision.accepted
                              ? const Color(0xFF6FAF7C)
                              : const Color(0xFFC58A7D),
                        ),
                      ),
                      child: Text(
                        decision.accepted ? acceptedLabel : rejectedLabel,
                        style: TextStyle(
                          color: ink,
                          fontFamily: 'serif',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Почему принято такое решение',
                      style: TextStyle(
                        color: ink,
                        fontFamily: 'serif',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final factor in decision.factors)
                      if (factor.weight != 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '${factor.weight > 0 ? '+' : ''}'
                                  '${factor.weight}',
                                  style: TextStyle(
                                    color: factor.weight > 0
                                        ? const Color(0xFF3D7A4B)
                                        : const Color(0xFF9B3B2E),
                                    fontFamily: 'serif',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  factor.label,
                                  style: TextStyle(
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
                    const SizedBox(height: 6),
                    Text(
                      'Итоговый балл: ${decision.score}, необходимый порог: '
                      '${decision.threshold}.',
                      style: TextStyle(
                        color: muted,
                        fontFamily: 'serif',
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(height: 0.8, color: muted.withValues(alpha: 0.5)),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'С уважением,',
                            style: TextStyle(
                              color: ink,
                              fontFamily: 'serif',
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'правительство $fromName',
                            style: TextStyle(
                              color: ink,
                              fontFamily: 'serif',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: ink),
                tooltip: 'Закрыть',
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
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
