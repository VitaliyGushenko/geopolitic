import 'package:material_ui/material_ui.dart';

import '../../services/settings/app_settings.dart';

Future<void> showSettingsDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (context) => const _SettingsDialog(),
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.tune, color: Color(0xFF9DB8FF)),
            SizedBox(width: 10),
            Text('Настройки'),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.colorblind,
                onChanged: (value) => settings.colorblind = value,
                title: const Text('Цветобезопасная карта'),
                subtitle: const Text(
                  'Палитра и стороны конфликта различаются не только цветом.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.reduceMotion,
                onChanged: (value) => settings.reduceMotion = value,
                title: const Text('Уменьшить движение'),
                subtitle: const Text(
                  'Отключает пульсацию и лишние анимации карты.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.soundEnabled,
                onChanged: (value) => settings.soundEnabled = value,
                title: const Text('Звук'),
                subtitle: const Text(
                  'Системные клики и сигналы важных событий.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.vibrationEnabled,
                onChanged: (value) => settings.vibrationEnabled = value,
                title: const Text('Вибрация'),
                subtitle: const Text(
                  'Короткий отклик на действия и важные события.',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Масштаб текста берётся из системных настроек Android. '
                'Интерфейс проверен на 640×360 и text scale 1,3.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }
}
