import 'package:flutter/material.dart';

/// Semantic color & surface tokens for the Kyoto Monograph (京都文库 · 方案 H) design system.
@immutable
class KyotoPalette extends ThemeExtension<KyotoPalette> {
  /// Creates a Kyoto Monograph color palette.
  const KyotoPalette({
    required this.canvas,
    required this.surfaceElevated,
    required this.pinnedContainer,
    required this.toolbarSurface,
    required this.drawerSurface,
    required this.drawerActive,
    required this.indigo,
    required this.onIndigo,
    required this.vermilion,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.mastheadRule,
    required this.hairline,
    required this.pinnedHairline,
    required this.lockPillBg,
    required this.isDark,
  });

  /// Kyoto Washi Daylight palette (`#F7F4EC` paper + `#1A3353` indigo + `#C83E35` vermilion seal).
  static const KyotoPalette light = KyotoPalette(
    canvas: Color(0xFFF7F4EC),
    surfaceElevated: Color(0xFFFAF8F2),
    pinnedContainer: Color(0xFFEFEAE0),
    toolbarSurface: Color(0xFFF3EFE5),
    drawerSurface: Color(0xFFF5F1E8),
    drawerActive: Color(0xFFE6DFD0),
    indigo: Color(0xFF1A3353),
    onIndigo: Color(0xFFFAF7F0),
    vermilion: Color(0xFFC83E35),
    inkPrimary: Color(0xFF191714),
    inkSecondary: Color(0xFF595247),
    inkMuted: Color(0xFF8A8073),
    mastheadRule: Color(0xFF24211D),
    hairline: Color(0xFFE4DEC9),
    pinnedHairline: Color(0xFFDCD4C3),
    lockPillBg: Color(0xFFECE6DA),
    isDark: false,
  );

  /// Kyoto Sumi-Ink Nocturnal palette (`#161513` sumi charcoal + `#8FAFD4` slate indigo + `#E06259` seal).
  static const KyotoPalette dark = KyotoPalette(
    canvas: Color(0xFF161513),
    surfaceElevated: Color(0xFF1F1D1A),
    pinnedContainer: Color(0xFF23201B),
    toolbarSurface: Color(0xFF1C1A17),
    drawerSurface: Color(0xFF1A1816),
    drawerActive: Color(0xFF2B2721),
    indigo: Color(0xFF8FAFD4),
    onIndigo: Color(0xFF121821),
    vermilion: Color(0xFFE06259),
    inkPrimary: Color(0xFFF3EFE6),
    inkSecondary: Color(0xFFB3AAA0),
    inkMuted: Color(0xFF827A70),
    mastheadRule: Color(0xFF443E37),
    hairline: Color(0xFF2D2924),
    pinnedHairline: Color(0xFF3A352E),
    lockPillBg: Color(0xFF2A2620),
    isDark: true,
  );

  /// Pure OLED black variant of Kyoto Sumi-Ink.
  static const KyotoPalette black = KyotoPalette(
    canvas: Color(0xFF000000),
    surfaceElevated: Color(0xFF141311),
    pinnedContainer: Color(0xFF181613),
    toolbarSurface: Color(0xFF12110F),
    drawerSurface: Color(0xFF100F0D),
    drawerActive: Color(0xFF23201B),
    indigo: Color(0xFF8FAFD4),
    onIndigo: Color(0xFF121821),
    vermilion: Color(0xFFE06259),
    inkPrimary: Color(0xFFF6F2EA),
    inkSecondary: Color(0xFFB9B0A6),
    inkMuted: Color(0xFF857D73),
    mastheadRule: Color(0xFF3A352E),
    hairline: Color(0xFF24211D),
    pinnedHairline: Color(0xFF332E28),
    lockPillBg: Color(0xFF211E1A),
    isDark: true,
  );

  /// Main page paper/sumi canvas.
  final Color canvas;

  /// Elevated dialog/menu/card surface.
  final Color surfaceElevated;

  /// Warm sand pinned-index callout surface.
  final Color pinnedContainer;

  /// Editor toolbar and live stats bar surface.
  final Color toolbarSurface;

  /// Side navigation drawer surface.
  final Color drawerSurface;

  /// Side navigation selected pill fill.
  final Color drawerActive;

  /// Primary Kyoto Indigo accent.
  final Color indigo;

  /// Foreground ink on [indigo].
  final Color onIndigo;

  /// Iconic Vermilion Hanko seal & pin accent.
  final Color vermilion;

  /// Primary reading ink.
  final Color inkPrimary;

  /// Secondary body preview ink.
  final Color inkSecondary;

  /// Muted timestamp & metadata ink.
  final Color inkMuted;

  /// Strong editorial header rule below masthead.
  final Color mastheadRule;

  /// Subtle ruled entry hairline divider.
  final Color hairline;

  /// Inner hairline divider inside the pinned index callout.
  final Color pinnedHairline;

  /// Recessed neutral pill surface for locked private notes.
  final Color lockPillBg;

  /// Whether this palette is dark.
  final bool isDark;

  /// Resolves the active [KyotoPalette] from [context].
  static KyotoPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<KyotoPalette>();
    if (ext != null) {
      return ext;
    }

    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  KyotoPalette copyWith({
    Color? canvas,
    Color? surfaceElevated,
    Color? pinnedContainer,
    Color? toolbarSurface,
    Color? drawerSurface,
    Color? drawerActive,
    Color? indigo,
    Color? onIndigo,
    Color? vermilion,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? mastheadRule,
    Color? hairline,
    Color? pinnedHairline,
    Color? lockPillBg,
    bool? isDark,
  }) {
    return KyotoPalette(
      canvas: canvas ?? this.canvas,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      pinnedContainer: pinnedContainer ?? this.pinnedContainer,
      toolbarSurface: toolbarSurface ?? this.toolbarSurface,
      drawerSurface: drawerSurface ?? this.drawerSurface,
      drawerActive: drawerActive ?? this.drawerActive,
      indigo: indigo ?? this.indigo,
      onIndigo: onIndigo ?? this.onIndigo,
      vermilion: vermilion ?? this.vermilion,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      mastheadRule: mastheadRule ?? this.mastheadRule,
      hairline: hairline ?? this.hairline,
      pinnedHairline: pinnedHairline ?? this.pinnedHairline,
      lockPillBg: lockPillBg ?? this.lockPillBg,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  KyotoPalette lerp(ThemeExtension<KyotoPalette>? other, double t) {
    if (other is! KyotoPalette) {
      return this;
    }

    return KyotoPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      pinnedContainer: Color.lerp(pinnedContainer, other.pinnedContainer, t)!,
      toolbarSurface: Color.lerp(toolbarSurface, other.toolbarSurface, t)!,
      drawerSurface: Color.lerp(drawerSurface, other.drawerSurface, t)!,
      drawerActive: Color.lerp(drawerActive, other.drawerActive, t)!,
      indigo: Color.lerp(indigo, other.indigo, t)!,
      onIndigo: Color.lerp(onIndigo, other.onIndigo, t)!,
      vermilion: Color.lerp(vermilion, other.vermilion, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      mastheadRule: Color.lerp(mastheadRule, other.mastheadRule, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      pinnedHairline: Color.lerp(pinnedHairline, other.pinnedHairline, t)!,
      lockPillBg: Color.lerp(lockPillBg, other.lockPillBg, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}
