import 'package:flutter/services.dart';
import 'package:geopolitica_sim/geopolitica_sim.dart' as sim;
import 'package:material_ui/material_ui.dart';

import 'features/about/about_dialog.dart';
import 'features/map/map_screen.dart';
import 'features/meta/meta_progress_sheet.dart';
import 'features/settings/settings_dialog.dart';
import 'features/tutorial/tutorial_dialog.dart';
import 'features/updates/update_page.dart';
import 'services/game/save_repository.dart';
import 'services/game/seed_code.dart';
import 'services/game/world_factory.dart';
import 'services/localization/app_strings.dart';
import 'services/settings/app_settings.dart';
import 'services/update/update_models.dart';
import 'services/update/update_service.dart';

import 'package:geopolitica/features/common/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const GeopoliticaApp());
}

class GeopoliticaApp extends StatelessWidget {
  const GeopoliticaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final dark = AppSettings.instance.darkTheme;
        AppColors.setDark(dark);
        AppStrings.language = AppSettings.instance.language;
        final scheme = ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        return MaterialApp(
          title: AppStrings.appTitle,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: dark ? Brightness.dark : Brightness.light,
            colorScheme: scheme,
            scaffoldBackgroundColor: AppColors.background,
            canvasColor: AppColors.surface,
            dividerColor: AppColors.border,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            dialogTheme: DialogThemeData(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 20,
              ),
            ),
            bottomSheetTheme: BottomSheetThemeData(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
            ),
            cardTheme: CardThemeData(
              color: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              margin: EdgeInsets.zero,
            ),
            textTheme: (dark ? ThemeData.dark() : ThemeData.light()).textTheme
                .apply(bodyColor: AppColors.text, displayColor: AppColors.text),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            iconButtonTheme: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.all(6),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
            ),
            pageTransitionsTheme: AppSettings.instance.reduceMotion
                ? const PageTransitionsTheme(
                    builders: {
                      TargetPlatform.android: _NoTransitionsBuilder(),
                      TargetPlatform.iOS: _NoTransitionsBuilder(),
                      TargetPlatform.macOS: _NoTransitionsBuilder(),
                      TargetPlatform.windows: _NoTransitionsBuilder(),
                      TargetPlatform.linux: _NoTransitionsBuilder(),
                      TargetPlatform.fuchsia: _NoTransitionsBuilder(),
                    },
                  )
                : null,
            chipTheme: ChipThemeData(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              labelStyle: TextStyle(fontSize: 11, color: AppColors.text),
              secondaryLabelStyle: TextStyle(
                fontSize: 11,
                color: AppColors.text,
              ),
              backgroundColor: AppColors.text.withValues(alpha: 0.05),
              selectedColor: AppColors.primary.withValues(alpha: 0.14),
              side: BorderSide(color: AppColors.text.withValues(alpha: 0.12)),
            ),
            listTileTheme: const ListTileThemeData(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minLeadingWidth: 24,
            ),
            inputDecorationTheme: InputDecorationThemeData(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            dividerTheme: DividerThemeData(
              space: 1,
              thickness: 1,
              color: AppColors.border.withValues(alpha: 0.7),
            ),
            tabBarTheme: TabBarThemeData(
              labelColor: AppColors.text,
              unselectedLabelColor: AppColors.text.withValues(alpha: 0.54),
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              labelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            tooltipTheme: TooltipThemeData(
              waitDuration: const Duration(milliseconds: 600),
              textStyle: TextStyle(fontSize: 11, color: AppColors.text),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
            ),
          ),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            final systemScale = media.textScaler.scale(1);
            return MediaQuery(
              data: media.copyWith(
                disableAnimations:
                    media.disableAnimations ||
                    AppSettings.instance.reduceMotion,
                textScaler: TextScaler.linear(
                  (systemScale * AppSettings.instance.textScale).clamp(
                    1.0,
                    2.0,
                  ),
                ),
              ),
              child: child!,
            );
          },
          home: const HomePage(),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final UpdateService _updates = UpdateService();
  final SaveRepository _saves = SaveRepository();
  AppVersion? _version;
  bool _hasAutosave = false;
  List<SaveSlotInfo?> _slotInfos = const [];
  final TextEditingController _seedController = TextEditingController();
  sim.AiDifficulty _difficulty = sim.AiDifficulty.normal;
  WorldScenario _scenario = WorldScenario.standard;
  sim.GameChallenge _challenge = sim.GameChallenge.none;
  int _horizonDays = 1825;

  @override
  void initState() {
    super.initState();
    _updates.currentVersion().then((value) {
      if (mounted) setState(() => _version = value);
    });
    _refreshSaves();
  }

  Future<void> _refreshSaves() async {
    final infos = await _saves.listInfos();
    if (!mounted) return;
    setState(() {
      _slotInfos = infos;
      _hasAutosave = infos.isNotEmpty && infos.first != null;
    });
  }

  Future<void> _loadSlot(int slot) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => MapScreen(loadSlot: slot)));
    await _refreshSaves();
  }

  Future<void> _deleteSlot(int slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить сохранение?'),
        content: Text(
          slot == SaveRepository.autosaveSlot
              ? 'Автосохранение будет удалено. Партию нельзя будет продолжить.'
              : 'Слот $slot будет очищен.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _saves.delete(slot);
    await _refreshSaves();
  }

  @override
  void dispose() {
    _updates.dispose();
    _seedController.dispose();
    super.dispose();
  }

  Future<void> _openMap() async {
    final seed = SeedCode.decode(_seedController.text);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapScreen(
          aiDifficulty: _difficulty,
          scenario: _scenario,
          challenge: _challenge,
          horizonDays: _horizonDays,
          seed: seed,
        ),
      ),
    );
    await _refreshSaves();
  }

  Future<void> _continueGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MapScreen(continueGame: true),
      ),
    );
    await _refreshSaves();
  }

  void _openUpdates() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const UpdatePage(showBack: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 28),
                  _buildPrimaryCard(),
                  const SizedBox(height: 16),
                  _buildSavesCard(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoCard(
                          icon: Icons.diversity_3,
                          title: 'Союзы и газета',
                          text: 'Торговые и военные блоки, заявки, голосования, карта союзов и газета событий.',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoCard(
                          icon: Icons.flag_outlined,
                          title: 'Страны и флаги',
                          text: 'Флаги в интерфейсе и стартовые отношения по реальным союзам и соперничествам.',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoCard(
                          icon: Icons.psychology_outlined,
                          title: 'Стратегия стран',
                          text: 'Профили стран, бюджеты, дипломатия, войны, бои и мир. Сложность влияет на агрессию.',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: _showTutorial,
                          icon: const Icon(Icons.school_outlined, size: 18),
                          label: const Text('Как играть'),
                        ),
                        TextButton.icon(
                          onPressed: _showPlan,
                          icon: const Icon(Icons.menu_book_outlined, size: 18),
                          label: const Text('Как устроена игра'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Обновления загружаются с GitHub Releases и проверяются '
                    'по контрольной сумме.',
                    style: TextStyle(
                      color: AppColors.text.withValues(alpha: 0.6),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF6C8CFF), Color(0xFF3D5AFE)],
            ),
          ),
          child: const Icon(Icons.public, color: Colors.white, size: 32),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.appTitle,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              SizedBox(height: 4),
              Text(
                AppStrings.appSubtitle,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.text.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'v${_version?.name ?? '…'}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x556C8CFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 30,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Мир на карте',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Выбери страну на карте и начни партию: экономика, дипломатия, '
            'разведка, война, события и дипломатия уже работают.',
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.65),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                'Сложность противников',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<sim.AiDifficulty>(
                  showSelectedIcon: false,
                  segments: [
                    for (final level in sim.AiDifficulty.values)
                      ButtonSegment<sim.AiDifficulty>(
                        value: level,
                        label: Text(level.label),
                      ),
                  ],
                  selected: {_difficulty},
                  onSelectionChanged: (selection) {
                    setState(() => _difficulty = selection.first);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<WorldScenario>(
            key: ValueKey(_scenario),
            initialValue: _scenario,
            decoration: const InputDecoration(
              labelText: 'Сценарий мира',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
            items: [
              for (final scenario in WorldScenario.values)
                DropdownMenuItem(value: scenario, child: Text(scenario.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _scenario = value);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<sim.GameChallenge>(
            key: ValueKey(_challenge),
            initialValue: _challenge,
            decoration: const InputDecoration(
              labelText: 'Испытание',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
            items: [
              for (final challenge in sim.GameChallenge.values)
                DropdownMenuItem(
                  value: challenge,
                  child: Text(challenge.label),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _challenge = value;
                _horizonDays = value.horizonDays;
              });
            },
          ),
          if (_challenge != sim.GameChallenge.none)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _challenge.description,
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.6),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            key: ValueKey(_horizonDays),
            initialValue: _horizonDays,
            decoration: const InputDecoration(
              labelText: 'Длина партии',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
            items: const [
              DropdownMenuItem(value: 365, child: Text('1 год — 365 дней')),
              DropdownMenuItem(value: 1825, child: Text('5 лет — 1825 дней')),
              DropdownMenuItem(value: 3650, child: Text('10 лет — 3650 дней')),
            ],
            onChanged:
                _challenge == sim.GameChallenge.shortShift ||
                    _challenge == sim.GameChallenge.marathon
                ? null
                : (value) {
                    if (value != null) setState(() => _horizonDays = value);
                  },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _seedController,
            decoration: const InputDecoration(
              labelText: 'Код мира (необязательно)',
              hintText: 'например, 2E7X9K',
              helperText: 'Один и тот же код — один и тот же мир.',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_hasAutosave) ...[
            FilledButton.icon(
              onPressed: _continueGame,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Продолжить'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton.icon(
            onPressed: _openMap,
            icon: const Icon(Icons.public),
            label: const Text('Открыть карту'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openUpdates,
            icon: const Icon(Icons.system_update),
            label: const Text('Обновления'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => showSettingsDialog(context),
            icon: const Icon(Icons.tune),
            label: const Text('Настройки'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => showMetaProgress(
              context,
              onReplaySeed: (code) {
                _seedController.text = code;
                _openMap();
              },
            ),
            icon: const Icon(Icons.emoji_events_outlined),
            label: const Text('История и достижения'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => showAboutGame(context),
            icon: const Icon(Icons.info_outline),
            label: const Text('О игре и кредиты'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.save_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'Сохранения',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                'Автосейв и 3 слота',
                style: TextStyle(
                  color: AppColors.text.withValues(alpha: 0.45),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final slot in SaveRepository.slots)
            _buildSlotTile(
              slot,
              slot < _slotInfos.length ? _slotInfos[slot] : null,
            ),
        ],
      ),
    );
  }

  Widget _buildSlotTile(int slot, SaveSlotInfo? info) {
    final isAutosave = slot == SaveRepository.autosaveSlot;
    final title = isAutosave ? 'Автосохранение' : 'Слот $slot';
    final subtitle = info == null
        ? 'Пусто'
        : '${info.countryName} · день ${info.day + 1} · '
              '${info.date.day}.${info.date.month.toString().padLeft(2, '0')}.${info.date.year}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  isAutosave ? Icons.autorenew : Icons.folder_outlined,
                  size: 16,
                  color: info == null
                      ? AppColors.text.withValues(alpha: 0.3)
                      : const Color(0xFF3D5AFE),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.text.withValues(alpha: 0.45),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (info != null) ...[
            TextButton(
              onPressed: () => _loadSlot(slot),
              child: const Text('Загрузить'),
            ),
            IconButton(
              onPressed: () => _deleteSlot(slot),
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: 'Удалить сохранение',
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

  void _showTutorial() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => TutorialDialog(onFinish: () {}),
    );
  }

  void _showPlan() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Версия ${_version?.name ?? '…'}'),
        content: const SingleChildScrollView(
          child: Text(
            'Сейчас карта — основной игровой экран:\n\n'
            '• 2 089 регионов и 249 стран; малые страны объединены;\n'
            '• тап по своей стране — экономика, по чужой — карточка страны;\n'
            '• налоги, расходы, ВВП, долг, стабильность и ход дня;\n'
            '• дипломатия тратит очки влияния: 5 старт, +3 в день, максимум 12;\n'
            '• торговые соглашения, пакты, экономические и военные союзы;\n'
            '• санкции, осуждение и гуманитарная помощь;\n'
            '• разведка: 4 операции, шансы, провал, утечка и последствия;\n'
            '• война: бои за соседние регионы, оккупация, военный счёт;\n'
            '• армия: резерв, гарнизоны по областям и передислокация;\n'
            '• война на карте: выбор области, стрелка, шансы и подтверждение;\n'
            '• мир: белый мир, репарации, аннексия и капитуляция;\n'
            '• призыв союзников и военная усталость;\n'
            '• стратегия стран: профили, бюджеты, дипломатия и войны;\n'
            '• сложность противников: лёгкая, обычная, сложная;\n'
            '• 80+ событий с выборами и последствиями;\n'
            '• туториал из 6 шагов при старте новой партии;\n'
            '• национальные амбиции и индекс влияния;\n'
            '• место в мире, титул и итоговый экран партии;\n'
            '• поражения, досрочные итоги и sandbox;\n'
            '• вкладка мировых конфликтов: стороны, захваты и потери;\n'
            '• подсветка участников войны на карте;\n'
            '• торговые и военные союзы из любого числа стран;\n'
            '• приглашения, заявки, голосования и подсветка союзов;\n'
            '• вступление в идущие войны лично или всем союзом;\n'
            '• официальные письма с причинами решений;\n'
            '• причины войн и casus belli у каждого конфликта;\n'
            '• морские высадки и экспедиции через союзников;\n'
            '• автоматическое пополнение армии и ручной призыв;\n'
            '• реакция стран на войска у вашей границы и письма с требованием отвода;\n'
            '• осуждение войн странами мира и игроком, санкции за агрессию;\n'
            '• мобилизация проигрывающей стороны и игрока;\n'
            '• требование прекратить войну и мирные планы посредников;\n'
            '• уступка регионов за мир и торговля территориями;\n'
            '• газета важных мировых событий после хода;\n'
            '• флаги стран в выборе, карточках и HUD;\n'
            '• стартовые отношения по реальным союзам и соперничествам;\n'
            '• точные суммы казны и сбалансированные случайные события;\n'
            '• сохранения: автосейв и 3 ручных слота.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            text,
            style: TextStyle(
              color: AppColors.text.withValues(alpha: 0.55),
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
