import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../extensions/build_context_extension.dart';
import '../extensions/iterable_extension.dart';
import '../preferences/enums/font.dart';
import '../preferences/preference_key.dart';
import 'kyoto_palette.dart';

/// Utilities for the application's theme (Kyoto Monograph Light & Sumi-Ink Dark with optional Material You).
class ThemeUtils {
  static final ThemeUtils _singleton = ThemeUtils._internal();

  /// Default constructor.
  factory ThemeUtils() => _singleton;

  ThemeUtils._internal();

  /// Kyoto Monograph primary indigo color.
  final customPrimaryColor = const Color(0xFF1A3353);

  /// Whether the dynamic theming is available on the device.
  late final bool isDynamicThemingAvailable;

  /// Ensures the utility is initialized.
  Future<void> ensureInitialized() async {
    isDynamicThemingAvailable = await DynamicColorPlugin.getCorePalette() != null;
  }

  /// Returns the [ThemeMode] of the application.
  ThemeMode get themeMode {
    final themeMode = ThemeMode.values.byNameOrNull(PreferenceKey.theme.preferenceOrDefault);

    // Reset the malformed preference to its default value
    if (themeMode == null) {
      PreferenceKey.theme.reset();

      return ThemeMode.values.byName(PreferenceKey.theme.defaultValue);
    }

    return themeMode;
  }

  /// Returns the title of the current theme mode.
  String themeModeTitle(BuildContext context) {
    switch (themeMode) {
      case ThemeMode.system:
        return context.l.settings_theme_system;
      case ThemeMode.light:
        return context.l.settings_theme_light;
      case ThemeMode.dark:
        return context.l.settings_theme_dark;
    }
  }

