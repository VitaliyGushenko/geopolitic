# Геополитика

Мобильная геополитическая стратегия для Android: любая страна, регионы вместо неделимых государств, экономика, дипломатия, разведка и войны.

Сейчас готовы **M0, M1 и базовый M2**:

- карта мира из **2 089 регионов** и **249 стран** (199 суверенных в выборе страны);
- малые страны и страны с сотнями мелких единиц агрегированы до удобного для захвата уровня;
- соседние страны раскрашены в разные цвета (граф-колоринг);
- зум, панорамирование, выбор страны и региона, соседи и подсветка владельца;
- карта — основной игровой экран: тап по своей стране открывает экономику, по чужой — дипломатическую карточку;
- игровой цикл: выбор страны → экономика → «Следующий день»;
- налоги, расходы, ВВП, долг, стабильность и новости;
- базовые отношения со странами: улучшить/ухудшить; сохранение отношений в сейве;
- дипломатия ограничена очками влияния: 5 на старте, +3 в день, максимум 10;
- компактная кнопка «День» справа снизу;
- название `BLR` — «Беларусь»;
- сохранения: автосейв + 3 ручных слота;
- горизонтальная ориентация;
- обновление APK из самого приложения через GitHub Releases.

Дипломатия, разведка и войны — следующие этапы.

- Описание игры, механик и история разработки: [GAME.md](GAME.md)
- План разработки: [PLAN_v0.1.md](PLAN_v0.1.md)
- Релизы и APK: [GitHub Releases](https://github.com/VitaliyGushenko/geopolitic/releases)

## Карта

Данные: **Natural Earth 1:10m Admin-1** (public domain), 4 596 исходных объектов.
После упрощения и агрегации — 2 089 регионов, 249 стран, файл `assets/map/world.json` размером **3,78 МБ**.

Что делает пайплайн `tool/map/build_map.js`:

1. читает TopoJSON после mapshaper (simplify 10%, сохранение топологии);
2. проецирует координаты в Web Mercator и нормализует в 0..1;
3. разрывает кольца на ±180°, чтобы Аляска, Чукотка и Фиджи не рисовали полосу через весь мир;
4. агрегирует малые страны (площадь < 200 тыс. км²) в один регион;
5. группирует страны с более чем 100 мелкими единицами по полю `region` (Россия с 86 субъектами не группируется);
6. строит соседство через `topojson.neighbors`;
7. собирает объединённые контуры стран через `topojson.merge`;
8. раскрашивает страны жадным граф-колорингом, чтобы соседи не совпадали;
9. берёт русские названия из `name_ru` / `NAME_RU`, label-точки стран — из `LABEL_X/Y`.

Пересборка карты:

```bash
npm install mapshaper topojson-client
mapshaper ne_10m_admin_1_states_provinces.shp -simplify 10% keep-shapes -o format=topojson adm1.topojson
mapshaper ne_10m_admin_0_countries.shp -o format=geojson adm0.json
NODE_PATH=./node_modules node tool/map/build_map.js adm1.topojson adm0.json assets/map/world.json
```

Рендер: `CustomPainter` + `InteractiveViewer`. На низком зуме рисуются объединённые страны, на высоком — регионы; отсечение по viewport, подпись только у выбранного региона.

## Симуляция

Экономика и ход дня живут в `packages/sim` — чистом Dart-пакете без Flutter:

- доходы, расходы, дефицит, долг и проценты;
- рост ВВП, стабильность, инфраструктура и людские ресурсы;
- детерминированный RNG и версионируемые сохранения;
- headless-тест: 365 дней для мира без NaN и потери состояния.

```bash
cd packages/sim
dart pub get
dart test
```

## Стек

- Flutter 3.50.1 / Dart 3.14, Android 8.0+ (`minSdk 26`)
- Только горизонтальная ориентация (`sensorLandscape`)
- `material_ui`, `http`, `crypto`
- GitHub Releases как источник APK и `update.json`
- Подпись release-сборок постоянным ключом из GitHub Actions secrets

## Обновления из приложения

Механизм повторяет проверенный подход из `financial_planner/android-companion`:

1. При запуске приложение запрашивает релизы `game-v*` через GitHub API (не чаще раза в 6 часов).
2. Если API недоступен или упёрся в лимит — читает ленту `releases.atom`.
3. Сравнивает `versionCode`, показывает версию, размер и changelog.
4. Скачивает APK в `cacheDir/updates`, проверяет размер и SHA-256 из `update.json`.
5. Передаёт APK системному установщику через `ApkProvider`.
6. Android показывает одно системное подтверждение — это ограничение платформы.

Полностью «тихая» установка обычному приложению недоступна. Первая установка APK — вручную, все последующие — из приложения.

## Сборка

Нужны JDK 17 и Android SDK. Пример для Windows:

```powershell
$env:JAVA_HOME = 'D:\dev\jdk17\jdk-17.0.21.1+2'
$env:ANDROID_HOME = 'D:\dev\android-sdk'
$env:ANDROID_SDK_ROOT = 'D:\dev\android-sdk'

flutter pub get
flutter analyze
flutter test
flutter build apk --release --build-name=0.4.1 --build-number=401
```

Для подписи локальной release-сборки нужен `android/key.properties` (в репозиторий не попадает):

```properties
storePassword=...
keyPassword=...
keyAlias=geopolitica
storeFile=D:/dev/keystore/geopolitica.jks
```

В CI файл и keystore создаются из секретов `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS`.

## Релиз

Версия хранится в `pubspec.yaml`, но CI переопределяет её из тега:

```bash
git tag game-v0.4.1
git push origin game-v0.4.1
```

Workflow `Android release` соберёт APK, посчитает SHA-256, создаст `update.json`, опубликует GitHub Release и приложит APK, манифест и checksums. Предыдущая установленная версия увидит обновление при следующем запуске.

Не коммитьте keystore, `key.properties` и пароли. Потеря ключа означает невозможность обновить уже установленные копии.


