import 'package:flutter/material.dart';

/// Semantic colours that the Material [ColorScheme] has no slot for:
/// one colour per entity type and one per storage status.
@immutable
class OrganizerColors extends ThemeExtension<OrganizerColors> {
  /// Cabinets, shelves and other fixed storage.
  final Color cabinet;

  /// Boxes and containers.
  final Color box;

  /// Individual items.
  final Color item;

  /// Entity is where it belongs.
  final Color inPlace;

  /// Entity is currently taken out.
  final Color out;

  /// Needs attention (partial quantities, expiring warranty).
  final Color warning;

  const OrganizerColors({
    required this.cabinet,
    required this.box,
    required this.item,
    required this.inPlace,
    required this.out,
    required this.warning,
  });

  // Types share one neutral tone and are told apart by their icon; colour
  // is kept for status, where it carries meaning.
  static const light = OrganizerColors(
    cabinet: Color(0xFF4A3F38),
    box: Color(0xFF4A3F38),
    item: Color(0xFF4A3F38),
    inPlace: Color(0xFF2F6B4A),
    out: Color(0xFFA84A12),
    warning: Color(0xFF8A5A00),
  );

  static const dark = OrganizerColors(
    cabinet: Color(0xFFC9BBAE),
    box: Color(0xFFC9BBAE),
    item: Color(0xFFC9BBAE),
    inPlace: Color(0xFFB9BF93),
    out: Color(0xFFF0A66A),
    warning: Color(0xFFE6C068),
  );

  static OrganizerColors of(BuildContext context) =>
      Theme.of(context).extension<OrganizerColors>() ?? light;

  @override
  OrganizerColors copyWith({
    Color? cabinet,
    Color? box,
    Color? item,
    Color? inPlace,
    Color? out,
    Color? warning,
  }) {
    return OrganizerColors(
      cabinet: cabinet ?? this.cabinet,
      box: box ?? this.box,
      item: item ?? this.item,
      inPlace: inPlace ?? this.inPlace,
      out: out ?? this.out,
      warning: warning ?? this.warning,
    );
  }

  @override
  OrganizerColors lerp(ThemeExtension<OrganizerColors>? other, double t) {
    if (other is! OrganizerColors) return this;
    return OrganizerColors(
      cabinet: Color.lerp(cabinet, other.cabinet, t)!,
      box: Color.lerp(box, other.box, t)!,
      item: Color.lerp(item, other.item, t)!,
      inPlace: Color.lerp(inPlace, other.inPlace, t)!,
      out: Color.lerp(out, other.out, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// The Organizer design system. It shares its warm paper surfaces, brown ink
/// and heading typeface with Dinnertime and sets itself apart by a petrol
/// accent; orange is reserved for things that are out. Everything visual that is shared between screens
/// is defined here so screens only reference the theme.
class AppTheme {
  AppTheme._();

  /// Headings use the house typeface, a variable font drawn at bold weight.
  static const headingFont = 'BricolageGrotesque';

  static TextStyle? _heading(TextStyle? style) => style?.copyWith(
        fontFamily: headingFont,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation('wght', 700)],
        letterSpacing: -0.3,
      );

  static const double radius = 16;
  static const double radiusSmall = 10;

  // Paper, ink, line and the herb green are the house palette shared with
  // Dinnertime; the petrol accent is what makes this app Organizer.
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1D6B7A),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD9ECEE),
    onPrimaryContainer: Color(0xFF0E3E48),
    secondary: Color(0xFF2F6B4A),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFDCEBDD),
    onSecondaryContainer: Color(0xFF163824),
    tertiary: Color(0xFFA84A12),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFBE7D6),
    onTertiaryContainer: Color(0xFF6B2C00),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFBE3E1),
    onErrorContainer: Color(0xFF5A130C),
    surface: Color(0xFFFBF6EF),
    onSurface: Color(0xFF2B201B),
    onSurfaceVariant: Color(0xFF6B5D53),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFF3EADF),
    surfaceContainerHigh: Color(0xFFEDE2D5),
    surfaceContainerHighest: Color(0xFFE7DACB),
    outline: Color(0xFFA3958A),
    outlineVariant: Color(0xFFEFE4D7),
    inverseSurface: Color(0xFF2B201B),
    onInverseSurface: Color(0xFFFBF6EF),
    inversePrimary: Color(0xFF6CC3D0),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF4E9BA3),
    onPrimary: Color(0xFF071F24),
    primaryContainer: Color(0xFF1E474E),
    onPrimaryContainer: Color(0xFFCDE8EA),
    secondary: Color(0xFFB9BF93),
    onSecondary: Color(0xFF2A2E17),
    secondaryContainer: Color(0xFF34382A),
    onSecondaryContainer: Color(0xFFDDE2BD),
    tertiary: Color(0xFFF0A66A),
    onTertiary: Color(0xFF3D1A00),
    tertiaryContainer: Color(0xFF4A2A12),
    onTertiaryContainer: Color(0xFFFFDCC2),
    error: Color(0xFFFF8A7A),
    onError: Color(0xFF5A130C),
    errorContainer: Color(0xFF5C1E17),
    onErrorContainer: Color(0xFFFFDAD5),
    surface: Color(0xFF1C1613),
    onSurface: Color(0xFFF5ECE3),
    onSurfaceVariant: Color(0xFFC9BBAE),
    surfaceContainerLowest: Color(0xFF15100E),
    surfaceContainerLow: Color(0xFF2A211C),
    surfaceContainer: Color(0xFF241C18),
    surfaceContainerHigh: Color(0xFF322822),
    surfaceContainerHighest: Color(0xFF3D312A),
    outline: Color(0xFF8A7C70),
    outlineVariant: Color(0xFF3D312A),
    inverseSurface: Color(0xFFF5ECE3),
    onInverseSurface: Color(0xFF2B201B),
    inversePrimary: Color(0xFF1D6B7A),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static ThemeData get light => _build(_lightScheme, OrganizerColors.light);
  static ThemeData get dark => _build(_darkScheme, OrganizerColors.dark);

  static ThemeData _build(ColorScheme scheme, OrganizerColors colors) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
    );
    final text = base.textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    const buttonMinSize = Size(48, 48);

    return base.copyWith(
      extensions: [colors],
      splashFactory: InkSparkle.splashFactory,
      textTheme: text.copyWith(
        displayMedium: _heading(text.displayMedium),
        displaySmall: _heading(text.displaySmall),
        headlineMedium: _heading(text.headlineMedium),
        headlineSmall: _heading(text.headlineSmall),
        titleLarge: _heading(text.titleLarge),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        highlightElevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: scheme.outlineVariant,
        labelStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            text.titleSmall?.copyWith(fontWeight: FontWeight.w500),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainer),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        hintStyle: WidgetStatePropertyAll(
          text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        labelStyle: text.labelLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        shape: shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLow,
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
      ),
    );
  }
}
