import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';

/// Чек-лист первой недели. Шаги отмечаются автоматически, когда игрок
/// реально выполняет действие, а не просто открывает экран.
Future<void> showOnboardingChecklist(
  BuildContext context,
  GameController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => _OnboardingChecklistDialog(controller: controller),
  );
}

class _OnboardingStepView {
  const _OnboardingStepView({
    required this.id,
    required this.title,
    required this.body,
  });

  final String id;
  final String title;
  final String body;
}

const List<_OnboardingStepView> _steps = [
  _OnboardingStepView(
    id: 'onboarding-budget',
    title: 'Изменить одну статью бюджета',
    body: 'Налоги, армия, социалка, наука или инфраструктура.',
  ),
  _OnboardingStepView(
    id: 'onboarding-diplomacy',
    title: 'Улучшить отношения или предложить договор',
    body:
        'Открой соседа на карте или дипломатический стол. '
        'Улучшение отношений тратит 1 влияние и деньги из казны.',
  ),
  _OnboardingStepView(
    id: 'onboarding-trade',
    title: 'Заключить договор или сделку',
    body:
        'Торговый договор, пакт или переговоры дают доход и союзников. '
        'Следи за факторами сделки перед отправкой.',
  ),
  _OnboardingStepView(
    id: 'onboarding-army',
    title: 'Перебросить гарнизон или сформировать фронт',
    body: 'Выбери свой регион на карте и отдай приказ войскам.',
  ),
  _OnboardingStepView(
    id: 'onboarding-inbox',
    title: 'Ответить на письмо или событие',
    body: 'Решения ждут во входящих и в событиях дня.',
  ),
  _OnboardingStepView(
    id: 'onboarding-reforms',
    title: 'Провести политическое действие',
    body:
        'Реформа, чистка или диалог в разделе «Политика» меняют '
        'легитимность, элиты и стабильность.',
  ),
  _OnboardingStepView(
    id: 'onboarding-day',
    title: 'Завершить день и прочитать итоги',
    body: 'Кнопка «День» запускает экономику, ИИ и новости.',
  ),
];

class _OnboardingChecklistDialog extends StatelessWidget {
  const _OnboardingChecklistDialog({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final done = controller.onboardingCompletedCount;
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.checklist_rtl, color: AppColors.primary),
              const SizedBox(width: 10),
              const Expanded(child: Text('Чек-лист первой недели')),
              Text(
                '$done/${_steps.length}',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: done / _steps.length,
                      minHeight: 7,
                      backgroundColor: AppColors.border,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final step in _steps)
                    _StepTile(
                      step: step,
                      done: controller.hasOnboardingStep(step.id),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Шаги отмечаются автоматически. Чек-лист не ограничивает '
                    'игру: его можно проходить в любом порядке.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(done >= _steps.length ? 'Готово' : 'Понятно'),
            ),
          ],
        );
      },
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.done});

  final _OnboardingStepView step;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done
                ? AppColors.positive
                : AppColors.text.withValues(alpha: 0.72),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: done
                        ? AppColors.text.withValues(alpha: 0.72)
                        : AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  step.body,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
                    fontSize: 12,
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
