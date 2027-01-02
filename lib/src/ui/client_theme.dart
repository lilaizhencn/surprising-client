import 'package:material_ui/material_ui.dart';
import '../models.dart';
import 'theme/tokens.dart';

/// Each palette has a distinct canvas, saturated accent, and geometry matching surprising-ex-web.
ColorScheme clientColorScheme(ClientTheme theme) {
  final (
    canvas,
    surface,
    raised,
    active,
    ink,
    muted,
    border,
    primary,
  ) = switch (theme) {
    ClientTheme.dark => (
      0xFF000000,
      0xFF070708,
      0xFF111113,
      0xFF19191C,
      0xFFFFFFFF,
      0xFFB4B4BC,
      0xFF282A30,
      0xFF00E5FF,
    ),
    ClientTheme.light => (
      0xFFF5F7FB,
      0xFFFFFFFF,
      0xFFEEF2F8,
      0xFFE3E9F2,
      0xFF0F172A,
      0xFF475569,
      0xFFCBD5E1,
      0xFF0369A1,
    ),
    ClientTheme.ocean => (
      0xFF030B17,
      0xFF071426,
      0xFF0C1E36,
      0xFF122A48,
      0xFFF0F9FF,
      0xFF93C5FD,
      0xFF1E3A5F,
      0xFF22D3EE,
    ),
    ClientTheme.forest => (
      0xFF030D09,
      0xFF071710,
      0xFF0C2218,
      0xFF123022,
      0xFFECFDF5,
      0xFF86EFAC,
      0xFF1B4332,
      0xFF34D399,
    ),
    ClientTheme.dusk => (
      0xFF0B0514,
      0xFF130A22,
      0xFF1C1030,
      0xFF271742,
      0xFFFAF5FF,
      0xFFD8B4FE,
      0xFF3B2261,
      0xFFA855F7,
    ),
    ClientTheme.sand => (
      0xFFF6F1E7,
      0xFFFCF9F2,
      0xFFEDE5D6,
      0xFFE3D8C4,
      0xFF231910,
      0xFF574433,
      0xFFD0C1A8,
      0xFFB45309,
    ),
  };
  return ColorScheme.fromSeed(
    seedColor: Color(primary),
    brightness: theme.isLight ? Brightness.light : Brightness.dark,
  ).copyWith(
    primary: Color(primary),
    onPrimary: theme.isLight ? Colors.white : Color(canvas),
    primaryContainer: Color(active),
    onPrimaryContainer: Color(ink),
    secondary: switch (theme) {
      ClientTheme.dark => const Color(0xFF7C4DFF),
      ClientTheme.light => const Color(0xFF2563EB),
      ClientTheme.ocean => const Color(0xFF3B82F6),
      ClientTheme.forest => const Color(0xFF10B981),
      ClientTheme.dusk => const Color(0xFFEC4899),
      ClientTheme.sand => const Color(0xFF9A3412),
    },
    secondaryContainer: Color(active),
    onSecondaryContainer: Color(ink),
    tertiary: Color(theme.isLight ? 0xFF059669 : 0xFF00E699),
    error: Color(theme.isLight ? 0xFFDC2626 : 0xFFFF4D6D),
    surface: Color(surface),
    surfaceDim: Color(canvas),
    surfaceContainerLowest: Color(canvas),
    surfaceContainerLow: Color(surface),
    surfaceContainer: Color(raised),
    surfaceContainerHigh: Color(raised),
    surfaceContainerHighest: Color(raised),
    onSurface: Color(ink),
    onSurfaceVariant: Color(muted),
    outline: Color(border),
    outlineVariant: Color(border),
    inverseSurface: Color(ink),
    onInverseSurface: Color(canvas),
    surfaceTint: Colors.transparent,
  );
}

/// Theme-adaptive token set matching each ClientTheme palette.
SurprisingTokens clientTokensFor(ClientTheme theme) {
  final c = clientColorScheme(theme);
  const base = SurprisingTokens.darkSpace;
  return SurprisingTokens(
    bgVoid: c.surfaceDim,
    bgElevated1: c.surface,
    bgElevated2: c.surfaceContainer,
    bgElevated3: c.primaryContainer,
    bgElevated4: c.secondaryContainer,
    auroraCyan: c.primary,
    auroraMagenta: base.auroraMagenta,
    auroraViolet: c.secondary,
    auroraAcid: base.auroraAcid,
    auroraCorona: base.auroraCorona,
    upBase: c.tertiary,
    upSoftBg: c.tertiary.withValues(alpha: 0.14),
    upGlow: c.tertiary.withValues(alpha: 0.25),
    upTextOn: c.onPrimary,
    downBase: c.error,
    downSoftBg: c.error.withValues(alpha: 0.14),
    downGlow: c.error.withValues(alpha: 0.25),
    downTextOn: Colors.white,
    warning: base.warning,
    danger: c.error,
    info: c.primary,
    success: c.tertiary,
    textPrimary: c.onSurface,
    textSecondary: c.onSurfaceVariant,
    textTertiary: c.onSurfaceVariant.withValues(alpha: 0.76),
    textDisabled: c.onSurfaceVariant.withValues(alpha: 0.48),
    textInverse: c.onPrimary,
    borderSubtle: c.outlineVariant.withValues(alpha: 0.6),
    borderDefault: c.outlineVariant,
    borderStrong: c.outline,
    borderFocus: c.primary,
  );
}

double clientCornerRadius(ClientTheme theme) => switch (theme) {
  ClientTheme.forest || ClientTheme.sand => 8,
  ClientTheme.dark => 10,
  ClientTheme.light || ClientTheme.ocean => 12,
  ClientTheme.dusk => 14,
};

ThemeData buildClientTheme(ClientTheme theme) {
  final colors = clientColorScheme(theme);
  final radius = clientCornerRadius(theme);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: colors.brightness,
    colorScheme: colors,
    extensions: [clientTokensFor(theme)],
    scaffoldBackgroundColor: colors.surfaceDim,
    canvasColor: colors.surfaceDim,
    dividerColor: colors.outlineVariant,
    textTheme: TextTheme(
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      bodyMedium: TextStyle(fontSize: 12, color: colors.onSurface),
      labelMedium: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.inverseSurface,
      contentTextStyle: TextStyle(color: colors.onInverseSurface, fontSize: 13),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceDim,
      modalBackgroundColor: colors.surfaceDim,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: colors.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SurprisingTokens.radiusMd),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: colors.outline),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surfaceDim,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: colors.outline),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceDim,
      indicatorColor: colors.primary.withValues(alpha: 0.14),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: colors.primary.withValues(alpha: 0.14),
      side: BorderSide(color: colors.outlineVariant),
      labelStyle: TextStyle(
        color: colors.onSurface,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: TextStyle(
        color: colors.primary,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
      shape: shape,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.onSurface,
        shape: shape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        disabledBackgroundColor: colors.outlineVariant.withValues(alpha: 0.25),
        disabledForegroundColor: colors.onSurfaceVariant,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outline),
        shape: shape,
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: colors.primary.withValues(alpha: 0.14),
      selectedIconTheme: IconThemeData(color: colors.primary),
      unselectedIconTheme: IconThemeData(color: colors.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: colors.primary,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(color: colors.onSurfaceVariant),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surfaceDim,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      activeIndicatorBorder: BorderSide.none,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: .55),
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: colors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: colors.error, width: 1.5),
      ),
    ),
  );
}
