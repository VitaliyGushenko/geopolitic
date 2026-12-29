import 'package:material_ui/material_ui.dart';

import '../common/app_colors.dart';

/// Короткий справочник терминов игры.
Future<void> showGlossaryDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _GlossaryDialog(),
  );
}

class _GlossaryEntry {
  const _GlossaryEntry(this.term, this.definition);

  final String term;
  final String definition;
}

const List<_GlossaryEntry> _entries = [
  _GlossaryEntry(
    'Влияние',
    'Очки дипломатии: +3 в день, максимум 12. Тратятся на отношения, '
        'договоры, помощь, санкции и разведку. Улучшение отношений и помощь '
        'дополнительно стоят денег из казны.',
  ),
  _GlossaryEntry(
    'Легитимность',
    'Насколько власть считается законной. Влияет на доходы, стабильность '
        'и поддержку элит.',
  ),
  _GlossaryEntry(
    'Элиты',
    'Армия, бизнес, общество и регионы. Их поддержка влияет на кризисы, '
        'перевороты и выборы.',
  ),
  _GlossaryEntry(
    'Коррупция',
    'Снижает доходы и рост. Растёт от плохих решений и слабых институтов.',
  ),
  _GlossaryEntry(
    'Реваншизм',
    'Желание вернуть потерянное. Повышает агрессию страны и поддерживает '
        'войны за территории.',
  ),
  _GlossaryEntry(
    'Стабильность',
    'Общий запас прочности государства. Низкая стабильность ведёт к '
        'кризисам, восстаниям и поражению.',
  ),
  _GlossaryEntry(
    'Инфраструктура',
    'Дороги, порты, связь и энергетика. Даёт долгосрочный рост и развитие '
        'регионов.',
  ),
  _GlossaryEntry(
    'Технологии',
    'Уровень науки и производства. Усиливает экономику, армию и разведку.',
  ),
  _GlossaryEntry(
    'Долг',
    'Заимствования государства. Проценты платятся каждый день, а высокий '
        'долг давит на рост и стабильность.',
  ),
  _GlossaryEntry(
    'Дефицит',
    'Расходы больше доходов. Сначала тратится казна, затем растёт долг.',
  ),
  _GlossaryEntry(
    'Санкции',
    'Экономическое давление одной страны на другую. Бьют по доходам, '
        'торговле и отношениям обеих сторон.',
  ),
  _GlossaryEntry(
    'Эмбарго',
    'Запрет на экспорт ресурса. Может ударить по снабжению цели, но рвёт '
        'торговлю.',
  ),
  _GlossaryEntry(
    'Экспорт ресурсов',
    'Страны с энергией, продовольствием, металлами или технологиями получают '
        'ежедневный доход. Спрос, партнёры, войны, эмбарго, санкции и блокада '
        'меняют сумму.',
  ),
  _GlossaryEntry(
    'Договор',
    'Соглашение на срок: торговля, пакт о ненападении, экономический или '
        'военный союз.',
  ),
  _GlossaryEntry(
    'Военный союз',
    'Обязательство защищать союзника. Может втянуть в войну и требует '
        'голосований по общим решениям.',
  ),
  _GlossaryEntry(
    'Коалиция',
    'Группа стран против общего противника. Может вводить санкции или '
        'переходить к войне.',
  ),
  _GlossaryEntry(
    'Институт',
    'Международный блок вроде НАТО, ЕС или ОПЕК. Даёт правила, голоса и '
        'коллективные решения.',
  ),
  _GlossaryEntry(
    'Разведка',
    'Скрытые данные о стране на 30 дней. Операции стоят денег и могут '
        'раскрыть исполнителя при провале.',
  ),
  _GlossaryEntry(
    'Контрразведка',
    'Защита от чужих операций. Растёт от расходов на разведку и технологий.',
  ),
  _GlossaryEntry(
    'Оккупация',
    'Регион занят чужой армией, но формально принадлежит владельцу. Даёт '
        'часть экономики, но повышает недовольство.',
  ),
  _GlossaryEntry(
    'Контроль региона',
    'Насколько прочно регион удерживается. Свежая оккупация слабая, пока '
        'в регионе нет гарнизона.',
  ),
  _GlossaryEntry(
    'Снабжение',
    'Доставка припасов и техники. Зависит от расстояния, портов, '
        'контроля территории и блокад.',
  ),
  _GlossaryEntry(
    'Мораль',
    'Готовность армии воевать. Падает от потерь, долгой войны и низкого '
        'снабжения.',
  ),
  _GlossaryEntry(
    'Военный счёт',
    'Баланс успехов и потерь на войне. Влияет на условия мира, репарации '
        'и аннексию.',
  ),
  _GlossaryEntry(
    'Фронт',
    'Группа регионов с общим приказом: наступать, держать, обороняться или '
        'отойти.',
  ),
  _GlossaryEntry(
    'Пленные',
    'Захваченные солдаты. Их можно обменять в войне, через карточку страны '
        'или включить в переговоры вместе с деньгами и другими условиями.',
  ),
  _GlossaryEntry(
    'Демилитаризация',
    'Требование сократить армию и наступательный потенциал. Один из '
        'возможных итогов войны.',
  ),
  _GlossaryEntry(
    'Репарации',
    'Выплата проигравшей стороной. Дают деньги победителю и ослабляют '
        'экономику проигравшего.',
  ),
  _GlossaryEntry(
    'Аннексия',
    'Передача региона победителю. Требует закрепления, стоит репутации и '
        'может вызвать коалицию.',
  ),
  _GlossaryEntry(
    'Сепаратизм',
    'Стремление региона отделиться. Растёт от недовольства, войны и '
        'слабой легитимности.',
  ),
  _GlossaryEntry(
    'Гражданская война',
    'Внутренний конфликт с повстанцами. Снижает доходы, стабильность и '
        'мешает внешней политике.',
  ),
  _GlossaryEntry(
    'Амбиция',
    'Цель партии на пять лет: выживание, региональный лидер, великая '
        'держава или торговая держава.',
  ),
  _GlossaryEntry(
    'Индекс влияния',
    'Место страны в мировом рейтинге: складывается из экономики, армии, '
        'технологий, союзов и стабильности; штрафуют оккупация, санкции, '
        'долг и войны. Не путать с очками влияния (+3 в день).',
  ),
  _GlossaryEntry(
    'Военный бюджет',
    'Доля ВВП на армию. Влияет на снабжение и мораль: выше 2% даёт бонус '
        'к снабжению до +12 и морали до +6, ниже — штраф. Не заменяет '
        'содержание армии и мобилизацию.',
  ),
  _GlossaryEntry(
    'Снабжение армии',
    'Боеспособность войск: зависит от расстояния, портов, контроля '
        'территории, блокады и военного бюджета. Не путать со снабжением '
        'ресурсами (энергия, продовольствие, металлы, технологии).',
  ),
  _GlossaryEntry(
    'Снабжение ресурсами',
    'Обеспеченность страны энергией, продовольствием, металлами и '
        'технологиями. Дефицит замедляет рост до −2 п.п. в год и ослабляет '
        'армию.',
  ),
  _GlossaryEntry(
    'Резервы',
    'Людские ресурсы для пополнения армии. Ручной призыв тратит резервы и '
        'казну; в мирное время армия автоматически растёт до 0.22% '
        'населения, на войне — до 2%.',
  ),
  _GlossaryEntry(
    'Мобилизация',
    'Частичный или всеобщий призыв. Даёт солдат сразу, но повышает расходы '
        'и снижает рост ВВП и стабильность. Отменяется кнопкой в штабе.',
  ),
  _GlossaryEntry(
    'Цель страны',
    'Выбранная амбиция партии: выживание, региональный лидер, великая или '
        'торговая держава. Определяет прогресс и финальную оценку.',
  ),
  _GlossaryEntry(
    'Цель войны',
    'Требования, которые страна выдвигает в конфликте: белый мир, '
        'репарации, аннексия занятых регионов, демилитаризация или смена '
        'режима. Чем выше военный счёт, тем больше доступно.',
  ),
  _GlossaryEntry(
    'Цепочка событий',
    'Несколько связанных событий с задержкой между этапами. Выбор на первом '
        'этапе влияет на следующие; активная цепочка видна во входящих.',
  ),
  _GlossaryEntry(
    'Факторы сделки',
    'Пункты, из которых складывается оценка предложения: регионы, деньги, '
        'пленные, договоры, санкции. Сумма сравнивается с порогом согласия '
        'страны; красные линии сразу отклоняют сделку.',
  ),
];

class _GlossaryDialog extends StatefulWidget {
  const _GlossaryDialog();

  @override
  State<_GlossaryDialog> createState() => _GlossaryDialogState();
}

class _GlossaryDialogState extends State<_GlossaryDialog> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  Widget _entryTile(_GlossaryEntry entry) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.term,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            entry.definition,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.72),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _entries
        : _entries
              .where(
                (entry) =>
                    entry.term.toLowerCase().contains(query) ||
                    entry.definition.toLowerCase().contains(query),
              )
              .toList(growable: false);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.menu_book_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          const Text('Глоссарий'),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search),
                hintText: 'Найти термин',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: filtered.isEmpty
                  ? const Center(child: Text('Термин не найден'))
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var index = 0;
                            index < filtered.length;
                            index++
                          ) ...[
                            _entryTile(filtered[index]),
                            if (index != filtered.length - 1)
                              const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Понятно'),
        ),
      ],
    );
  }
}
