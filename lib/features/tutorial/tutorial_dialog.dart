import 'package:material_ui/material_ui.dart';
import 'package:geopolitica/features/common/app_colors.dart';

class TutorialDialog extends StatefulWidget {
  const TutorialDialog({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  State<TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialPage {
  const _TutorialPage({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;
}

const List<_TutorialPage> _pages = [
  _TutorialPage(
    icon: Icons.public,
    title: '1. Карта и шапка',
    text:
        'Карта — основной экран. В шапке видны казна, стабильность и влияние, '
        'а сохранение, слои, хроника и настройки собраны в меню «Ещё». '
        'Своя страна выделена, чужая открывает карточку дипломатии.',
  ),
  _TutorialPage(
    icon: Icons.flag_outlined,
    title: '2. Страна и бюджет',
    text:
        'Раздел «Страна» — это сводка, бюджет, отрасли, политика и ресурсы. '
        'Меняй налоги и расходы и смотри на прогноз: доход, расход, баланс, '
        'долг и рост. Кнопка «День» завершает ход.',
  ),
  _TutorialPage(
    icon: Icons.handshake_outlined,
    title: '3. Дипломатия и разведка',
    text:
        'Дипломатический стол показывает отношения, договоры и «чего хочет '
        'страна». Действия стоят влияние: +3 в день, максимум 12. Разведка '
        'открывается из того же раздела и живёт 30 дней.',
  ),
  _TutorialPage(
    icon: Icons.military_tech_outlined,
    title: '4. Война, фронты и снабжение',
    text:
        'Раздел «Война» ведёт в штаб: фронты, приказы, снабжение, мораль, '
        'союзники и хроника. Снабжение зависит от расстояния, портов, '
        'контроля регионов, блокады и военного бюджета. На один бой в день '
        'с каждой стороны, а действия штаба показываются видимыми плитками.',
  ),
  _TutorialPage(
    icon: Icons.handshake_outlined,
    title: '5. Переговоры и пленные',
    text:
        'Мир и сделки открываются в переговорах: регионы, деньги, пленные, '
        'санкции и третьи страны. Решение ИИ детерминированное — смотри '
        'факторы и порог согласия, а не «шанс». Пленные дороги в содержании, '
        'их можно освободить, выкупить или обменять, а после мира они '
        'возвращаются автоматически.',
  ),
  _TutorialPage(
    icon: Icons.inventory_2_outlined,
    title: '6. Ресурсы и снабжение',
    text:
        'Энергия, продовольствие, металлы и технологии привязаны к регионам. '
        'Экспорт приносит доход, импорт закрывает дефицит. Оккупация '
        'ресурсного региона передаёт производство оккупанту, а блокада и '
        'эмбарго режут поставки. Дефицит замедляет рост до −2 п.п. в год.',
  ),
  _TutorialPage(
    icon: Icons.inbox_outlined,
    title: '7. Входящие, выборы и кризисы',
    text:
        'Письма, события, кризисы, выборы и мирные предложения ждут во '
        'входящих. Партии и фракции влияют на курс, выборы могут сменить '
        'лидера и его черту, а советник на карте подсказывает следующий шаг '
        'и не повторяет закрытые советы.',
  ),
  _TutorialPage(
    icon: Icons.emoji_events_outlined,
    title: '8. Цель и финал',
    text:
        'Длина партии выбирается при старте: 1, 5 или 10 лет. Выбранная '
        'амбиция задаёт смысл: выживание, региональный лидер, великая '
        'держава или торговая держава. Следи за прогрессом, союзами и '
        'местом в мире, а затем подведи итоги.',
  ),
];

/// Мини-курс по сложной системе: короткая карточка при первом открытии
/// или из справки, чтобы не перегружать общий туториал.
enum MiniCourseTopic {
  war('Война и фронты'),
  negotiations('Переговоры и сделки'),
  pows('Пленные'),
  resources('Ресурсы и снабжение'),
  elections('Выборы и партии');

  const MiniCourseTopic(this.title);

  final String title;

  List<String> get steps => switch (this) {
    MiniCourseTopic.war => const [
      'Фронт — группа регионов с одним приказом. Атака начинается с фронта.',
      'Один бой в день; снабжение зависит от расстояния, портов, блокады и военного бюджета.',
      'Мораль и снабжение важнее одной цифры армии. Отступить можно приказом фронта.',
    ],
    MiniCourseTopic.negotiations => const [
      'Сделка оценивается детерминированно: сумма факторов против порога страны.',
      'Красная линия сразу отклоняет сделку; союзы оформляются в разделе «Союзы».',
      'Смотри сводку «Получаем / Отдаём» и слайдер денег — он ограничен вашей казной.',
    ],
    MiniCourseTopic.pows => const [
      'Пленные появляются после боёв и не входят в армию; содержание стоит денег.',
      'Их можно освободить, выкупить за деньги противника или обменять.',
      'После мира стороны автоматически возвращают всех пленных.',
    ],
    MiniCourseTopic.resources => const [
      'Ресурсы привязаны к регионам: потеря региона снижает производство, оккупант получает его долю.',
      'Экспорт даёт доход, импорт закрывает дефицит; дефицит замедляет рост до −2 п.п.',
      'Торговые договоры, союзы, блокада и эмбарго меняют поставки и доход.',
    ],
    MiniCourseTopic.elections => const [
      'Партии и коалиция влияют на стабильность и курс страны.',
      'Выборы раз в год у демократий; власть может смениться вместе с лидером и его чертой.',
      'Легитимность, элиты и экономика определяют шанс сохранить власть.',
    ],
  };
}

Future<void> showMiniCourse(
  BuildContext context,
  MiniCourseTopic topic,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.school_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text('Мини-курс: ${topic.title}')),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < topic.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${i + 1}. ${topic.steps[i]}',
                  style: const TextStyle(height: 1.4),
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Понятно'),
        ),
      ],
    ),
  );
}

class _TutorialDialogState extends State<TutorialDialog> {
  int _index = 0;

  void _finish() {
    widget.onFinish();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_index];
    final last = _index == _pages.length - 1;

    return AlertDialog(
      title: Row(
        children: [
          Icon(page.icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(page.title)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(page.text, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < _pages.length; i += 1)
                  Container(
                    width: i == _index ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: BoxDecoration(
                      color: i == _index
                          ? AppColors.primary
                          : AppColors.text.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _finish, child: const Text('Пропустить')),
        if (_index > 0)
          TextButton(
            onPressed: () => setState(() => _index -= 1),
            child: const Text('Назад'),
          ),
        FilledButton(
          onPressed: () {
            if (last) {
              _finish();
            } else {
              setState(() => _index += 1);
            }
          },
          child: Text(last ? 'Начать' : 'Далее'),
        ),
      ],
    );
  }
}
