import 'package:material_ui/material_ui.dart';

/// Colour themes offered in Settings. Solarized (the default) uses Ethan
/// Schoonover's exact palette; the others are generated from a seed colour.
enum AppPalette {
  solarized('Solarized', Color(0xFF268BD2), DynamicSchemeVariant.tonalSpot),
  ink('Ink', Color(0xFF1F2328), DynamicSchemeVariant.monochrome),
  slate('Slate', Color(0xFF455A64), DynamicSchemeVariant.neutral),
  ocean('Ocean', Color(0xFF00658F), DynamicSchemeVariant.tonalSpot),
  forest('Forest', Color(0xFF2E6B3F), DynamicSchemeVariant.tonalSpot),
  rose('Rose', Color(0xFF9C4057), DynamicSchemeVariant.tonalSpot);

  const AppPalette(this.label, this.seed, this.variant);
  final String label;

  /// Swatch shown in the picker (and the seed for generated palettes).
  final Color seed;
  final DynamicSchemeVariant variant;

  static AppPalette parse(String? name) =>
      AppPalette.values.firstWhere((p) => p.name == name, orElse: () => AppPalette.solarized);

  ColorScheme scheme(Brightness brightness) => this == AppPalette.solarized
      ? Solarized.scheme(brightness)
      : ColorScheme.fromSeed(seedColor: seed, brightness: brightness, dynamicSchemeVariant: variant);
}

/// https://ethanschoonover.com/solarized/
class Solarized {
  const Solarized._();

  static const base03 = Color(0xFF002B36);
  static const base02 = Color(0xFF073642);
  static const base01 = Color(0xFF586E75);
  static const base00 = Color(0xFF657B83);
  static const base0 = Color(0xFF839496);
  static const base1 = Color(0xFF93A1A1);
  static const base2 = Color(0xFFEEE8D5);
  static const base3 = Color(0xFFFDF6E3);
  static const yellow = Color(0xFFB58900);
  static const orange = Color(0xFFCB4B16);
  static const red = Color(0xFFDC322F);
  static const magenta = Color(0xFFD33682);
  static const violet = Color(0xFF6C71C4);
  static const blue = Color(0xFF268BD2);
  static const cyan = Color(0xFF2AA198);
  static const green = Color(0xFF859900);

  static ColorScheme scheme(Brightness b) {
    final light = b == Brightness.light;
    // Light: cream paper (base3/base2) with base00 text. Dark: base03/base02 with base0 text.
    final bg = light ? base3 : base03;
    final raised = light ? base2 : base02;
    final text = light ? base01 : base1;
    final muted = light ? base00 : base0;
    return ColorScheme(
      brightness: b,
      primary: blue,
      onPrimary: base3,
      primaryContainer: light ? const Color(0xFFDCE9F0) : const Color(0xFF0B4A63),
      onPrimaryContainer: light ? base02 : base2,
      secondary: cyan,
      onSecondary: base3,
      secondaryContainer: light ? const Color(0xFFE3EBDF) : const Color(0xFF0E4B4B),
      onSecondaryContainer: light ? base02 : base2,
      tertiary: yellow,
      onTertiary: base3,
      tertiaryContainer: light ? const Color(0xFFF3E3B0) : const Color(0xFF5C4A0E),
      onTertiaryContainer: light ? base02 : base3,
      error: red,
      onError: base3,
      errorContainer: light ? const Color(0xFFF6DAD3) : const Color(0xFF5E1D16),
      onErrorContainer: light ? base02 : base3,
      surface: bg,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: bg,
      surfaceContainerLow: light ? const Color(0xFFF8F1DC) : const Color(0xFF03303B),
      surfaceContainer: light ? const Color(0xFFF3EDD9) : const Color(0xFF05333F),
      surfaceContainerHigh: raised,
      surfaceContainerHighest: light ? const Color(0xFFE6DFC9) : const Color(0xFF0A3B48),
      outline: light ? base1 : base01,
      outlineVariant: light ? const Color(0xFFE0D9C3) : const Color(0xFF0F4452),
      inverseSurface: light ? base02 : base2,
      onInverseSurface: light ? base2 : base02,
      inversePrimary: light ? const Color(0xFF8CC4EA) : blue,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    );
  }
}

/// Builds the app's ThemeData for a palette and brightness.
ThemeData buildTheme(AppPalette palette, Brightness brightness) {
  final scheme = palette.scheme(brightness);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 1,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}
