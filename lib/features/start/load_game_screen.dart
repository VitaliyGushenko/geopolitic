import 'package:material_ui/material_ui.dart';

import '../../services/game/save_repository.dart';
import '../../services/localization/app_strings.dart';
import '../common/app_colors.dart';
import '../map/map_screen.dart';
import 'game_setup_labels.dart';

/// Список слотов сохранения с метаданными партии.
class LoadGameScreen extends StatefulWidget {
  const LoadGameScreen({super.key, this.repository});

  final SaveRepository? repository;

  @override
  State<LoadGameScreen> createState() => _LoadGameScreenState();
}

class _LoadGameScreenState extends State<LoadGameScreen> {
  late final SaveRepository _saves;
  List<SaveSlotInfo?> _infos = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _saves = widget.repository ?? SaveRepository();
    _load();
  }

  Future<void> _load() async {
    final infos = await _saves.listInfos();
    if (!mounted) return;
    setState(() {
      _infos = infos;
      _loading = false;
    });
  }

  Future<void> _open(int slot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapScreen(loadSlot: slot, repository: _saves),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _delete(int slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.deleteSaveTitle),
        content: Text(
          slot == SaveRepository.autosaveSlot
              ? AppStrings.deleteAutosaveBody
              : AppStrings.text(
                  'Слот $slot будет очищен.',
                  'Slot $slot will be cleared.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _saves.delete(slot);
    await _load();
  }

  String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  String _savedAtLabel(DateTime? savedAt) {
    if (savedAt == null) return '';
    final day = savedAt.day.toString().padLeft(2, '0');
    final month = savedAt.month.toString().padLeft(2, '0');
    final hour = savedAt.hour.toString().padLeft(2, '0');
    final minute = savedAt.minute.toString().padLeft(2, '0');
    return '$day.$month.${savedAt.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 48,
        title: Text(
          AppStrings.loadTitle,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _infos.every((item) => item == null)
            ? Center(
                child: Text(
                  AppStrings.loadEmpty,
                  style: TextStyle(
                    color: AppColors.text.withValues(alpha: 0.7),
                    fontSize: 15,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                itemCount: _infos.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final slot = index;
                  final info = _infos[index];
                  return _buildSlot(slot, info);
                },
              ),
      ),
    );
  }

  Widget _buildSlot(int slot, SaveSlotInfo? info) {
    final isAutosave = slot == SaveRepository.autosaveSlot;
    final title = isAutosave
        ? AppStrings.autoSave
        : '${AppStrings.slot} $slot';
    final setup = info == null
        ? ''
        : setupSummary(
            difficulty: difficultyCodeLabel(info.difficulty),
            scenario: scenarioCodeLabel(info.scenario),
            challenge: challengeCodeLabel(info.challenge),
          );
    final savedAt = info == null ? '' : _savedAtLabel(info.savedAt);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            isAutosave ? Icons.autorenew : Icons.folder_outlined,
            size: 22,
            color: info == null
                ? AppColors.text.withValues(alpha: 0.35)
                : AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  info == null
                      ? AppStrings.emptySlot
                      : '${info.countryName} · ${AppStrings.day} '
                            '${info.day + 1} · ${_dateLabel(info.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                if (info != null && setup.isNotEmpty)
                  Text(
                    setup,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.72),
                      fontSize: 11,
                    ),
                  ),
                if (savedAt.isNotEmpty)
                  Text(
                    AppStrings.text('Сохранено: $savedAt', 'Saved: $savedAt'),
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.55),
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          if (info != null) ...[
            FilledButton.tonal(
              onPressed: () => _open(slot),
              child: Text(AppStrings.startLoad),
            ),
            IconButton(
              onPressed: () => _delete(slot),
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: AppStrings.delete,
            ),
          ] else
            Text(
              '—',
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.3),
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}
