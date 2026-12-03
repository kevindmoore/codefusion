import 'package:codefusion/app/code_fusion_colors.dart';
import 'package:material_ui/material_ui.dart';

export 'package:codefusion/app/code_fusion_colors.dart';

/// Graphite theme: panels float on a darker canvas, separated by shade and
/// spacing rather than lines; one indigo accent marks selection and the
/// primary action.
abstract final class AppTheme {
  /// Corner radius for inputs, buttons and small controls.
  static const radiusSmall = 6.0;

  /// Corner radius for cards and docked panels.
  static const radiusMedium = 10.0;

  /// Gap between docked panels, showing the canvas behind them.
  static const panelGap = 8.0;

  static ThemeData light() => _build(_lightScheme(), CodeFusionColors.light);

  static ThemeData dark() => _build(_darkScheme(), CodeFusionColors.dark);

  static ColorScheme _darkScheme() =>
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF7C8CFF),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF7C8CFF),
        onPrimary: const Color(0xFF0A0B0D),
        primaryContainer: const Color(0xFF262B4A),
        onPrimaryContainer: const Color(0xFFC9D0FF),
        secondaryContainer: const Color(0xFF262B4A),
        onSecondaryContainer: const Color(0xFFC9D0FF),
        tertiary: const Color(0xFF3FC1C9),
        error: const Color(0xFFF2555A),
        surface: const Color(0xFF0A0B0D),
        onSurface: const Color(0xFFE6E8EB),
        onSurfaceVariant: const Color(0xFF8A8F98),
        surfaceContainerLowest: const Color(0xFF101115),
        surfaceContainerLow: const Color(0xFF16181D),
        surfaceContainer: const Color(0xFF1A1C22),
        surfaceContainerHigh: const Color(0xFF1E2128),
        surfaceContainerHighest: const Color(0xFF24272F),
        outline: const Color(0xFF5C616B),
        outlineVariant: const Color(0xFF262931),
        surfaceTint: Colors.transparent,
      );

  static ColorScheme _lightScheme() =>
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF4F5BD5),
        brightness: Brightness.light,
      ).copyWith(
        primary: const Color(0xFF4F5BD5),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFE4E7FB),
        onPrimaryContainer: const Color(0xFF242B6B),
        secondaryContainer: const Color(0xFFE4E7FB),
        onSecondaryContainer: const Color(0xFF242B6B),
        tertiary: const Color(0xFF13878E),
        error: const Color(0xFFD93B41),
        surface: const Color(0xFFEEF0F3),
        onSurface: const Color(0xFF1A1C21),
        onSurfaceVariant: const Color(0xFF5F6570),
        surfaceContainerLowest: const Color(0xFFF7F8FA),
        surfaceContainerLow: Colors.white,
        surfaceContainer: const Color(0xFFF5F6F8),
        surfaceContainerHigh: const Color(0xFFF0F1F4),
        surfaceContainerHighest: const Color(0xFFE8EAEE),
        outline: const Color(0xFF9AA0AA),
        outlineVariant: const Color(0xFFE3E5E9),
        surfaceTint: Colors.transparent,
      );

  static ThemeData _build(ColorScheme scheme, CodeFusionColors semantic) {
    final small = BorderRadius.circular(radiusSmall);
    final medium = BorderRadius.circular(radiusMedium);
    final smallShape = RoundedRectangleBorder(borderRadius: small);
    final hairline = BorderSide(color: scheme.outlineVariant);

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        color: scheme.outlineVariant,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 44,
        titleSpacing: 16,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
        iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 18),
        actionsIconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: 18,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: medium),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: scheme.surfaceContainerHigh,
        hintStyle: TextStyle(color: scheme.outline),
        border: OutlineInputBorder(borderRadius: small, borderSide: hairline),
        enabledBorder: OutlineInputBorder(
          borderRadius: small,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: small,
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: smallShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: smallShape,
          backgroundColor: scheme.surfaceContainerHigh,
          foregroundColor: scheme.onSurface,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: smallShape, side: hairline),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: smallShape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: smallShape,
          side: hairline,
          visualDensity: VisualDensity.compact,
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: smallShape,
        selectedColor: scheme.onSurface,
        selectedTileColor: scheme.primary.withValues(alpha: 0.14),
        iconColor: scheme.onSurfaceVariant,
        subtitleTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 11,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: medium, side: hairline),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: hairline,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: small,
          border: Border.fromBorderSide(hairline),
        ),
        textStyle: TextStyle(color: scheme.onSurface, fontSize: 12),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurfaceVariant.withValues(alpha: 0.3),
        ),
      ),
      extensions: [semantic],
    );
  }
}
