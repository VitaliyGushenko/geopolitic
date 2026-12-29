import 'package:material_ui/material_ui.dart';

import '../../services/localization/app_strings.dart';
import '../../services/update/update_models.dart';
import '../../services/update/update_service.dart';
import '../common/app_colors.dart';

/// Экран «О игре» с версией и кредитами.
Future<void> showAboutGame(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _AboutGameDialog(),
  );
}

class _AboutGameDialog extends StatefulWidget {
  const _AboutGameDialog();

  @override
  State<_AboutGameDialog> createState() => _AboutGameDialogState();
}

class _AboutGameDialogState extends State<_AboutGameDialog> {
  final UpdateService _updates = UpdateService();
  late final Future<AppVersion> _version = _updates.currentVersion();

  @override
  void dispose() {
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.public, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(AppStrings.aboutTitle)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppStrings.aboutIntro, style: const TextStyle(height: 1.45)),
              const SizedBox(height: 12),
              FutureBuilder<AppVersion>(
                future: _version,
                builder: (context, snapshot) {
                  final version = snapshot.data?.name ?? '…';
                  return _InfoLine(
                    label: AppStrings.aboutVersion,
                    value: version,
                  );
                },
              ),
              const SizedBox(height: 14),
              _SectionTitle(AppStrings.aboutCredits),
              const SizedBox(height: 6),
              _CreditLine(
                title: AppStrings.aboutCreditIdea,
                body: AppStrings.text(
                  'Vitaliy Gushenko и команда Geopolitica',
                  'Vitaliy Gushenko and the Geopolitica team',
                ),
              ),
              _CreditLine(
                title: AppStrings.aboutCreditEngine,
                body: AppStrings.text(
                  'Dart и Flutter, собственный симулятор мира',
                  'Dart and Flutter, custom world simulator',
                ),
              ),
              _CreditLine(
                title: AppStrings.aboutCreditMap,
                body: AppStrings.text(
                  'Собственные данные проекта о регионах и ресурсах',
                  'Project-owned region and resource data',
                ),
              ),
              _CreditLine(
                title: AppStrings.aboutCreditSound,
                body: AppStrings.text(
                  'Системные сигналы платформы, без внешних аудиофайлов',
                  'Platform system signals, no external audio files',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppStrings.aboutThanks,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.aboutClose),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: TextStyle(
            color: AppColors.text.withValues(alpha: 0.72),
            fontSize: 12,
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.text.withValues(alpha: 0.72),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _CreditLine extends StatelessWidget {
  const _CreditLine({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              body,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
