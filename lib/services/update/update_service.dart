import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'update_models.dart';

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UpdateCancelled implements Exception {
  const UpdateCancelled();
}

/// Проверка и загрузка обновлений через GitHub Releases.
///
/// Механизм повторяет `financial_planner/android-companion`: GitHub API,
/// резервная лента releases.atom, кэш APK и системный установщик.
/// Отличие — обязательная проверка SHA-256 и отдельный `update.json`.
class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  static const String owner = 'VitaliyGushenko';
  static const String repo = 'geopolitic';
  static const String tagPrefix = 'game-v';
  static const Duration checkInterval = Duration(hours: 6);
  static const String _channelName = 'geopolitica/updater';

  static const MethodChannel _channel = MethodChannel(_channelName);

  final http.Client _client;

  String get releasesPage => 'https://github.com/$owner/$repo/releases';

  Future<AppVersion> currentVersion() async {
    try {
      final value = await _channel.invokeMethod<dynamic>('getVersion');
      return AppVersion.fromChannel(value);
    } on PlatformException {
      return const AppVersion(name: '0.0.0', code: 0);
    } on MissingPluginException {
      return const AppVersion(name: '0.0.0', code: 0);
    }
  }

  Future<UpdateCheckResult> check({
    bool force = false,
    bool allowBeta = false,
  }) async {
    final current = await currentVersion();

    if (!force) {
      final last = await _lastCheck();
      if (last != null && DateTime.now().difference(last) < checkInterval) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.skipped,
          current: current,
        );
      }
    }

    try {
      final update = await _fetchLatest(allowBeta: allowBeta);
      await _markChecked();

      if (update == null) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.upToDate,
          current: current,
        );
      }
      if (update.isBeta && !allowBeta) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.upToDate,
          current: current,
        );
      }
      if (update.isNewerThan(current)) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.available,
          current: current,
          update: update,
        );
      }
      return UpdateCheckResult(
        status: UpdateCheckStatus.upToDate,
        current: current,
      );
    } catch (error) {
      return UpdateCheckResult(
        status: UpdateCheckStatus.error,
        current: current,
        message: _humanError(error),
      );
    }
  }

  Future<UpdateInfo?> _fetchLatest({required bool allowBeta}) async {
    Object? apiError;
    try {
      final fromApi = await _fetchFromApi(allowBeta: allowBeta);
      if (fromApi != null) {
        return fromApi;
      }
    } catch (error) {
      apiError = error;
    }

    try {
      return await _fetchFromAtom();
    } catch (error) {
      if (apiError != null) {
        throw UpdateException(
          '${_humanError(apiError)}; ${_humanError(error)}',
        );
      }
      rethrow;
    }
  }

  Future<UpdateInfo?> _fetchFromApi({required bool allowBeta}) async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$owner/$repo/releases?per_page=20',
    );
    final response = await _client
        .get(uri, headers: _jsonHeaders)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      if (response.statusCode == 403) {
        throw const UpdateException('GitHub API временно ограничил запросы');
      }
      throw UpdateException('GitHub API ответил HTTP ${response.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw const UpdateException('Не удалось разобрать список релизов GitHub');
    }

    final candidates = <_ReleaseCandidate>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      if (item['draft'] == true) continue;

      final tag = item['tag_name']?.toString() ?? '';
      if (!tag.startsWith(tagPrefix)) continue;
      final version = tag.substring(tagPrefix.length);
      if (version.isEmpty) continue;

      String? manifestUrl;
      String? apkUrl;
      final assets = item['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is! Map) continue;
          final name = asset['name']?.toString() ?? '';
          final url = asset['browser_download_url']?.toString();
          if (url == null || url.isEmpty) continue;
          if (name == 'update.json') manifestUrl = url;
          if (name.toLowerCase().endsWith('.apk')) apkUrl = url;
        }
      }

      if (apkUrl != null) {
        candidates.add(
          _ReleaseCandidate(
            version: version,
            manifestUrl: manifestUrl,
            apkUrl: apkUrl,
          ),
        );
      }
    }

    candidates.sort((a, b) => compareVersions(b.version, a.version));

    for (final candidate in candidates) {
      if (candidate.manifestUrl == null) continue;
      try {
        final manifest = await _getText(candidate.manifestUrl!);
        final info = UpdateInfo.tryParse(
          manifest,
          fallbackApkUrl: candidate.apkUrl,
        );
        if (info == null || info.versionName.isEmpty) continue;
        if (info.isBeta && !allowBeta) continue;
        return info;
      } catch (_) {
        // Битый или недоступный манифест: пробуем следующий релиз.
      }
    }

    return null;
  }

  Future<UpdateInfo> _fetchFromAtom() async {
    final response = await _client
        .get(
          Uri.parse('https://github.com/$owner/$repo/releases.atom'),
          headers: const {'User-Agent': 'geopolitica-android'},
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw UpdateException('github.com ответил HTTP ${response.statusCode}');
    }

    final matches = RegExp(r'releases/tag/game-v([0-9][0-9.]*)')
        .allMatches(response.body)
        .map((match) => match.group(1)!)
        .toSet()
        .toList();
    if (matches.isEmpty) {
      throw const UpdateException('В ленте GitHub нет релизов game-v*');
    }

    matches.sort((a, b) => compareVersions(b, a));
    final version = matches.first;
    final tag = '$tagPrefix$version';
    final base = 'https://github.com/$owner/$repo/releases/download/$tag';

    final manifest = await _getText('$base/update.json');
    final info = UpdateInfo.tryParse(
      manifest,
      fallbackApkUrl: '$base/geopolitica-$version.apk',
      fallbackVersion: version,
    );
    if (info == null || info.versionName.isEmpty) {
      throw const UpdateException('В релизе нет корректного update.json');
    }
    return info;
  }

  Future<String> _getText(String url) async {
    var response = await _get(url);
    // Ассет релиза может появиться на CDN не сразу после публикации.
    if (response.statusCode == 404 || response.statusCode >= 500) {
      await Future<void>.delayed(const Duration(seconds: 2));
      response = await _get(_withCacheBuster(url));
    }
    if (response.statusCode != 200) {
      throw UpdateException('HTTP ${response.statusCode} для $url');
    }
    return utf8.decode(response.bodyBytes);
  }

  Future<http.Response> _get(String url) {
    return _client
        .get(
          Uri.parse(url),
          headers: const {'User-Agent': 'geopolitica-android'},
        )
        .timeout(const Duration(seconds: 20));
  }

  String _withCacheBuster(String url) {
    final uri = Uri.parse(url);
    return uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            't': DateTime.now().millisecondsSinceEpoch.toString(),
          },
        )
        .toString();
  }

  /// Скачивает APK в cacheDir/updates и проверяет размер и SHA-256.
  Future<File> download(
    UpdateInfo update, {
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final directory = await _updatesDirectory();
    for (final entity in directory.listSync()) {
      if (entity is File) {
        await entity.delete();
      }
    }

    final file = File(
      '${directory.path}${Platform.pathSeparator}${update.assetName}',
    );
    final request = http.Request('GET', Uri.parse(update.apkUrl));
    request.headers['User-Agent'] = 'geopolitica-android';

    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw UpdateException('Сервер вернул HTTP ${response.statusCode}');
    }

    final total = response.contentLength ?? update.sizeBytes;
    var received = 0;
    final sink = file.openWrite();

    try {
      await for (final chunk in response.stream) {
        if (isCancelled?.call() == true) {
          throw const UpdateCancelled();
        }
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress?.call((received / total).clamp(0.0, 1.0));
        }
      }
    } catch (_) {
      await sink.flush();
      await sink.close();
      if (await file.exists()) {
        await file.delete();
      }
      rethrow;
    }

    await sink.flush();
    await sink.close();

    if (received < 10000) {
      await file.delete();
      throw const UpdateException(
        'Файл слишком мал — похоже, скачалась страница вместо APK',
      );
    }
    if (update.sizeBytes > 0 && received != update.sizeBytes) {
      await file.delete();
      throw UpdateException(
        'Размер не совпал: ожидалось ${update.sizeBytes}, получено $received',
      );
    }

    final actual = (await sha256.bind(file.openRead()).first).toString();
    if (update.sha256.isNotEmpty && actual.toLowerCase() != update.sha256) {
      await file.delete();
      throw const UpdateException(
        'SHA-256 не совпал: файл повреждён или подменён',
      );
    }

    return file;
  }

  Future<void> install(File file) async {
    if (!await canInstall()) {
      await openInstallPermission();
      throw const UpdateException(
        'Разрешите установку из этого источника и нажмите «Установить» ещё раз.',
      );
    }
    await _channel.invokeMethod<void>('installApk', {'path': file.path});
  }

  Future<bool> canInstall() async {
    try {
      return await _channel.invokeMethod<bool>('canInstall') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> openInstallPermission() async {
    try {
      await _channel.invokeMethod<void>('openInstallPermission');
    } on PlatformException {
      // Пользователь вернётся в приложение и повторит установку.
    }
  }

  Future<void> openReleasesPage() async {
    await _channel.invokeMethod<void>('openUrl', {'url': releasesPage});
  }

  Future<Directory> _updatesDirectory() async {
    String? cache;
    try {
      cache = await _channel.invokeMethod<String>('getCacheDir');
    } on PlatformException {
      cache = null;
    }
    final base = cache ?? Directory.systemTemp.path;
    final directory = Directory('$base${Platform.pathSeparator}updates');
    await directory.create(recursive: true);
    return directory;
  }

  Future<DateTime?> _lastCheck() async {
    try {
      final millis =
          await _channel.invokeMethod<int>('getLastUpdateCheck') ?? 0;
      if (millis <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis);
    } on PlatformException {
      return null;
    }
  }

  Future<void> _markChecked() async {
    try {
      await _channel.invokeMethod<void>('setLastUpdateCheck', {
        'millis': DateTime.now().millisecondsSinceEpoch,
      });
    } on PlatformException {
      // Не критично: в следующий раз проверим снова.
    }
  }

  static const Map<String, String> _jsonHeaders = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'geopolitica-android',
  };

  static String _humanError(Object error) {
    if (error is UpdateException) return error.message;
    if (error is TimeoutException) return 'Таймаут соединения с GitHub';
    if (error is SocketException) return 'Нет соединения с интернетом';
    return error.toString();
  }

  void dispose() {
    _client.close();
  }
}

class _ReleaseCandidate {
  const _ReleaseCandidate({
    required this.version,
    required this.manifestUrl,
    required this.apkUrl,
  });

  final String version;
  final String? manifestUrl;
  final String apkUrl;
}
