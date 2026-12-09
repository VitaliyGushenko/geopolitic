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
    title: '4. Война и фронты',
    text:
        'Раздел «Война» ведёт в штаб: фронты, приказы, снабжение, мораль, '
        'союзники и хроника. Вкладка «Переговоры» — это мир, репарации, '
        'обмен регионами и пленные. Атака начинается с фронта, а не с одной '
        'кнопки.',
  ),
  _TutorialPage(
    icon: Icons.inbox_outlined,
    title: '5. Входящие и решения',
    text:
        'Письма, события, кризисы, выборы и мирные предложения ждут во '
        'входящих. Советник на карте подсказывает следующий шаг, а чек-лист '
        'первой недели помогает освоиться.',
  ),
  _TutorialPage(
    icon: Icons.emoji_events_outlined,
    title: '6. Цель и финал',
    text:
        'Партия длится пять лет. Выбранная амбиция задаёт смысл: выживание, '
        'региональный лидер, великая держава или торговая держава. Следи '
        'за прогрессом, союзами и местом в мире, а затем подведи итоги.',
  ),
];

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
          Icon(page.icon, color: const Color(0xFF3D5AFE)),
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
                          ? const Color(0xFF6C8CFF)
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
