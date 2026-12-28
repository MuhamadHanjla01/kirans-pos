import 'package:flutter/material.dart';

enum PosThemeId {
  executive,
  midnight,
  oceanic,
  emeraldSage,
  sunset,
  royal,
  crimson,
  nordic,
  golden,
  tealHarbor,
  cyber,
  forest,
  cobalt,
  roseQuartz,
  warmTerracotta,
  mintBreeze,
  deepNight,
  lavender,
  charcoal,
  electric,
}

@immutable
class PosThemePalette extends ThemeExtension<PosThemePalette> {
  const PosThemePalette({
    required this.id,
    required this.name,
    required this.isDark,
    required this.canvas,
    required this.frameBackdrop,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.divider,
    required this.pillTrack,
    required this.primary,
    required this.primaryDeep,
    required this.primaryBright,
    required this.accentSoft,
    required this.accentSoftText,
    required this.chartLineStart,
    required this.chartLine,
    required this.chartLineEnd,
    required this.heroColors,
    required this.heroForeground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.slateSoft,
    required this.slateIcon,
    required this.blueSoft,
    required this.blueIcon,
    required this.amberSoft,
    required this.amberIcon,
    required this.fabIconColor,
    required this.activePillTextColor,
  });

  final PosThemeId id;
  final String name;
  final bool isDark;

  final Color canvas;
  final Color frameBackdrop;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color divider;
  final Color pillTrack;

  final Color primary;
  final Color primaryDeep;
  final Color primaryBright;
  final Color accentSoft;
  final Color accentSoftText;

  final Color chartLineStart;
  final Color chartLine;
  final Color chartLineEnd;

  final List<Color> heroColors;
  final Color heroForeground;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  final Color slateSoft;
  final Color slateIcon;
  final Color blueSoft;
  final Color blueIcon;
  final Color amberSoft;
  final Color amberIcon;

