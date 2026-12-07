import 'package:material_ui/material_ui.dart';

import '../../services/settings/app_settings.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> showSettingsDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (context) => const SettingsDialog(),
  );
}

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.tune, color: AppColors.primary),
            const SizedBox(width: 10),
            const Text('Настройки'),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: MediaQuery.sizeOf(context).height * 0.62,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.darkTheme,
                  onChanged: (value) => settings.darkTheme = value,
                  title: const Text('Тёмная тема'),
                  subtitle: const Text(
                    'Карта, меню, карточки и диалоги в тёмной палитре.',
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.colorblind,
                  onChanged: (value) => settings.colorblind = value,
                  title: const Text('Цветобезопасная карта'),
                  subtitle: const Text(
                    'Палитра и стороны конфликта различаются не только цветом.',
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.reduceMotion,
                  onChanged: (value) => settings.reduceMotion = value,
                  title: const Text('Уменьшить движение'),
                  subtitle: const Text(
                    'Отключает пульсацию и лишние анимации карты.',
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.soundEnabled,
                  onChanged: (value) => settings.soundEnabled = value,
                  title: const Text('Звук'),
                  subtitle: const Text(
                    'Системные клики и сигналы важных событий.',
                  ),
                ),
                SwitchListTile(
                  dense: true,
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
                  'Размер текста: ${(settings.textScale * 100).round()}%',
                  style: const TextStyle(fontSize: 12),
                ),
                Slider(
                  value: settings.textScale,
                  min: 1.0,
                  max: 2.0,
                  divisions: 5,
                  label: '${(settings.textScale * 100).round()}%',
                  onChanged: (value) => settings.textScale = value,
                ),
                Text(
                  'Масштаб текста берётся из системных настроек Android. '
                  'Интерфейс проверен на 640×360 и text scale 1,3.',
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.45),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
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
