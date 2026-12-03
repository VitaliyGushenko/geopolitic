# Геополитика

Мобильная геополитическая стратегия для Android: любая страна, регионы вместо неделимых государств, экономика, дипломатия, разведка и войны.

Сейчас в репозитории — **M0**: каркас Flutter-приложения и механизм обновления APK из самого приложения. Игровая логика появится на следующих этапах.

- План разработки: [PLAN_v0.1.md](PLAN_v0.1.md)
- Релизы и APK: [GitHub Releases](https://github.com/VitaliyGushenko/geopolitic/releases)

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
flutter build apk --release --build-name=0.1.0 --build-number=100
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
git tag game-v0.1.1
git push origin game-v0.1.1
```

Workflow `Android release` соберёт APK, посчитает SHA-256, создаст `update.json`, опубликует GitHub Release `game-v0.1.1` и приложит APK, манифест и checksums. Приложение 0.1.0 увидит обновление при следующем запуске.

Не коммитьте keystore, `key.properties` и пароли. Потеря ключа означает невозможность обновить уже установленные копии.
