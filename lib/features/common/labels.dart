import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;

/// Человеческие подписи для кодов, которые приходят из симуляции.
///
/// Коды вроде `secureBorder`, `fortification` или `Europe` нужны для
/// сохранений и логики, но в интерфейсе они должны выглядеть по-русски.
String aiActionLabel(String action) {
  return switch (action) {
    'war' => 'война',
    'war_join' => 'вступление в войну',
    'peace' => 'мир',
    'ceasefire' => 'перемирие',
    'intel' => 'разведка',
    'treaty' => 'договор',
    'alliance' => 'союз',
    'event' => 'событие',
    'condemn' => 'осуждение',
    'embargo' => 'эмбарго',
    'sanction' => 'санкции',
    'crisis' => 'кризис',
    'fortification' => 'укрепления',
    'aid' => 'помощь',
    'economy' => 'экономика',
    'buildup' => 'наращивание сил',
    'diplomacy' => 'дипломатия',
    'institution' => 'институт',
    'ultimatum' => 'ультиматум',
    'coalition' => 'коалиция',
    'mediation' => 'посредничество',
    'retreat' => 'отступление',
    'politics' => 'политика',
    _ => action,
  };
}

String postureGoalLabel(String goal) {
  return sim.AiGoal.fromCode(goal)?.label ?? goal;
}

String continentLabel(String continent) {
  return switch (continent) {
    'Europe' => 'Европа',
    'Asia' => 'Азия',
    'Africa' => 'Африка',
    'North America' => 'Северная Америка',
    'South America' => 'Южная Америка',
    'Oceania' => 'Океания',
    'Antarctica' => 'Антарктида',
    _ => continent,
  };
}
