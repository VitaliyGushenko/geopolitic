import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'services/update/update_models.dart';
import 'services/update/update_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const GeopoliticaApp());
}

class GeopoliticaApp extends StatelessWidget {
  const GeopoliticaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6C8CFF),
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'Геополитика',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFF0B1020),
      ),
      home: const UpdatePage(),
    );
  }
}

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  final UpdateService _service = UpdateService();

  AppVersion? _current;
  UpdateInfo? _update;
  File? _downloaded;

  bool _checking = false;
  bool _downloading = false;
  bool _cancelRequested = false;
  double _progress = 0;
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final current = await _service.currentVersion();
    if (!mounted) return;
    setState(() => _current = current);
    await _check(force: false, auto: true);
  }

  Future<void> _check({bool force = true, bool auto = false}) async {
    if (_checking || _downloading) return;

    setState(() {
      _checking = true;
      if (!auto) _status = 'Проверяю GitHub Releases…';
    });

    final result = await _service.check(force: force);
    if (!mounted) return;

    setState(() {
      _checking = false;
      _current = result.current;
      _update = result.update;
      _downloaded = null;
      _status = switch (result.status) {
        UpdateCheckStatus.available => null,
        UpdateCheckStatus.upToDate => 'Установлена последняя версия.',
        UpdateCheckStatus.skipped => null,
        UpdateCheckStatus.error =>
          result.message ?? 'Не удалось проверить обновления.',
      };
    });

    final update = result.update;
    if (update != null && update.isForcedFor(result.current)) {
      _showForcedDialog(update);
    }
  }

  Future<void> _downloadAndInstall() async {
    final update = _update;
    if (update == null || _downloading) return;

    final ready = _downloaded;
    if (ready != null && await ready.exists()) {
      await _install(ready);
      return;
    }

    setState(() {
      _downloading = true;
      _cancelRequested = false;
      _progress = 0;
      _status = 'Скачивание…';
    });

    try {
      final file = await _service.download(
        update,
        onProgress: (value) {
          if (!mounted) return;
          setState(() {
            _progress = value;
            _status = 'Скачивание… ${(value * 100).round()}%';
          });
        },
        isCancelled: () => _cancelRequested,
      );

      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloaded = file;
        _status = 'Скачано. Открываю установщик…';
      });
      await _install(file);
    } on UpdateCancelled {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _status = 'Загрузка отменена.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _status = null;
      });
      await _showError(error.toString());
    }
  }

  Future<void> _install(File file) async {
    try {
      await _service.install(file);
      if (!mounted) return;
      setState(() => _status = 'Установщик открыт. Подтвердите обновление.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = error.toString());
      await _showError(error.toString(), offerPermission: true);
    }
  }

  Future<void> _showError(
    String message, {
    bool offerPermission = false,
  }) async {
    if (!mounted) return;
    final allow = offerPermission && message.contains('Разрешите установку');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Не удалось обновить'),
        content: Text(message),
        actions: [
          if (allow)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _service.openInstallPermission();
              },
              child: const Text('Открыть настройки'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  Future<void> _showForcedDialog(UpdateInfo update) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Требуется обновление'),
        content: Text(
          'Версия ${update.versionName} обязательна для дальнейшей работы. '
          'Скачать и установить сейчас?',
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _downloadAndInstall();
            },
            child: const Text('Обновить'),
          ),
        ],
      ),
    );
  }

  void _remindLater() {
    setState(() {
      _update = null;
      _status = 'Напомним при следующем запуске.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final update = _update;
    final width = MediaQuery.sizeOf(context).width;
    final side = width > 860 ? (width - 820) / 2 : 20.0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1020), Color(0xFF111A33), Color(0xFF0B1020)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(side, 24, side, 32),
            children: [
              _Header(current: current),
              const SizedBox(height: 28),
              if (update != null)
                _UpdateCard(
                  update: update,
                  current: current,
                  downloading: _downloading,
                  checking: _checking,
                  progress: _progress,
                  onInstall: _downloadAndInstall,
                  onCancel: () => setState(() => _cancelRequested = true),
                  onLater:
                      update.isForcedFor(
                        current ?? const AppVersion(name: '0', code: 0),
                      )
                      ? null
                      : _remindLater,
                )
              else
                _CheckCard(
                  checking: _checking,
                  downloading: _downloading,
                  onCheck: () => _check(force: true),
                ),
              if (_status != null) ...[
                const SizedBox(height: 14),
                Text(
                  _status!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.4,
                  ),
                ),
              ],
              if (update != null) ...[
                const SizedBox(height: 16),
                _ReleaseLink(onTap: _service.openReleasesPage),
              ] else ...[
                const SizedBox(height: 16),
                _ReleaseLink(onTap: _service.openReleasesPage),
              ],
              const SizedBox(height: 36),
              Text(
                'Обновления скачиваются с GitHub Releases и проверяются по SHA-256. '
                'Android покажет системное подтверждение установки — это нормально.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.38),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.current});

  final AppVersion? current;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [Color(0xFF6C8CFF), Color(0xFF3D5AFE)],
            ),
          ),
          child: const Icon(Icons.public, color: Colors.white, size: 30),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Геополитика',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                current == null
                    ? 'Проверка обновлений'
                    : 'Установлено: ${current!.name}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({
    required this.checking,
    required this.downloading,
    required this.onCheck,
  });

  final bool checking;
  final bool downloading;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Обновления',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Приложение само проверяет GitHub Releases при запуске, но не чаще раза в 6 часов.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: checking || downloading ? null : onCheck,
            icon: checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: Text(checking ? 'Проверяю…' : 'Проверить обновления'),
          ),
        ],
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({
    required this.update,
    required this.current,
    required this.downloading,
    required this.checking,
    required this.progress,
    required this.onInstall,
    required this.onCancel,
    required this.onLater,
  });

  final UpdateInfo update;
  final AppVersion? current;
  final bool downloading;
  final bool checking;
  final double progress;
  final VoidCallback onInstall;
  final VoidCallback onCancel;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final forced = current != null && update.isForcedFor(current!);
    return _Panel(
      accent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Доступна версия ${update.versionName}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (forced)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x33FF6B6B),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Обязательно',
                    style: TextStyle(
                      color: Color(0xFFFF9A9A),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Текущая версия: ${current?.name ?? '—'} · ${_formatBytes(update.sizeBytes)}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 13,
            ),
          ),
          if (update.changelog.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                update.changelog.trim(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.74),
                  height: 1.45,
                  fontSize: 13,
                ),
              ),
            ),
          ],
          if (downloading) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress == 0 ? null : progress,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${(progress * 100).round()}%',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (downloading)
            OutlinedButton.icon(
              onPressed: onCancel,
              icon: const Icon(Icons.close),
              label: const Text('Отменить загрузку'),
            )
          else
            FilledButton.icon(
              onPressed: checking ? null : onInstall,
              icon: const Icon(Icons.download),
              label: Text(
                forced
                    ? 'Скачать и установить'
                    : 'Обновить до ${update.versionName}',
              ),
            ),
          if (!downloading && onLater != null) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: onLater,
              child: const Text('Напомнить позже'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReleaseLink extends StatelessWidget {
  const _ReleaseLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.open_in_new, size: 18),
        label: const Text('Открыть релизы на GitHub'),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.accent = false});

  final Widget child;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF151B2E),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accent
              ? const Color(0x556C8CFF)
              : Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return 'размер неизвестен';
  final mb = bytes / (1024 * 1024);
  if (mb >= 1) return '${mb.toStringAsFixed(1)} МБ';
  final kb = bytes / 1024;
  return '${kb.toStringAsFixed(0)} КБ';
}
