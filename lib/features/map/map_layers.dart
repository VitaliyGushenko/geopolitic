import 'package:material_ui/material_ui.dart';

/// Режимы раскраски карты.
enum MapLayer {
  political(
    'Политическая',
    Icons.public,
    'Цвета стран условны и нужны только для различения соседей.',
  ),
  relations(
    'Отношения',
    Icons.handshake_outlined,
    'Зелёный — дружелюбные, жёлтый — нейтральные, красный — враждебные.',
  ),
  alliances(
    'Союзы',
    Icons.diversity_3,
    'Зелёный — ваш военный союз, бирюзовый — торговый, синий — другой блок.',
  ),
  wars(
    'Войны',
    Icons.local_fire_department_outlined,
    'Красный — нападающая сторона, синий — обороняющаяся.',
  ),
  tension(
    'Напряжённость',
    Icons.flash_on_outlined,
    'Сосредоточение войск у границ и подготовка к войне.',
  ),
  unrest(
    'Недовольство',
    Icons.warning_amber_outlined,
    'Зелёный — спокойно, жёлтый — напряжение, красный — высокое недовольство.',
  ),
  control(
    'Контроль',
    Icons.shield_outlined,
    'Зелёный — регион закреплён, жёлтый — контроль слабый, красный — на грани восстания.',
  ),
  intentions(
    'Намерения',
    Icons.visibility_outlined,
    'Публичные курсы стран: наблюдение, требования, ультиматумы и военное давление.',
  ),
  damage(
    'Разрушения',
    Icons.construction_outlined,
    'Красный — сильные разрушения и беженцы после войны.',
  ),
  economy(
    'Экономика',
    Icons.trending_up,
    'Цвет показывает ВВП на душу населения: от низкого к высокому.',
  );

  const MapLayer(this.label, this.icon, this.description);

  final String label;
  final IconData icon;
  final String description;
}

class MapLegendItem {
  const MapLegendItem(this.color, this.label);

  final Color color;
  final String label;
}

const Color mapPlayerColor = Color(0xFFF2B705);
const Color mapNeutralColor = Color(0xFFB0BEC5);
const Color mapPositiveColor = Color(0xFF66BB6A);
const Color mapWarmColor = Color(0xFFFFD166);
const Color mapNegativeColor = Color(0xFFEF5350);
const Color mapAllyColor = Color(0xFF66BB6A);
const Color mapTradeColor = Color(0xFF4DB6AC);
const Color mapBlocColor = Color(0xFF64B5F6);
const Color mapAttackerColor = Color(0xFFEF5350);
const Color mapDefenderColor = Color(0xFF64B5F6);

List<MapLegendItem> mapLegendFor(MapLayer layer, {bool colorblind = false}) {
  final positive = colorblind ? const Color(0xFF4E79A7) : mapPositiveColor;
  final warm = colorblind ? const Color(0xFFEDC948) : mapWarmColor;
  final negative = colorblind ? const Color(0xFFF28E2B) : mapNegativeColor;
  final attacker = colorblind ? const Color(0xFFF28E2B) : mapAttackerColor;
  final defender = colorblind ? const Color(0xFF4E79A7) : mapDefenderColor;
  return switch (layer) {
    MapLayer.political => const [],
    MapLayer.relations => [
      MapLegendItem(positive, 'Дружелюбные'),
      MapLegendItem(warm, 'Нейтральные'),
      MapLegendItem(negative, 'Враждебные'),
      const MapLegendItem(mapPlayerColor, 'Вы'),
    ],
    MapLayer.alliances => [
      MapLegendItem(positive, 'Военный союз'),
      MapLegendItem(
        colorblind ? const Color(0xFF76B7B2) : mapTradeColor,
        'Торговый союз',
      ),
      MapLegendItem(
        colorblind ? const Color(0xFFB07AA1) : mapBlocColor,
        'Другой блок',
      ),
      const MapLegendItem(mapNeutralColor, 'Без союза'),
    ],
    MapLayer.wars => [
      MapLegendItem(attacker, 'Нападающий'),
      MapLegendItem(defender, 'Обороняющийся'),
      const MapLegendItem(mapNeutralColor, 'Вне войны'),
    ],
    MapLayer.tension => [
      MapLegendItem(positive, 'Спокойно'),
      MapLegendItem(warm, 'Сосредоточение'),
      MapLegendItem(negative, 'Угроза войны'),
    ],
    MapLayer.unrest => [
      MapLegendItem(positive, 'Спокойно'),
      MapLegendItem(warm, 'Напряжение'),
      MapLegendItem(negative, 'Высокое'),
    ],
    MapLayer.control => [
      MapLegendItem(positive, 'Закреплён'),
      MapLegendItem(warm, 'Слабый контроль'),
      MapLegendItem(negative, 'На грани восстания'),
    ],
    MapLayer.intentions => [
      MapLegendItem(positive, 'Наблюдение'),
      MapLegendItem(warm, 'Требование'),
      MapLegendItem(negative, 'Ультиматум / давление'),
    ],
    MapLayer.damage => [
      MapLegendItem(positive, 'Целый регион'),
      MapLegendItem(warm, 'Разрушения'),
      MapLegendItem(negative, 'Тяжёлые разрушения'),
    ],
    MapLayer.economy => [
      MapLegendItem(negative, 'Низкий ВВП/чел.'),
      MapLegendItem(warm, 'Средний'),
      MapLegendItem(positive, 'Высокий'),
    ],
  };
}
