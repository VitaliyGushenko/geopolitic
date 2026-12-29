import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'features/common/app_colors.dart';
import 'features/start/start_screen.dart';
import 'services/localization/app_strings.dart';
import 'services/settings/app_settings.dart';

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
          home: const StartScreen(),
        );
      },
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
