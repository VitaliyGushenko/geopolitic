import 'dart:convert';

/// Числовое сравнение версий: «1.10» новее «1.9».
int compareVersions(String a, String b) {
  final left = _parts(a);
  final right = _parts(b);
  for (
    var i = 0;
    i < (left.length > right.length ? left.length : right.length);
    i++
  ) {
    final diff =
        (i < left.length ? left[i] : 0) - (i < right.length ? right[i] : 0);
    if (diff != 0) {
      return diff > 0 ? 1 : -1;
    }
  }
  return 0;
}

List<int> _parts(String value) {
  return value
      .split(RegExp(r'[.+-]'))
      .map((part) => int.tryParse(part) ?? 0)
      .toList(growable: false);
}

/// versionCode по схеме major * 10000 + minor * 100 + patch.
/// 0.1.0 → 100, 0.1.1 → 101, 1.2.3 → 10203.
int versionCodeFromName(String versionName) {
  final parts = _parts(versionName);
  final major = parts.isNotEmpty ? parts[0] : 0;
  final minor = parts.length > 1 ? parts[1] : 0;
  final patch = parts.length > 2 ? parts[2] : 0;
  return major * 10000 + minor * 100 + patch;
}

class AppVersion {
  const AppVersion({required this.name, required this.code});

  final String name;
  final int code;

  factory AppVersion.fromChannel(dynamic value) {
    if (value is Map) {
      final name = value['versionName']?.toString() ?? '0.0.0';
      final code =
          (value['versionCode'] as num?)?.toInt() ?? versionCodeFromName(name);
      return AppVersion(name: name, code: code);
    }
    return const AppVersion(name: '0.0.0', code: 0);
  }

  @override
  String toString() => '$name ($code)';
}

class UpdateInfo {
  const UpdateInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.assetName,
    required this.sha256,
    required this.sizeBytes,
    required this.minSupportedVersionCode,
    required this.changelog,
    required this.channel,
    required this.force,
    required this.rolloutPercent,
  });

  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String assetName;
  final String sha256;
  final int sizeBytes;
  final int minSupportedVersionCode;
  final String changelog;
  final String channel;
  final bool force;
  final int rolloutPercent;

  bool get isBeta => channel == 'beta';

  bool isNewerThan(AppVersion current) => versionCode > current.code;

  bool isForcedFor(AppVersion current) {
    return force || current.code < minSupportedVersionCode;
  }

  factory UpdateInfo.fromManifest(
    Map<String, dynamic> json, {
    required String fallbackApkUrl,
    String fallbackVersion = '',
  }) {
    final versionName =
        json['versionName']?.toString().trim().isNotEmpty == true
        ? json['versionName'].toString().trim()
        : fallbackVersion;
    final apkUrl = json['apkUrl']?.toString().trim();
    final assetName = json['apkAsset']?.toString().trim();
    return UpdateInfo(
      versionName: versionName,
      versionCode:
          (json['versionCode'] as num?)?.toInt() ??
          versionCodeFromName(versionName),
      apkUrl: apkUrl == null || apkUrl.isEmpty ? fallbackApkUrl : apkUrl,
      assetName: assetName == null || assetName.isEmpty
          ? 'geopolitica-$versionName.apk'
          : assetName,
      sha256: (json['sha256']?.toString() ?? '').toLowerCase(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      minSupportedVersionCode:
          (json['minSupportedVersionCode'] as num?)?.toInt() ?? 0,
      changelog: json['changelog']?.toString() ?? '',
      channel: json['channel']?.toString() ?? 'stable',
      force: json['force'] == true,
      rolloutPercent: ((json['rolloutPercent'] as num?)?.toInt() ?? 100).clamp(
        0,
        100,
      ),
    );
  }

  static UpdateInfo? tryParse(
    String source, {
    required String fallbackApkUrl,
    String fallbackVersion = '',
  }) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map<String, dynamic>) {
        return UpdateInfo.fromManifest(
          decoded,
          fallbackApkUrl: fallbackApkUrl,
          fallbackVersion: fallbackVersion,
        );
      }
    } catch (_) {
      // Битый манифест считаем отсутствующим.
    }
    return null;
  }
}

enum UpdateCheckStatus { available, upToDate, skipped, error }

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.current,
    this.update,
    this.message,
  });

  final UpdateCheckStatus status;
  final AppVersion current;
  final UpdateInfo? update;
  final String? message;

  bool get hasUpdate => update != null;
}
