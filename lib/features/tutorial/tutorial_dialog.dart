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
    title: '1. Карта',
    text:
        'Карта — основной экран. Своя страна выделена жёлтым. '
        'Нажми на неё, чтобы открыть экономику. Чужая страна открывает '
        'карточку дипломатии, разведки и войны.',
  ),
  _TutorialPage(
    icon: Icons.account_balance_outlined,
    title: '2. Экономика и день',
    text:
        'В экономике меняй налоги и расходы: армия, социалка, разведка, '
        'инфраструктура. Кнопка «День» завершает ход. Следи за казной, '
        'долгом и стабильностью.',
  ),
  _TutorialPage(
    icon: Icons.handshake_outlined,
    title: '3. Дипломатия',
    text:
        'В карточке чужой страны улучшай отношения, отправляй помощь, '
        'предлагай торговые соглашения, пакты и союзы. Действия стоят '
        'очки влияния, которые восстанавливаются каждый день.',
  ),
  _TutorialPage(
    icon: Icons.radar,
    title: '4. Разведка',
    text:
        'Разведка раскрывает экономику и армию на 30 дней. Кража технологий '
        'усиливает тебя, саботаж и дестабилизация ослабляют цель. Провал '
        'раскрывает исполнителя и бьёт по отношениям.',
  ),
  _TutorialPage(
    icon: Icons.military_tech_outlined,
    title: '5. Война',
    text:
        'Включи режим «Война» на карте. Выбери свою область с гарнизоном, '
        'затем цель. Появится стрелка, шансы и потери — атака начнётся '
        'только после подтверждения. Войска можно перебрасывать между '
        'своими областями.',
  ),
  _TutorialPage(
    icon: Icons.emoji_events_outlined,
    title: '6. Цель',
    text:
        'Партия длится пять лет. Развивай экономику, заключай союзы, '
        'воюй за регионы и повышай влияние. Сохраняйся вручную и следи '
        'за обновлениями — игра обновляется изнутри.',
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
