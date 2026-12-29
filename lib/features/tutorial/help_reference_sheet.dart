import 'package:material_ui/material_ui.dart';

import '../../services/game/game_controller.dart';
import '../common/app_colors.dart';
import '../common/ui_kit.dart';
import 'glossary_dialog.dart';
import 'onboarding_checklist_dialog.dart';
import 'tutorial_dialog.dart';

/// Полноэкранный справочник «Как играть» с поиском по разделам.
Future<void> showHelpReference(
  BuildContext context, {
  GameController? controller,
}) {
  return showFullScreenPage<void>(
    context,
    (_) => HelpReferenceSheet(controller: controller),
  );
}

class _HelpSection {
  const _HelpSection({
    required this.icon,
    required this.title,
    required this.bullets,
  });

  final IconData icon;
  final String title;
  final List<String> bullets;
}

const List<_HelpSection> _sections = [
  _HelpSection(
    icon: Icons.play_circle_outline,
    title: 'С чего начать',
    bullets: [
      'Выбери страну на карте и нажми «Играть».',
      'Посмотри доходы, расходы и баланс в разделе «Страна».',
      'Открой соседа и улучши отношения или предложи торговый договор.',
      'Заверши день и прочитай итоги: экономика, события, решения ИИ.',
      'Следи за советником на карте и чек-листом первой недели.',
    ],
  ),
  _HelpSection(
    icon: Icons.tips_and_updates_outlined,
    title: 'Советник',
    bullets: [
      'Советник каждый день оценивает казну, бюджет, санкции, торговлю, стабильность, армию и политику.',
      'На карте показана самая срочная рекомендация, а кнопка со списком открывает все советы.',
      'Приоритеты: «Критично», «Внимание», «Совет» и «Всё хорошо».',
      'Кнопка действия ведёт в нужный раздел: бюджет, дипломатию, политику, войну или ресурсы.',
      'Если казна уменьшилась непонятно почему, советник предложит открыть бюджет и расшифровку экономики.',
    ],
  ),
  _HelpSection(
    icon: Icons.public,
    title: 'Карта и шапка',
    bullets: [
      'В шапке видны дата, казна, стабильность, влияние и прогресс цели.',
      'Меню «Ещё»: сохранение, слои карты, хроника, итоги, советник, настройки, помощь и код мира.',
      'Своя страна выделена, чужая открывает карточку дипломатии.',
      'Слои карты показывают отношения, союзы, войны, напряжённость и недовольство.',
      'Масштаб и кнопки «+ / −» помогают не потеряться в мире.',
    ],
  ),
  _HelpSection(
    icon: Icons.flag_outlined,
    title: 'Страна и бюджет',
    bullets: [
      'Сводка: ВВП, казна, долг, стабильность, легитимность, армия.',
      'Бюджет: налоги, армия, социалка, разведка, инфраструктура, наука.',
      'Каждый слайдер показывает маржинальный эффект до применения.',
      'Черновик бюджета позволяет сравнить варианты и применить один.',
      '«Расшифровка экономики» показывает налоги, торговлю, санкции и все списания после расчёта дня.',
      'Прогноз на 1/3/5 лет не учитывает случайные события и войны.',
    ],
  ),
  _HelpSection(
    icon: Icons.handshake_outlined,
    title: 'Дипломатия',
    bullets: [
      'Действия стоят влияние: +3 в день, максимум 12.',
      'Улучшение отношений и помощь дополнительно списывают деньги из казны.',
      'Осуждение стоит только влияние, но ухудшает отношения.',
      'Договоры: торговое соглашение, пакт о ненападении, '
          'торговый и военный союз.',
      'Торговый союз даёт доход, рост ВВП и снабжение ресурсами.',
      '«Чего хочет страна» показывает, что нужно для согласия.',
      'Конструктор сделки и мирная конференция собирают пакет условий.',
      'Пленных можно включить в переговоры и попросить за них деньги.',
      'Коалиции и институты могут голосовать за санкции.',
    ],
  ),
  _HelpSection(
    icon: Icons.radar,
    title: 'Разведка',
    bullets: [
      'Разведка раскрывает экономику и армию на 30 дней.',
      'Кража технологий усиливает вас, саботаж и дестабилизация ослабляют цель.',
      'Шанс зависит от бюджета разведки, технологий и контрразведки цели.',
      'Провал раскрывает исполнителя: отношения падают, союз может разорваться.',
      'Без разведки точные данные о чужой стране скрыты.',
    ],
  ),
  _HelpSection(
    icon: Icons.military_tech_outlined,
    title: 'Война',
    bullets: [
      'Раздел «Война» открывает штаб: фронты, переговоры, союзники, хроника.',
      'Перед войной выбери цель: регион, репарации, демилитаризация или смена режима.',
      'Наступление идёт с фронта: выбери регионы, приказ и долю армии.',
      'Снабжение и мораль важнее одного числа армии.',
      'Мир можно заключить в любой момент: белый мир, репарации, регионы, пленные.',
      'Пленных можно обменять и после войны — через карточку страны.',
      'Союзники могут вступить в войну, а военный совет — согласовать цель.',
    ],
  ),
  _HelpSection(
    icon: Icons.account_balance_outlined,
    title: 'Политика',
    bullets: [
      'Легитимность, элиты, коррупция и реваншизм влияют на страну.',
      'Фракции: армия, бизнес, общество и регионы.',
      'Выборы и кризисы приходят через инбокс и новости.',
      'Кризис можно решить реформами, силой или уступками.',
      'Гражданская война и сепаратизм снижают доходы и стабильность.',
    ],
  ),
  _HelpSection(
    icon: Icons.inventory_2_outlined,
    title: 'Ресурсы и снабжение',
    bullets: [
      'Ресурсы: энергия, продовольствие, металлы, технологии.',
      'Экспорт ресурсов приносит ежедневный доход в казну.',
      'Спрос, торговые партнёры, войны, эмбарго, санкции и блокада меняют экспортный доход.',
      'Зависимость от импорта и эмбарго влияют на рост и войну.',
      'Торговые договоры и союзники помогают закрыть дефицит.',
      'В войне снабжение зависит от расстояния, портов и контроля территории.',
      'Морская блокада и потеря порта реально ломают снабжение.',
    ],
  ),
  _HelpSection(
    icon: Icons.emoji_events_outlined,
    title: 'Цели и финал',
    bullets: [
      'После выбора страны выбирается национальная цель (амбиция): выживание, региональный лидер, великая держава или торговая держава.',
      'Длина партии выбирается при старте: 1, 5 или 10 лет; итоги можно подвести раньше.',
      'Индекс влияния складывается из экономики, армии, технологий, союзов и стабильности.',
      'Штрафы дают оккупация, санкции, долг и войны.',
      'После финала можно продолжить в sandbox или начать новую партию.',
    ],
  ),
];

