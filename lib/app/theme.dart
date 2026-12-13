import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app's neutral colours and its one brand colour, for light and dark screens.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.ground,
    required this.surface,
    required this.sunk,
    required this.ink,
    required this.muted,
    required this.line,
    required this.brand,
    required this.hero,
    required this.shadow,
  });

  /// Page background, cards, and wells inside cards.
  final Color ground, surface, sunk;

  /// Main text, supporting text and hairlines.
  final Color ink, muted, line;
  final Color brand, shadow;

  /// Deep navy, for the one card on a screen that gives the answer.
  final Color hero;

  static const light = Palette(
    ground: Color(0xFFEFF3F9),
    surface: Color(0xFFFFFFFF),
    sunk: Color(0xFFF1F4F9),
    ink: Color(0xFF0F1B33),
    muted: Color(0xFF55617A),
    line: Color(0xFFE2E8F1),
    brand: Color(0xFF1F5EFF),
    hero: Color(0xFF0F1B33),
    shadow: Color(0x1A0F1B33),
  );

  static const dark = Palette(
    ground: Color(0xFF0A1020),
    surface: Color(0xFF121A2C),
    sunk: Color(0xFF1C263B),
    ink: Color(0xFFF1F4F9),
    muted: Color(0xFFA6B2CA),
    line: Color(0xFF27324A),
    brand: Color(0xFF3B74FF),
    hero: Color(0xFF1D2E57),
    shadow: Color(0x66000000),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Colours that carry meaning: green is safe, amber to red is danger, blue is the app itself.
enum Tone {
  blue(Color(0xFFE6EEFF), Color(0xFF1546C8), Color(0xFF93B6FF)),
  green(Color(0xFFE2F5E9), Color(0xFF0B7438), Color(0xFF62DB94)),
  amber(Color(0xFFFEF3DC), Color(0xFF8A5300), Color(0xFFF7C657)),
  orange(Color(0xFFFFEBDD), Color(0xFFB0430A), Color(0xFFFFA66E)),
  red(Color(0xFFFDE8EA), Color(0xFFC01C31), Color(0xFFFF8E9B)),
  rose(Color(0xFFFCE7EF), Color(0xFFB4235F), Color(0xFFFF93BC)),
  slate(Color(0xFFEDF0F5), Color(0xFF475467), Color(0xFFB6C0CF));

  const Tone(this._soft, this._strong, this._bright);
  final Color _soft, _strong, _bright;

  Color soft(BuildContext context) => _isDark(context) ? _bright.withValues(alpha: 0.15) : _soft;
  Color strong(BuildContext context) => _isDark(context) ? _bright : _strong;

  static bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
}

/// Solid colours used the same way in light and dark.
abstract final class Solid {
  static const sos = Color(0xFFE5263C);
  static const safe = Color(0xFF12A150);
}

extension LevelColours on AlertLevel {
  Tone get tone => switch (this) {
    AlertLevel.yellow => Tone.amber,
    AlertLevel.orange => Tone.orange,
    AlertLevel.red => Tone.red,
  };

  /// For areas on the map.
  Color get solid => switch (this) {
    AlertLevel.yellow => const Color(0xFFF2B705),
    AlertLevel.orange => const Color(0xFFF0770B),
    AlertLevel.red => const Color(0xFFE5263C),
  };
}

extension AppContext on BuildContext {
  Palette get colours => Theme.of(this).extension<Palette>()!;
  TextTheme get text => Theme.of(this).textTheme;
  Color get muted => colours.muted;
  bool get dark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? Palette.light : Palette.dark;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: c.brand, brightness: brightness).copyWith(
      primary: c.brand,
      onPrimary: Colors.white,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      outline: c.muted,
      outlineVariant: c.line,
      error: Solid.sos,
      onError: Colors.white,
      surfaceTint: Colors.transparent,
    ),
  );
  TextStyle style(double size, FontWeight weight, {double height = 1.35, double spacing = 0}) =>
      TextStyle(fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing);
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder field(Color colour, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: colour, width: width),
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.ground,
    extensions: [c],
    splashFactory: InkSparkle.splashFactory,
    textTheme: base.textTheme
        .copyWith(
          displaySmall: style(34, FontWeight.w700, height: 1.1, spacing: -0.8),
          headlineMedium: style(27, FontWeight.w700, height: 1.15, spacing: -0.6),
          headlineSmall: style(22, FontWeight.w700, height: 1.2, spacing: -0.4),
          titleLarge: style(18.5, FontWeight.w700, height: 1.25, spacing: -0.2),
          titleMedium: style(16, FontWeight.w600, height: 1.3, spacing: -0.1),
          bodyLarge: style(16, FontWeight.w400, height: 1.45),
          bodyMedium: style(14.5, FontWeight.w400, height: 1.4),
          bodySmall: style(13, FontWeight.w400),
          labelLarge: style(15.5, FontWeight.w600),
          labelMedium: style(12.5, FontWeight.w600),
        )
        .apply(bodyColor: c.ink, displayColor: c.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: style(20, FontWeight.w700, spacing: -0.3).copyWith(color: c.ink),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.light ? Brightness.dark : Brightness.light,
      ),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: c.sunk,
        minimumSize: const Size(64, 54),
        shape: button,
        textStyle: style(16, FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.sunk,
        foregroundColor: c.ink,
        minimumSize: const Size(64, 52),
        side: BorderSide.none,
        shape: button,
        textStyle: style(15.5, FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brightness == Brightness.light ? c.brand : const Color(0xFF93B6FF),
        minimumSize: const Size(48, 48),
        textStyle: style(15, FontWeight.w600),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      showDragHandle: true,
      dragHandleColor: c.line,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.sunk,
      hintStyle: TextStyle(color: c.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: field(Colors.transparent),
      enabledBorder: field(Colors.transparent),
      focusedBorder: field(c.brand, 2),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: c.sunk,
        foregroundColor: c.muted,
        selectedBackgroundColor: c.brand,
        selectedForegroundColor: Colors.white,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: style(14.5, FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.brand : c.muted.withValues(alpha: 0.35),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
