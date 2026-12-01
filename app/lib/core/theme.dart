import 'package:flutter/material.dart';

/// Satu preset tema: warna aksen, latar terang/gelap, dan gradasi brand halus.
class AppThemePreset {
  final String id;
  final Color seed;
  final Color accentDeep;
  final Color lightBackground;
  final Color lightSurface;
  final Color lightSurfaceAlt;
  final Color darkBackground;
  final Color darkSurface;
  final Color darkSurfaceAlt;
  final Color lightLine;
  final Color darkLine;
  final List<Color> gradient;

  const AppThemePreset({
    required this.id,
    required this.seed,
    required this.accentDeep,
    required this.lightBackground,
    required this.lightSurface,
    required this.lightSurfaceAlt,
    required this.darkBackground,
    required this.darkSurface,
    required this.darkSurfaceAlt,
    required this.lightLine,
    required this.darkLine,
    required this.gradient,
  });

  LinearGradient get brandGradient => LinearGradient(
        colors: gradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
}

/// Palet profesional bersih bergaya TransGood:
/// Light default (#F4F4F5 / #FFFFFF / #18181B) + aksen Teal (#00A19A) & Crimson (#E30A16).
abstract final class Palette {
  static const teal = Color(0xFF00A19A);
  static const tealDeep = Color(0xFF007A74);
  static const crimson = Color(0xFFE30A16);
  static const transitBlue = Color(0xFF0275C4);
  static const amber = Color(0xFFEA580C);

  // Alias kompatibilitas lintas layar agar seluruh komponen seragam bergaya TransGood
  static const momoPink = crimson;
  static const momoPinkDeep = Color(0xFFB91C1C);
  static const momoCyan = teal;
  static const momoBgDark = Color(0xFF0F0F12);
  static const momoSurfaceDark = Color(0xFF18181C);
  static const momoSurfaceAltDark = Color(0xFF24242A);
  static const momoLineDark = Color(0xFF2E2E36);

  static const cream = Color(0xFFF4F4F5);
  static const creamSoft = Color(0xFFFFFFFF);
  static const creamDeep = Color(0xFFE7E7EC);
  static const ink = Color(0xFF18181B);
  static const inkSoft = Color(0xFF71717A);
  static const tangerine = teal;
  static const tangerineDeep = tealDeep;
  static const pine = teal;
  static const rose = crimson;
  static const inkDeep = Color(0xFF0F0F12);
  static const surfaceDark = Color(0xFF18181C);
  static const surfaceDarkAlt = Color(0xFF24242A);
  static const neoYellow = Color(0xFFFEF3C7);
  static const neoBlue = Color(0xFFE0F2FE);
  static const neoGreen = Color(0xFFDCFCE7);
  static const neoPink = Color(0xFFFEE2E2);
  static const neoBorder = Color(0xFFE4E4E7);
  static const mint = Color(0xFF0D9488);
  static const lavender = Color(0xFF6366F1);
  static const sky = transitBlue;
  static const peach = Color(0xFFEA580C);
  static const lineLight = Color(0xFFE4E4E7);
  static const lineDark = Color(0xFF2B2B33);

  /// Preset yang sedang aktif. Diubah dari pengaturan lalu dibaca oleh ThemeData.
  static AppThemePreset themePreset = AppThemes.momo;

  static LinearGradient get brandGradient => themePreset.brandGradient;