Future<void> _showMiniCoursesPicker(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Мини-курсы'),
      children: [
        for (final topic in MiniCourseTopic.values)
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              showMiniCourse(context, topic);
            },
            child: Text(topic.title),
          ),
      ],
    ),
  );
}

class HelpReferenceSheet extends StatefulWidget {
  const HelpReferenceSheet({super.key, this.controller});

  final GameController? controller;

  @override
  State<HelpReferenceSheet> createState() => _HelpReferenceSheetState();
}

class _HelpReferenceSheetState extends State<HelpReferenceSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _sections
        : _sections
              .where(
                (section) =>
                    section.title.toLowerCase().contains(query) ||
                    section.bullets.any(
                      (line) => line.toLowerCase().contains(query),
                    ),
              )
              .toList(growable: false);
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  Icon(Icons.menu_book_outlined, color: AppColors.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Как играть',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Закрыть',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: TextField(
                controller: _search,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Найти раздел или действие',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => TutorialDialog(onFinish: () {}),
                    ),
                    icon: const Icon(Icons.school_outlined, size: 17),
                    label: const Text('Туториал'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.controller == null
                        ? null
                        : () => showOnboardingChecklist(
                            context,
                            widget.controller!,
                          ),
                    icon: const Icon(Icons.checklist_rtl, size: 17),
                    label: const Text('Чек-лист'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showGlossaryDialog(context),
                    icon: const Icon(Icons.menu_book_outlined, size: 17),
                    label: const Text('Глоссарий'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showMiniCoursesPicker(context),
                    icon: const Icon(Icons.school_outlined, size: 17),
                    label: const Text('Мини-курсы'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('Ничего не найдено'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var index = 0;
                            index < filtered.length;
                            index++
                          ) ...[
                            _SectionCard(section: filtered[index]),
                            if (index != filtered.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final _HelpSection section;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(section.icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                section.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final line in section.bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontSize: 12)),
                  Expanded(
                    child: Text(
                      line,
                      style: TextStyle(
                        color: AppColors.text.withValues(alpha: 0.72),
                        fontSize: 12,
                        height: 1.35,
                      ),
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