  final Color fabIconColor;
  final Color activePillTextColor;

  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: heroColors,
        stops: heroColors.length == 3 ? const [0.0, 0.55, 1.0] : null,
      );

  Color get heroMutedForeground => heroForeground.withValues(alpha: 0.78);
  Color get heroOverlay => heroForeground.withValues(alpha: 0.14);
  Color get heroArcOverlay => heroForeground.withValues(alpha: 0.08);

  Color get navOutline => border;
  Color get navShadow =>
      isDark ? const Color(0x66000000) : primaryDeep.withValues(alpha: 0.12);

  List<BoxShadow> get cardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ]
      : [
          BoxShadow(
            color: primaryDeep.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          const BoxShadow(
            color: Color(0x06000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ];

  List<BoxShadow> get heroShadow => [
        BoxShadow(
          color: heroColors.first.withValues(alpha: isDark ? 0.30 : 0.28),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: heroColors.last.withValues(alpha: 0.16),
          blurRadius: 6,
          offset: const Offset(0, 3),
        ),
      ];

  List<BoxShadow> get circularButtonShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ]
      : [
          BoxShadow(
            color: primaryDeep.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ];

  List<BoxShadow> get fabShadow => [
        BoxShadow(
          color: primary.withValues(alpha: isDark ? 0.42 : 0.32),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  @override
  PosThemePalette copyWith({PosThemeId? id}) => this;

  @override
  PosThemePalette lerp(covariant ThemeExtension<PosThemePalette>? other, double t) {
    if (other is! PosThemePalette) return this;
    return t < 0.5 ? this : other;
  }
}

PosThemePalette _light({
  required PosThemeId id,
  required String name,
  required Color canvas,
  required Color frameBackdrop,
  required Color border,
  required Color primary,
  required Color primaryDeep,
  required Color primaryBright,
  required Color accentSoft,
  required List<Color> heroColors,
  Color heroForeground = Colors.white,
  Color fabIconColor = Colors.white,
  Color activePillTextColor = Colors.white,
}) {
  return PosThemePalette(
    id: id,
    name: name,
    isDark: false,
    canvas: canvas,
    frameBackdrop: frameBackdrop,
    surface: const Color(0xFFFFFFFF),
    surfaceSubtle: Color.lerp(canvas, Colors.white, 0.5)!,
    border: border,
    divider: Color.lerp(border, Colors.white, 0.42)!,
    pillTrack: Color.lerp(canvas, border, 0.55)!,
    primary: primary,
    primaryDeep: primaryDeep,
    primaryBright: primaryBright,
    accentSoft: accentSoft,
    accentSoftText: primary,
    chartLineStart: primaryDeep,
    chartLine: primaryBright,
    chartLineEnd: Color.lerp(primaryBright, Colors.white, 0.22)!,
    heroColors: heroColors,
    heroForeground: heroForeground,
    textPrimary: const Color(0xFF132227),
    textSecondary: const Color(0xFF5D6E73),
    textTertiary: const Color(0xFF8E9FA4),
    slateSoft: const Color(0xFFEEF3F7),
    slateIcon: const Color(0xFF3A4D56),
    blueSoft: const Color(0xFFE6F2FE),
    blueIcon: const Color(0xFF1E70B8),
    amberSoft: const Color(0xFFFDF1E1),
    amberIcon: const Color(0xFFC07820),
    fabIconColor: fabIconColor,
    activePillTextColor: activePillTextColor,
  );
}

PosThemePalette _dark({
  required PosThemeId id,
  required String name,
  required Color canvas,
  required Color surface,
  required Color border,
  required Color primary,
  required Color primaryDeep,
  required Color primaryBright,
  required List<Color> heroColors,
  required Color heroForeground,
  Color fabIconColor = const Color(0xFF0C120E),
  Color activePillTextColor = const Color(0xFF0C120E),
}) {
  return PosThemePalette(
    id: id,
    name: name,
    isDark: true,
    canvas: canvas,
    frameBackdrop: Color.lerp(canvas, Colors.black, 0.45)!,
    surface: surface,
    surfaceSubtle: Color.lerp(surface, Colors.white, 0.04)!,
    border: border,
    divider: border.withValues(alpha: 0.72),
    pillTrack: Color.lerp(surface, Colors.white, 0.06)!,
    primary: primary,
    primaryDeep: primaryDeep,
    primaryBright: primaryBright,
    accentSoft: primary.withValues(alpha: 0.18),
    accentSoftText: primaryBright,
    chartLineStart: primaryDeep,
    chartLine: primary,
    chartLineEnd: primaryBright,
    heroColors: heroColors,
    heroForeground: heroForeground,
    textPrimary: const Color(0xFFF2F6F8),
    textSecondary: const Color(0xFFA0AEB6),
    textTertiary: const Color(0xFF6E7D86),
    slateSoft: const Color(0xFF1E2936),
    slateIcon: const Color(0xFFB4C4D1),
    blueSoft: const Color(0xFF16273B),
    blueIcon: const Color(0xFF60A5FA),
    amberSoft: const Color(0xFF332612),
    amberIcon: const Color(0xFFFBBF24),
    fabIconColor: fabIconColor,
    activePillTextColor: activePillTextColor,
  );
}

/// Complete catalog of 20 Kiran's POS themes matching the uploaded theme sheet.
final List<PosThemePalette> kPosThemes = [
  // Row 1
  _light(
    id: PosThemeId.executive,
    name: 'Executive',
    canvas: const Color(0xFFF3F4FA),
    frameBackdrop: const Color(0xFFE4E7F4),
    border: const Color(0xFFE1E5F2),
    primary: const Color(0xFF312E81),
    primaryDeep: const Color(0xFF1E1B4B),
    primaryBright: const Color(0xFF4F46E5),
    accentSoft: const Color(0xFFE0E7FF),
    heroColors: const [Color(0xFF1E295A), Color(0xFF312E81), Color(0xFF4338CA)],
  ),
  _dark(
    id: PosThemeId.midnight,
    name: 'Midnight',
    canvas: const Color(0xFF0A0F1A),
    surface: const Color(0xFF121A29),
    border: const Color(0xFF212D42),
    primary: const Color(0xFF84CC16),
    primaryDeep: const Color(0xFF4D7C0F),
    primaryBright: const Color(0xFFA3E635),
    heroColors: const [Color(0xFFA3E635), Color(0xFF84CC16), Color(0xFF4D7C0F)],
    heroForeground: const Color(0xFF0F172A),
  ),
  _light(
    id: PosThemeId.oceanic,
    name: 'Oceanic',
    canvas: const Color(0xFFF0F7FD),
    frameBackdrop: const Color(0xFFDFEEFA),
    border: const Color(0xFFD9EAF7),
    primary: const Color(0xFF0369A1),
    primaryDeep: const Color(0xFF0C4A6E),
    primaryBright: const Color(0xFF0284C7),
    accentSoft: const Color(0xFFDDF1FC),
    heroColors: const [Color(0xFF0284C7), Color(0xFF0369A1), Color(0xFF0C4A6E)],
  ),
  _light(
    id: PosThemeId.emeraldSage,
    name: 'Emerald Sage',
    canvas: const Color(0xFFF1FAF5),
    frameBackdrop: const Color(0xFFE5F2EB),
    border: const Color(0xFFE0EFE7),
    primary: const Color(0xFF065E45),
    primaryDeep: const Color(0xFF054A37),
    primaryBright: const Color(0xFF079A6B),
    accentSoft: const Color(0xFFDCF5EA),
    heroColors: const [Color(0xFF0A6B4F), Color(0xFF065A43), Color(0xFF044433)],
  ),
  _light(
    id: PosThemeId.sunset,
    name: 'Sunset',
    canvas: const Color(0xFFFFF6F0),
    frameBackdrop: const Color(0xFFFCE9DD),
    border: const Color(0xFFF5E1D5),
    primary: const Color(0xFFC2410C),
    primaryDeep: const Color(0xFF7C2D12),
    primaryBright: const Color(0xFFEA580C),
    accentSoft: const Color(0xFFFFE6D5),
    heroColors: const [Color(0xFFDC2626), Color(0xFFC2410C), Color(0xFF9A3412)],
  ),

  // Row 2
  _light(
    id: PosThemeId.royal,
    name: 'Royal',
    canvas: const Color(0xFFF8F3FC),
    frameBackdrop: const Color(0xFFEDE2F7),
    border: const Color(0xFFEADDF5),
    primary: const Color(0xFF7E22CE),
    primaryDeep: const Color(0xFF581C87),
    primaryBright: const Color(0xFF9333EA),
    accentSoft: const Color(0xFFF3E8FF),
    heroColors: const [Color(0xFFA21CAF), Color(0xFF7E22CE), Color(0xFF581C87)],
  ),
  _light(
    id: PosThemeId.crimson,
    name: 'Crimson',
    canvas: const Color(0xFFFDF2F4),
    frameBackdrop: const Color(0xFFF9E1E6),
    border: const Color(0xFFF5DCE1),
    primary: const Color(0xFFBE123C),
    primaryDeep: const Color(0xFF881337),
    primaryBright: const Color(0xFFE11D48),
    accentSoft: const Color(0xFFFFE4E6),
    heroColors: const [Color(0xFFE11D48), Color(0xFFBE123C), Color(0xFF881337)],
  ),
  _light(
    id: PosThemeId.nordic,
    name: 'Nordic',
    canvas: const Color(0xFFF2F5F7),
    frameBackdrop: const Color(0xFFE2E8EC),
    border: const Color(0xFFDFE6EC),
    primary: const Color(0xFF334155),
    primaryDeep: const Color(0xFF0F172A),
    primaryBright: const Color(0xFF475569),
    accentSoft: const Color(0xFFE2E8F0),
    heroColors: const [Color(0xFF475569), Color(0xFF334155), Color(0xFF0F172A)],
  ),
  _light(
    id: PosThemeId.golden,
    name: 'Golden',
    canvas: const Color(0xFFFCF7EB),
    frameBackdrop: const Color(0xFFF5EAD0),
    border: const Color(0xFFF0E3C6),
    primary: const Color(0xFF92400E),
    primaryDeep: const Color(0xFF713F12),
    primaryBright: const Color(0xFFB45309),
    accentSoft: const Color(0xFFFEF3C7),
    heroColors: const [Color(0xFFB45309), Color(0xFF854D0E), Color(0xFF5C3409)],
  ),
  _light(
    id: PosThemeId.tealHarbor,
    name: 'Teal Harbor',
    canvas: const Color(0xFFEFF9F8),
    frameBackdrop: const Color(0xFFDBEFED),
    border: const Color(0xFFD6EAE8),
    primary: const Color(0xFF0F766E),
    primaryDeep: const Color(0xFF134E4A),
    primaryBright: const Color(0xFF0D9488),
    accentSoft: const Color(0xFFCCFBF1),
    heroColors: const [Color(0xFF0D9488), Color(0xFF0F766E), Color(0xFF115E59)],
  ),

  // Row 3
  _dark(
    id: PosThemeId.cyber,
    name: 'Cyber',
    canvas: const Color(0xFF0E0D14),
    surface: const Color(0xFF181622),
    border: const Color(0xFF2B263D),
    primary: const Color(0xFFA855F7),
    primaryDeep: const Color(0xFF7E22CE),
    primaryBright: const Color(0xFFC084FC),
    heroColors: const [Color(0xFFA3E635), Color(0xFF4D7C0F), Color(0xFF3B0764)],
    heroForeground: const Color(0xFFFFFFFF),
    fabIconColor: Colors.white,
    activePillTextColor: Colors.white,
  ),
  _dark(
    id: PosThemeId.forest,
    name: 'Forest',
    canvas: const Color(0xFF0B110D),
    surface: const Color(0xFF131C15),
    border: const Color(0xFF223026),
    primary: const Color(0xFF84CC16),
    primaryDeep: const Color(0xFF4D7C0F),
    primaryBright: const Color(0xFFBEF264),
    heroColors: const [Color(0xFFBEF264), Color(0xFF84CC16), Color(0xFF4D7C0F)],
    heroForeground: const Color(0xFF0C1A0E),
  ),
  _light(
    id: PosThemeId.cobalt,
    name: 'Cobalt',
    canvas: const Color(0xFFF1F5FD),
    frameBackdrop: const Color(0xFFDFE8FA),
    border: const Color(0xFFDCE5F7),
    primary: const Color(0xFF1D4ED8),
    primaryDeep: const Color(0xFF1E3A8A),
    primaryBright: const Color(0xFF2563EB),
    accentSoft: const Color(0xFFDBEAFE),
    heroColors: const [Color(0xFF2563EB), Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
  ),
  _light(
    id: PosThemeId.roseQuartz,
    name: 'Rose Quartz',
    canvas: const Color(0xFFFDF2F7),
    frameBackdrop: const Color(0xFFF8E0EC),
    border: const Color(0xFFF3DAE7),
    primary: const Color(0xFF9D174D),
    primaryDeep: const Color(0xFF701A3C),
    primaryBright: const Color(0xFFDB2777),
    accentSoft: const Color(0xFFFCE7F3),
    heroColors: const [Color(0xFFDB2777), Color(0xFF9D174D), Color(0xFF6B1037)],
  ),
  _light(
    id: PosThemeId.warmTerracotta,
    name: 'Warm Terracotta',
    canvas: const Color(0xFFFBF4F0),
    frameBackdrop: const Color(0xFFF4E4DA),
    border: const Color(0xFFEFDDD3),
    primary: const Color(0xFF9A3412),
    primaryDeep: const Color(0xFF6C240C),
    primaryBright: const Color(0xFFC2410C),
    accentSoft: const Color(0xFFFFEDD5),
    heroColors: const [Color(0xFFC2410C), Color(0xFF9A3412), Color(0xFF7C2D12)],
  ),

  // Row 4
  _light(
    id: PosThemeId.mintBreeze,
    name: 'Mint Breeze',
    canvas: const Color(0xFFEEFBF7),
    frameBackdrop: const Color(0xFFDBF4EC),
    border: const Color(0xFFD4EFE6),
    primary: const Color(0xFF047857),
    primaryDeep: const Color(0xFF065F46),
    primaryBright: const Color(0xFF10B981),
    accentSoft: const Color(0xFFD1FAE5),
    heroColors: const [Color(0xFF34D399), Color(0xFF10B981), Color(0xFF047857)],
  ),
  _dark(
    id: PosThemeId.deepNight,
    name: 'Deep Night',
    canvas: const Color(0xFF0B101B),
    surface: const Color(0xFF131A29),
    border: const Color(0xFF232F46),
    primary: const Color(0xFFFACC15),
    primaryDeep: const Color(0xFFA16207),
    primaryBright: const Color(0xFFFDE047),
    heroColors: const [Color(0xFFFDE047), Color(0xFFFACC15), Color(0xFFCA8A04)],
    heroForeground: const Color(0xFF1B1500),
    fabIconColor: const Color(0xFF1B1500),
    activePillTextColor: const Color(0xFF1B1500),
  ),
  _light(
    id: PosThemeId.lavender,
    name: 'Lavender',
    canvas: const Color(0xFFF5F3FF),
    frameBackdrop: const Color(0xFFE9E4FD),
    border: const Color(0xFFE4DDF9),
    primary: const Color(0xFF6D28D9),
    primaryDeep: const Color(0xFF4C1D95),
    primaryBright: const Color(0xFF7C3AED),
    accentSoft: const Color(0xFFEDE9FE),
    heroColors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9), Color(0xFF4C1D95)],
  ),
  _light(
    id: PosThemeId.charcoal,
    name: 'Charcoal',
    canvas: const Color(0xFFF4F4F5),
    frameBackdrop: const Color(0xFFE4E4E7),
    border: const Color(0xFFE2E2E6),
    primary: const Color(0xFF27272A),
    primaryDeep: const Color(0xFF09090B),
    primaryBright: const Color(0xFF3F3F46),
    accentSoft: const Color(0xFFE4E4E7),
    heroColors: const [Color(0xFF3F3F46), Color(0xFF27272A), Color(0xFF09090B)],
  ),
  _dark(
    id: PosThemeId.electric,
    name: 'Electric',
    canvas: const Color(0xFF08101E),
    surface: const Color(0xFF101C31),
    border: const Color(0xFF1E3252),
    primary: const Color(0xFF38BDF8),
    primaryDeep: const Color(0xFF0369A1),
    primaryBright: const Color(0xFF7DD3FC),
    heroColors: const [Color(0xFF2563EB), Color(0xFF0369A1), Color(0xFF0E7490)],
    heroForeground: Colors.white,
    fabIconColor: const Color(0xFF061322),
    activePillTextColor: const Color(0xFF061322),
  ),
];

final PosThemePalette kDefaultPosTheme = kPosThemes.firstWhere(
  (t) => t.id == PosThemeId.nordic,
);

PosThemePalette findPosTheme(PosThemeId id) =>
    kPosThemes.firstWhere((t) => t.id == id, orElse: () => kDefaultPosTheme);

extension PosThemeContext on BuildContext {
  PosThemePalette get posTheme =>
      Theme.of(this).extension<PosThemePalette>() ?? kDefaultPosTheme;
}

abstract final class PosTypography {
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle title(
    BuildContext context, {
    double size = 18,
    FontWeight weight = FontWeight.w700,
    Color? color,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: -0.25,
      color: color ?? context.posTheme.textPrimary,
      height: 1.25,
    );
  }

  static TextStyle number(
    BuildContext context, {
    double size = 22,
    FontWeight weight = FontWeight.w800,
    Color? color,
    double letterSpacing = -0.4,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color ?? context.posTheme.textPrimary,
      letterSpacing: letterSpacing,
      fontFeatures: tabular,
      height: 1.15,
    );
  }
}

ThemeData buildPosThemeData(PosThemePalette palette) {
  final brightness = palette.isDark ? Brightness.dark : Brightness.light;
  final colorScheme = ColorScheme.fromSeed(
    seedColor: palette.primary,
    primary: palette.primary,
    secondary: palette.primaryBright,
    surface: palette.surface,
    onSurface: palette.textPrimary,
    brightness: brightness,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.canvas,
    splashFactory: InkSparkle.splashFactory,
    extensions: [palette],
    drawerTheme: DrawerThemeData(
      backgroundColor: palette.canvas,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: palette.textPrimary,
        letterSpacing: -0.25,
      ),
      iconTheme: IconThemeData(color: palette.textPrimary),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: palette.textSecondary,
      textColor: palette.textPrimary,
    ),
    dividerTheme: DividerThemeData(
      color: palette.divider,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.isDark ? palette.surface : palette.primaryDeep,
      contentTextStyle: TextStyle(
        color: palette.isDark ? palette.textPrimary : Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(palette.surface),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      hintStyle: TextStyle(
        color: palette.textTertiary,
        fontSize: 14,
      ),
      labelStyle: TextStyle(
        color: palette.textSecondary,
        fontSize: 13.5,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: palette.primaryBright,
          width: 1.5,
        ),
      ),
    ),
  );
}