  static LinearGradient warmGradient(Brightness brightness) => LinearGradient(
        colors: brightness == Brightness.dark
            ? const [Color(0xFF18181C), Color(0xFF1F1F26)]
            : const [Color(0xFFFFFFFF), Color(0xFFF4F4F5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static const LinearGradient pineGradient = LinearGradient(
    colors: [Color(0xFF00A19A), Color(0xFF007A74)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Daftar tema bawaan. Default: `momo` (bersih putih TransGood + dark #0F0F12).
abstract final class AppThemes {
  static const momo = AppThemePreset(
    id: 'momo',
    seed: Palette.teal,
    accentDeep: Palette.tealDeep,
    lightBackground: Color(0xFFF4F4F5),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF0F0F12),
    darkSurface: Color(0xFF18181C),
    darkSurfaceAlt: Color(0xFF222228),
    lightLine: Color(0xFFE4E4E7),
    darkLine: Color(0xFF2C2C34),
    gradient: [Color(0xFF18181B), Color(0xFF27272A)],
  );

  static const ocean = AppThemePreset(
    id: 'ocean',
    seed: Color(0xFF0275C4),
    accentDeep: Color(0xFF035A96),
    lightBackground: Color(0xFFF4F7FA),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF0D141C),
    darkSurface: Color(0xFF141E29),
    darkSurfaceAlt: Color(0xFF1B2836),
    lightLine: Color(0xFFDCE6F0),
    darkLine: Color(0xFF28394C),
    gradient: [Color(0xFF0275C4), Color(0xFF035A96)],
  );

  static const forest = AppThemePreset(
    id: 'forest',
    seed: Color(0xFF0F766E),
    accentDeep: Color(0xFF115E59),
    lightBackground: Color(0xFFF4F7F6),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF0E1514),
    darkSurface: Color(0xFF151F1E),
    darkSurfaceAlt: Color(0xFF1D2A28),
    lightLine: Color(0xFFDCE6E3),
    darkLine: Color(0xFF2A3B38),
    gradient: [Color(0xFF0F766E), Color(0xFF115E59)],
  );

  static const sunset = AppThemePreset(
    id: 'sunset',
    seed: Color(0xFFE30A16),
    accentDeep: Color(0xFFB91C1C),
    lightBackground: Color(0xFFF8F5F5),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF141011),
    darkSurface: Color(0xFF1D1718),
    darkSurfaceAlt: Color(0xFF271F21),
    lightLine: Color(0xFFEBDCDC),
    darkLine: Color(0xFF3A2D30),
    gradient: [Color(0xFFE30A16), Color(0xFFB91C1C)],
  );

  static const lavender = AppThemePreset(
    id: 'lavender',
    seed: Color(0xFF5B5BD6),
    accentDeep: Color(0xFF4338CA),
    lightBackground: Color(0xFFF5F5FA),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF101018),
    darkSurface: Color(0xFF181824),
    darkSurfaceAlt: Color(0xFF212131),
    lightLine: Color(0xFFE2E2F0),
    darkLine: Color(0xFF313148),
    gradient: [Color(0xFF5B5BD6), Color(0xFF4338CA)],
  );

  static const midnight = AppThemePreset(
    id: 'midnight',
    seed: Color(0xFF18181B),
    accentDeep: Color(0xFF09090B),
    lightBackground: Color(0xFFF4F4F5),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF09090B),
    darkSurface: Color(0xFF141417),
    darkSurfaceAlt: Color(0xFF1E1E23),
    lightLine: Color(0xFFE4E4E7),
    darkLine: Color(0xFF27272A),
    gradient: [Color(0xFF18181B), Color(0xFF27272A)],
  );

  static const all = [momo, ocean, forest, sunset, lavender, midnight];

  static AppThemePreset byId(String? id) => all.firstWhere(
        (theme) => theme.id == id,
        orElse: () => momo,
      );

  static String normalize(String? id) => byId(id).id;
}

extension AppThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get background => theme.scaffoldBackgroundColor;
  Color get surface => theme.colorScheme.surface;
  Color get surfaceAlt => theme.colorScheme.surfaceContainerHighest;
  Color get border =>
      theme.dividerTheme.color ?? (isDark ? Palette.lineDark : Palette.lineLight);
  Color get text => theme.colorScheme.onSurface;
  Color get textSoft => isDark ? const Color(0xFFA1A1AA) : Palette.inkSoft;
  Color get accent => theme.colorScheme.primary;
  Color get accentSoft =>
      isDark ? const Color(0xFF132C2B) : const Color(0xFFE6F6F5);
  Color get elevated => isDark
      ? (theme.cardTheme.color ?? Palette.surfaceDarkAlt)
      : (theme.cardTheme.color ?? Colors.white);
  List<BoxShadow> get softShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ];
}

