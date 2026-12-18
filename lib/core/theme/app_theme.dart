import 'package:material_ui/material_ui.dart';

/// The app's own colours: sea glass, wet stone, warm sand. Quiet enough to
/// look at while the body is doing something difficult, and never red.
class AppPalette {
  const AppPalette({
    required this.paper,
    required this.card,
    required this.cardDeep,
    required this.ink,
    required this.inkSoft,
    required this.sea,
    required this.seaSoft,
    required this.sand,
    required this.sandSoft,
    required this.sage,
    required this.line,
    required this.bright,
  });

  /// The page behind everything.
  final Color paper;

  /// A raised surface: cards, sheets.
  final Color card;

  /// A surface that has to sit back: wells, dividers, quiet rows.
  final Color cardDeep;

  /// Body and heading text.
  final Color ink;

  /// Second-level text that still has to pass 4.5:1.
  final Color inkSoft;

  /// The brand colour: buttons, figures, the ring.
  final Color sea;

  /// A washed sea for fills behind the ring.
  final Color seaSoft;

  /// The warm counterweight, for the cue and for rest.
  final Color sand;

  /// A wash of that warmth.
  final Color sandSoft;

  /// The growth colour, for adherence and progress.
  final Color sage;

  /// Hairlines.
  final Color line;

  /// The lightest tone.
  final Color bright;

  /// Text drawn on a filled sea surface.
  Color get onSeaLight => const Color(0xFFF7FBF7);

  static const AppPalette light = AppPalette(
    paper: Color(0xFFF4F6F1),
    card: Color(0xFFFCFDFA),
    cardDeep: Color(0xFFE9EFE8),
    ink: Color(0xFF16211E),
    inkSoft: Color(0xFF4C5B55),
    sea: Color(0xFF12564C),
    seaSoft: Color(0xFFCBE0D8),
    sand: Color(0xFFC98A4B),
    sandSoft: Color(0xFFF3E2CD),
    sage: Color(0xFF5E7F6B),
    line: Color(0xFFDCE4DC),
    bright: Color(0xFFFFFFFF),
  );

  static const AppPalette dark = AppPalette(
    paper: Color(0xFF101614),
    card: Color(0xFF18211E),
    cardDeep: Color(0xFF212C28),
    ink: Color(0xFFF1F5F0),
    inkSoft: Color(0xFFB9C6BF),
    sea: Color(0xFF8FC9B7),
    seaSoft: Color(0xFF26443C),
    sand: Color(0xFFE0B183),
    sandSoft: Color(0xFF3B2E22),
    sage: Color(0xFFA3C2AE),
    line: Color(0xFF2B3733),
    bright: Color(0xFF2A3733),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// One type scale for the whole app. One Arabic face only: Almarai, at a
/// heavier weight for headings. Latin reads in Noto Sans.
class AppType {
  static const String sansEn = 'Noto Sans';
  static const String sansAr = 'Almarai';

  static String bodyFamily(bool arabic) => arabic ? sansAr : sansEn;

  /// Headings use the same family as body: in Arabic that is Almarai at a
  /// heavier weight (owner rule: Almarai is the only Arabic face), in Latin
  /// Noto Sans Bold. No second Arabic face anywhere in the app.
  static String displayFamily(bool arabic) => bodyFamily(arabic);
  static FontWeight displayWeight(bool arabic) =>
      arabic ? FontWeight.w800 : FontWeight.w700;

  static List<String> fallbackFor(bool arabic) =>
      arabic ? const [sansEn] : const [sansAr];
}

class AppTheme {
  static ThemeData build(Brightness brightness, {bool arabic = false}) {
    final dark = brightness == Brightness.dark;
    final p = dark ? AppPalette.dark : AppPalette.light;
    final fallback = AppType.fallbackFor(arabic);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.sea,
      onPrimary: dark ? p.paper : const Color(0xFFF7FBF7),
      primaryContainer: p.seaSoft,
      onPrimaryContainer: p.ink,
      secondary: p.sage,
      onSecondary: dark ? p.paper : const Color(0xFFF8FCF8),
      secondaryContainer: p.cardDeep,
      onSecondaryContainer: p.ink,
      tertiary: p.sand,
      onTertiary: dark ? p.paper : const Color(0xFF2C1B0C),
      tertiaryContainer: p.sandSoft,
      onTertiaryContainer: p.ink,
      error: const Color(0xFF8C3B34),
      onError: const Color(0xFFFFF7F5),
      surface: p.paper,
      onSurface: p.ink,
      surfaceContainerHighest: p.cardDeep,
      onSurfaceVariant: p.inkSoft,
      outline: p.line,
      outlineVariant: p.line,
      shadow: const Color(0x1A000000),
      scrim: const Color(0x66000000),
      inverseSurface: p.ink,
      onInverseSurface: p.paper,
      inversePrimary: p.seaSoft,
    );

    TextStyle t(
      double size, {
      FontWeight weight = FontWeight.w400,
      double height = 1.5,
      double spacing = 0,
      Color? color,
    }) =>
        TextStyle(
              fontFamilyFallback: fallback,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? p.ink,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // Written as literals, not through `family`: the coverage guard reads the
      // theme's source to learn which families the app draws with. Baloo
      // Bhaijaan 2 is the fallback that carries the Turkish letters neither
      // Almarai nor Noto Sans has.
      fontFamily: arabic ? 'Almarai' : 'Noto Sans',
      fontFamilyFallback: arabic ? const ['Noto Sans', 'BalooBhaijaan2'] : const ['Almarai', 'BalooBhaijaan2'],
      scaffoldBackgroundColor: p.paper,
      splashFactory: InkSparkle.splashFactory,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.line),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.ink),
        titleTextStyle: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontSize: 22,
          fontWeight: AppType.displayWeight(arabic),
          color: p.ink,
        ),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontSize: 40,
          height: 1.16,
          fontWeight: AppType.displayWeight(arabic),
          color: p.ink,
        ),
        headlineMedium: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontSize: 27,
          height: 1.24,
          fontWeight: AppType.displayWeight(arabic),
          color: p.ink,
        ),
        titleLarge: t(20, weight: FontWeight.w700, height: 1.25),
        titleMedium: t(16.5, weight: FontWeight.w700, height: 1.3),
        bodyLarge: t(16, height: 1.55),
        bodyMedium: t(14.5, height: 1.5, color: p.inkSoft),
        bodySmall: t(12.8, height: 1.45, color: p.inkSoft),
        labelLarge: t(15, weight: FontWeight.w700, height: 1.2),
        labelMedium: t(12.5, weight: FontWeight.w700, spacing: 0.3),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: t(16, weight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          side: BorderSide(color: p.line),
          foregroundColor: p.sea,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: t(15.5, weight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.sea,
          textStyle: t(15, weight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 62,
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: p.seaSoft,
        labelTextStyle: WidgetStatePropertyAll(t(11.5, weight: FontWeight.w700)),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected) ? p.sea : p.inkSoft,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: t(14.5, color: p.paper),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardDeep,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.sea, width: 1.6),
        ),
      ),
    );
    return base;
  }
}
