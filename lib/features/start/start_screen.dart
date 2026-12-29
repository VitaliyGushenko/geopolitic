import 'package:material_ui/material_ui.dart';

import '../../services/game/save_repository.dart';
import '../../services/localization/app_strings.dart';
import '../../services/update/update_models.dart';
import '../../services/update/update_service.dart';
import '../about/about_dialog.dart';
import '../common/app_colors.dart';
import '../map/map_screen.dart';
import '../meta/meta_progress_sheet.dart';
import '../settings/settings_dialog.dart';
import '../tutorial/tutorial_dialog.dart';
import '../updates/update_page.dart';
import 'game_setup_labels.dart';
import 'load_game_screen.dart';
import 'new_game_screen.dart';

/// Стартовая страница: только главные действия и компактные вторичные входы.
///
/// Сложность, сценарий, испытание, длина партии и seed здесь не показываются:
/// они выбираются в потоке «Новая игра → сложность → дополнительно → страна».
class StartScreen extends StatefulWidget {
  const StartScreen({super.key, this.repository});

  final SaveRepository? repository;

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  final UpdateService _updates = UpdateService();
  late final SaveRepository _saves;
  AppVersion? _version;
  List<SaveSlotInfo?> _slotInfos = const [];
  int? _latestSlot;
  bool _loadingSaves = true;

  @override
  void initState() {
    super.initState();
    _saves = widget.repository ?? SaveRepository();
    _updates.currentVersion().then((value) {
      if (mounted) setState(() => _version = value);
    });
    _refreshSaves();
  }

  Future<void> _refreshSaves() async {
    final infos = await _saves.listInfos();
    final latest = await _saves.latestSlot();
    if (!mounted) return;
    setState(() {
      _slotInfos = infos;
      _latestSlot = latest;
      _loadingSaves = false;
    });
  }

  SaveSlotInfo? get _latestInfo {
    final slot = _latestSlot;
    if (slot == null || slot < 0 || slot >= _slotInfos.length) return null;
    return _slotInfos[slot];
  }

  String _summary(SaveSlotInfo info) {
    final parts = <String>[
      info.countryName,
      '${AppStrings.day} ${info.day + 1}',
      if (difficultyCodeLabel(info.difficulty).isNotEmpty)
        difficultyCodeLabel(info.difficulty),
      if (scenarioCodeLabel(info.scenario).isNotEmpty)
        scenarioCodeLabel(info.scenario),
    ];
    return parts.where((part) => part.isNotEmpty).join(' · ');
  }

  Future<void> _continue() async {
    final slot = _latestSlot;
    if (slot == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapScreen(loadSlot: slot, repository: _saves),
      ),
    );
    if (mounted) await _refreshSaves();
  }

  Future<void> _newGame({String? seed}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NewGameScreen(initialSeed: seed),
      ),
    );
    if (mounted) await _refreshSaves();
  }

  Future<void> _loadGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoadGameScreen(repository: _saves),
      ),
    );
    if (mounted) await _refreshSaves();
  }

  void _openUpdates() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const UpdatePage(showBack: true)),
    );
  }

  void _showTutorial() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => TutorialDialog(onFinish: () {}),
    );
  }

  void _showHistory() {
    showMetaProgress(
      context,
      onReplaySeed: (code) => _newGame(seed: code),
    );
  }

  @override
  void dispose() {
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final latest = _latestInfo;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              AppColors.surfaceAlt,
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 14),
                  _buildMainCard(latest),
                  const SizedBox(height: 10),
                  _buildSecondaryActions(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: const LinearGradient(
              colors: [Color(0xFF6C8CFF), Color(0xFF3D5AFE)],
            ),
          ),
          child: const Icon(Icons.public, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppStrings.appTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              Text(
                AppStrings.appSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.72),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.text.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'v${_version?.name ?? '…'}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildMainCard(SaveSlotInfo? latest) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (latest != null) ...[
            FilledButton.icon(
              onPressed: _loadingSaves ? null : _continue,
              icon: const Icon(Icons.play_arrow),
              label: Text(AppStrings.startContinue),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _summary(latest),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
          ] else ...[
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.play_arrow),
              label: Text(AppStrings.startContinue),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              AppStrings.startNoSaves,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.text.withValues(alpha: 0.6),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton.icon(
            onPressed: () => _newGame(),
            icon: const Icon(Icons.add_circle_outline),
            label: Text(AppStrings.startNewGame),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadGame,
            icon: const Icon(Icons.folder_open_outlined),
            label: Text(AppStrings.startLoad),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryActions() {
    return Wrap(
      spacing: 4,
      runSpacing: 0,
      alignment: WrapAlignment.center,
      children: [
        TextButton.icon(
          onPressed: _showHistory,
          icon: const Icon(Icons.emoji_events_outlined, size: 17),
          label: Text(AppStrings.startHistory),
        ),
        TextButton.icon(
          onPressed: _showTutorial,
          icon: const Icon(Icons.school_outlined, size: 17),
          label: Text(AppStrings.startHowToPlay),
        ),
        TextButton.icon(
          onPressed: () => showSettingsDialog(context),
          icon: const Icon(Icons.tune, size: 17),
          label: Text(AppStrings.startSettings),
        ),
        TextButton.icon(
          onPressed: _openUpdates,
          icon: const Icon(Icons.system_update, size: 17),
          label: Text(AppStrings.startUpdates),
        ),
        TextButton.icon(
          onPressed: () => showAboutGame(context),
          icon: const Icon(Icons.info_outline, size: 17),
          label: Text(AppStrings.startAbout),
        ),
      ],
    );
  }
}
