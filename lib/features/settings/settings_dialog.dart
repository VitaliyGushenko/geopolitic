import 'package:material_ui/material_ui.dart';

import '../../services/localization/app_strings.dart';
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
            Expanded(child: Text(AppStrings.settingsTitle)),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.settingsLanguage,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    DropdownButton<AppLanguage>(
                      value: settings.language,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final language in AppLanguage.values)
                          DropdownMenuItem(
                            value: language,
                            child: Text(language.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) settings.language = value;
                      },
                    ),
                  ],
                ),
                const Divider(height: 16),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.darkTheme,
                  onChanged: (value) => settings.darkTheme = value,
                  title: Text(AppStrings.settingsDarkTheme),
                  subtitle: Text(AppStrings.settingsDarkThemeBody),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.colorblind,
                  onChanged: (value) => settings.colorblind = value,
                  title: Text(AppStrings.settingsColorblind),
                  subtitle: Text(AppStrings.settingsColorblindBody),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.reduceMotion,
                  onChanged: (value) => settings.reduceMotion = value,
                  title: Text(AppStrings.settingsReduceMotion),
                  subtitle: Text(AppStrings.settingsReduceMotionBody),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.soundEnabled,
                  onChanged: (value) => settings.soundEnabled = value,
                  title: Text(AppStrings.settingsSound),
                  subtitle: Text(AppStrings.settingsSoundBody),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: settings.vibrationEnabled,
                  onChanged: (value) => settings.vibrationEnabled = value,
                  title: Text(AppStrings.settingsVibration),
                  subtitle: Text(AppStrings.settingsVibrationBody),
                ),
                const SizedBox(height: 6),
                Text(
                  '${AppStrings.settingsTextSize}: '
                  '${(settings.textScale * 100).round()}%',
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
                  AppStrings.settingsTextSizeBody,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.72),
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
            child: Text(AppStrings.settingsClose),
          ),
        ],
      ),
    );
  }
}