  /// Builds a complete Material 3 theme aligned to [palette] so dialogs, popups, drawers, and bars never leak M3 lavender.
  ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required KyotoPalette palette,
    required Font appFont,
    TextTheme? textTheme,
  }) {
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: palette.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: palette.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: palette.isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      fontFamily: appFont.familyName,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.inkPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        systemOverlayStyle: overlayStyle,
        iconTheme: IconThemeData(color: palette.inkPrimary),
        actionsIconTheme: IconThemeData(color: palette.inkSecondary),
        titleTextStyle: TextStyle(
          fontFamily: appFont.familyName,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: palette.inkPrimary,
          letterSpacing: 0.4,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: palette.isDark ? 0.45 : 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.pinnedHairline, width: 1),
        ),
        textStyle: TextStyle(fontFamily: appFont.familyName, fontSize: 14, color: palette.inkPrimary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.pinnedHairline, width: 1),
        ),
        titleTextStyle: TextStyle(
          fontFamily: appFont.familyName,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: palette.inkPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: appFont.familyName,
          fontSize: 14,
          height: 1.5,
          color: palette.inkSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: palette.surfaceElevated,
        showDragHandle: true,
        dragHandleColor: palette.pinnedHairline,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: palette.pinnedHairline, width: 0.8),
        ),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: palette.drawerSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.drawerActive,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);

          return TextStyle(
            fontFamily: appFont.familyName,
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? palette.indigo : palette.inkPrimary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);

          return IconThemeData(color: selected ? palette.indigo : palette.inkSecondary, size: 21);
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.isDark ? palette.pinnedContainer : palette.indigo,
        contentTextStyle: TextStyle(
          fontFamily: appFont.familyName,
          fontSize: 13.5,
          color: palette.isDark ? palette.inkPrimary : palette.onIndigo,
        ),
        actionTextColor: palette.isDark ? palette.indigo : const Color(0xFFF5D4A0),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      searchViewTheme: SearchViewThemeData(
        backgroundColor: palette.canvas,
        surfaceTintColor: Colors.transparent,
        dividerColor: palette.hairline,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.indigo,
        foregroundColor: palette.onIndigo,
        elevation: 4,
        shape: const StadiumBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.indigo,
          foregroundColor: palette.onIndigo,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.indigo,
          side: BorderSide(color: palette.pinnedHairline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.indigo,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.hairline, thickness: 1, space: 1),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3.5)),
        side: BorderSide(color: palette.inkMuted, width: 1.4),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.indigo;
          }

          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(palette.onIndigo),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.onIndigo;
          }

          return palette.isDark ? palette.inkSecondary : palette.surfaceElevated;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.indigo;
          }

          return palette.pinnedHairline;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      cardTheme: CardThemeData(
        color: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(iconColor: palette.indigo, textColor: palette.inkPrimary),
    );
  }

  /// Returns the light theme (Kyoto Monograph Washi default, optional Material You).
  ThemeData getLightTheme(ColorScheme? lightDynamicColorScheme, bool dynamicTheming, Font appFont) {
    if (dynamicTheming && lightDynamicColorScheme != null) {
      final dynamicPalette = KyotoPalette.light.copyWith(
        canvas: lightDynamicColorScheme.surface,
        surfaceElevated: lightDynamicColorScheme.surfaceContainerLow,
        pinnedContainer: lightDynamicColorScheme.surfaceContainerHigh,
        toolbarSurface: lightDynamicColorScheme.surfaceContainer,
        drawerSurface: lightDynamicColorScheme.surfaceContainerLow,
        drawerActive: lightDynamicColorScheme.secondaryContainer,
        indigo: lightDynamicColorScheme.primary,
        onIndigo: lightDynamicColorScheme.onPrimary,
      );

      return _buildTheme(colorScheme: lightDynamicColorScheme, palette: dynamicPalette, appFont: appFont);
    }

    const p = KyotoPalette.light;
    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: p.indigo,
      onPrimary: p.onIndigo,
      primaryContainer: p.drawerActive,
      onPrimaryContainer: p.indigo,
      secondary: p.vermilion,
      onSecondary: const Color(0xFFFAF7F0),
      secondaryContainer: p.pinnedContainer,
      onSecondaryContainer: p.inkPrimary,
      tertiary: const Color(0xFF0F766E),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE2F1EE),
      onTertiaryContainer: const Color(0xFF0F4C46),
      error: p.vermilion,
      onError: Colors.white,
      errorContainer: const Color(0xFFFCE4E2),
      onErrorContainer: const Color(0xFF7D1D18),
      surface: p.canvas,
      onSurface: p.inkPrimary,
      onSurfaceVariant: p.inkSecondary,
      outline: p.pinnedHairline,
      outlineVariant: p.hairline,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: const Color(0xFF24211D),
      onInverseSurface: p.canvas,
      inversePrimary: const Color(0xFF9AB7DB),
      surfaceDim: const Color(0xFFEAE3D5),
      surfaceBright: const Color(0xFFFCFBF7),
      surfaceContainerLowest: const Color(0xFFFCFBF7),
      surfaceContainerLow: p.surfaceElevated,
      surfaceContainer: p.toolbarSurface,
      surfaceContainerHigh: p.pinnedContainer,
      surfaceContainerHighest: p.drawerActive,
    );

    return _buildTheme(colorScheme: colorScheme, palette: p, appFont: appFont);
  }

  /// Returns the dark theme (Kyoto Sumi-Ink default, Pure Black & optional Material You).
  ThemeData getDarkTheme(
    ColorScheme? darkDynamicColorScheme,
    bool dynamicTheming,
    bool blackTheming,
    Font appFont,
    bool whiteTextDarkMode,
  ) {
    final textTheme = whiteTextDarkMode
        ? Typography().white.apply(bodyColor: Colors.white, displayColor: Colors.white)
        : null;

    if (dynamicTheming && darkDynamicColorScheme != null) {
      final scheme = blackTheming ? darkDynamicColorScheme.copyWith(surface: Colors.black) : darkDynamicColorScheme;
      final dynamicPalette = (blackTheming ? KyotoPalette.black : KyotoPalette.dark).copyWith(
        canvas: scheme.surface,
        indigo: scheme.primary,
        onIndigo: scheme.onPrimary,
      );

      return _buildTheme(colorScheme: scheme, palette: dynamicPalette, appFont: appFont, textTheme: textTheme);
    }

    final p = blackTheming ? KyotoPalette.black : KyotoPalette.dark;
    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: p.indigo,
      onPrimary: p.onIndigo,
      primaryContainer: const Color(0xFF23354C),
      onPrimaryContainer: const Color(0xFFD6E4F5),
      secondary: p.vermilion,
      onSecondary: const Color(0xFF2B0E0C),
      secondaryContainer: p.pinnedContainer,
      onSecondaryContainer: p.inkPrimary,
      tertiary: const Color(0xFF5EEAD4),
      onTertiary: const Color(0xFF0A2E2A),
      tertiaryContainer: const Color(0xFF1A3A35),
      onTertiaryContainer: const Color(0xFFB5F2E8),
      error: p.vermilion,
      onError: const Color(0xFF2E0B09),
      errorContainer: const Color(0xFF4B1F1C),
      onErrorContainer: const Color(0xFFFFDAD6),
      surface: p.canvas,
      onSurface: p.inkPrimary,
      onSurfaceVariant: p.inkSecondary,
      outline: p.pinnedHairline,
      outlineVariant: p.hairline,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: const Color(0xFFF3EFE6),
      onInverseSurface: const Color(0xFF191714),
      inversePrimary: const Color(0xFF1A3353),
      surfaceDim: p.canvas,
      surfaceBright: const Color(0xFF2F2B25),
      surfaceContainerLowest: p.canvas,
      surfaceContainerLow: p.toolbarSurface,
      surfaceContainer: p.surfaceElevated,
      surfaceContainerHigh: p.pinnedContainer,
      surfaceContainerHighest: p.drawerActive,
    );

    return _buildTheme(colorScheme: colorScheme, palette: p, appFont: appFont, textTheme: textTheme);
  }
}