ThemeData buildTheme(
  Brightness brightness, {
  Color? seedColor,
  AppThemePreset? preset,
}) {
  final dark = brightness == Brightness.dark;
  final design = preset ?? Palette.themePreset;
  const font = 'PlusJakartaSans';
  const display = TextStyle(fontFamily: font, letterSpacing: -0.35);
  const body = TextStyle(fontFamily: font);
  final seed = seedColor ?? design.seed;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );
  final primary = seed;
  final scheme = baseScheme.copyWith(
    primary: primary,
    onPrimary: Colors.white,
    secondary: Palette.crimson,
    surface: dark ? design.darkSurface : design.lightSurface,
    surfaceContainerHighest:
        dark ? design.darkSurfaceAlt : design.lightSurfaceAlt,
    onSurface: dark ? const Color(0xFFFAFAFA) : Palette.ink,
    error: Palette.crimson,
  );
  final line = dark ? design.darkLine : design.lightLine;
  final background = dark ? design.darkBackground : design.lightBackground;
  final inkColor = dark ? const Color(0xFFFAFAFA) : Palette.ink;
  final ctaBg = dark ? const Color(0xFFFAFAFA) : Palette.ink;
  final ctaFg = dark ? Palette.ink : Colors.white;

  return ThemeData(
    useMaterial3: true,
    fontFamily: font,
    brightness: brightness,
    scaffoldBackgroundColor: background,
    colorScheme: scheme,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    textTheme: TextTheme(
      displayLarge: display.copyWith(
          fontSize: 38, fontWeight: FontWeight.w800, height: 1.08),
      displayMedium: display.copyWith(
          fontSize: 30, fontWeight: FontWeight.w800, height: 1.12),
      displaySmall: display.copyWith(
          fontSize: 24, fontWeight: FontWeight.w800, height: 1.16),
      headlineMedium: display.copyWith(
          fontSize: 20, fontWeight: FontWeight.w800),
      titleLarge: display.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: display.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
      bodyLarge: body.copyWith(
          fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.45),
      bodyMedium: body.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.48),
      bodySmall: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.42,
        color: dark ? const Color(0xFFA1A1AA) : Palette.inkSoft,
      ),
      labelLarge: body.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: display.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: inkColor,
      ),
      iconTheme: IconThemeData(
        color: inkColor,
        size: 22,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? design.darkSurface : design.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: line, width: 1),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ctaBg,
        foregroundColor: ctaFg,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: ctaBg,
        foregroundColor: ctaFg,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: inkColor,
        side: BorderSide(color: line, width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        textStyle: body.copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? design.darkSurfaceAlt : const Color(0xFFF4F4F5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: line, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: line, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      hintStyle: body.copyWith(
        color: dark ? const Color(0xFF71717A) : const Color(0xFFA1A1AA),
        fontSize: 13,
      ),
      labelStyle: TextStyle(
        fontFamily: font,
        color: dark ? const Color(0xFFA1A1AA) : Palette.inkSoft,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: dark ? design.darkSurface : design.lightSurface,
      selectedItemColor: inkColor,
      unselectedItemColor: dark ? const Color(0xFF71717A) : Palette.inkSoft,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle:
          body.copyWith(fontWeight: FontWeight.w700, fontSize: 10.5),
      unselectedLabelStyle:
          body.copyWith(fontWeight: FontWeight.w500, fontSize: 10.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF27272A) : Palette.ink,
      contentTextStyle: body.copyWith(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? design.darkSurface : design.lightSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: display.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: inkColor,
      ),
      contentTextStyle: body.copyWith(
        fontSize: 13.5,
        height: 1.5,
        color: dark ? const Color(0xFFA1A1AA) : Palette.inkSoft,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? design.darkSurface : design.lightSurface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: dark ? design.darkSurface : design.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      showDragHandle: true,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? design.darkSurfaceAlt : const Color(0xFFF4F4F5),
      side: BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor:
          dark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE4E4E7),
      linearMinHeight: 6,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? primary : null),
    ),
  );
}
