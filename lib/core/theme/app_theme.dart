import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

/// Semantic application color palette with light, dark, dark blue, and green variants.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.card,
    required this.sidebar,
    required this.surface,
    required this.border,
    required this.primary,
    required this.primaryForeground,
    required this.foreground,
    required this.muted,
    required this.warning,
    required this.destructive,
    this.destructiveForeground = Colors.white,
    required this.success,
    required this.chartBlue,
  });

  final Color background;
  final Color card;
  final Color sidebar;
  final Color surface;
  final Color border;
  final Color primary;
  final Color primaryForeground;
  final Color foreground;
  final Color muted;
  final Color warning;
  final Color destructive;
  final Color destructiveForeground;
  final Color success;
  final Color chartBlue;

  static const darkBlue = AppColors(
    background: Color(0xFF1A1A2E),
    card: Color(0xFF222240),
    sidebar: Color(0xFF16162A),
    surface: Color(0xFF2A2A48),
    border: Color(0xFF3A3A62),
    primary: Color(0xFF2DD4A8),
    primaryForeground: Color(0xFF111827),
    foreground: Color(0xFFE8E8F0),
    muted: Color(0xFF9EA0C4),
    warning: Color(0xFFE8B84A),
    destructive: Color(0xFFE85454),
    success: Color(0xFF2DD4A8),
    chartBlue: Color(0xFF4A8AE8),
  );

  static const dark = AppColors(
    background: Color(0xFF121214),
    card: Color(0xFF18181B),
    sidebar: Color(0xFF0E0E10),
    surface: Color(0xFF222226),
    border: Color(0xFF2E2E34),
    primary: Color(0xFF2DD4A8),
    primaryForeground: Color(0xFF121214),
    foreground: Color(0xFFE4E4E7),
    muted: Color(0xFF8E8E98),
    warning: Color(0xFFE8B84A),
    destructive: Color(0xFFE85454),
    success: Color(0xFF2DD4A8),
    chartBlue: Color(0xFF4A8AE8),
  );

  static const medium = AppColors(
    background: Color(0xFF172A3A),
    card: Color(0xFF1E3547),
    sidebar: Color(0xFF122230),
    surface: Color(0xFF264258),
    border: Color(0xFF355973),
    primary: Color(0xFF2DD4A8),
    primaryForeground: Color(0xFF0E1D28),
    foreground: Color(0xFFE4F2F7),
    muted: Color.fromARGB(255, 183, 206, 219),
    warning: Color(0xFFF0B429),
    destructive: Color(0xFFF25F5C),
    success: Color(0xFF34D399),
    chartBlue: Color(0xFF38BDF8),
  );

  static const green = AppColors(
    background: Color(0xFF0F2017),
    card: Color(0xFF152A1F),
    sidebar: Color(0xFF0B1811),
    surface: Color(0xFF1C3528),
    border: Color(0xFF2C523E),
    primary: Color(0xFF4ADE80),
    primaryForeground: Color(0xFF0B1811),
    foreground: Color(0xFFE2F2E8),
    muted: Color(0xFF92B8A0),
    warning: Color(0xFFE8B84A),
    destructive: Color(0xFFE85454),
    success: Color(0xFF4ADE80),
    chartBlue: Color(0xFF4A8AE8),
  );

  static const pink = AppColors(
    background: Color(0xFF20121D),
    card: Color(0xFF281724),
    sidebar: Color(0xFF1A0C17),
    surface: Color(0xFF351F30),
    border: Color(0xFF53304A),
    primary: Color(0xFFF472B6),
    primaryForeground: Color(0xFF1A0C17),
    foreground: Color(0xFFFCE7F3),
    muted: Color(0xFFC29BB4),
    warning: Color(0xFFFBBF24),
    destructive: Color(0xFFF43F5E),
    success: Color(0xFF34D399),
    chartBlue: Color(0xFFC084FC),
  );

  static const yellowGrey = AppColors(
    background: Color(0xFF1E2022),
    card: Color(0xFF25282B),
    sidebar: Color(0xFF181A1C),
    surface: Color(0xFF2E3236),
    border: Color(0xFF3F444A),
    primary: Color(0xFFFACC15),
    primaryForeground: Color(0xFF181A1C),
    foreground: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    warning: Color(0xFFF59E0B),
    destructive: Color(0xFFEF4444),
    success: Color(0xFF34D399),
    chartBlue: Color(0xFF60A5FA),
  );

  static const cyberpunk = AppColors(
    background: Color(0xFF0B0718),
    card: Color(0xFF140E29),
    sidebar: Color(0xFF080512),
    surface: Color(0xFF1D153B),
    border: Color(0xFF3B2870),
    primary: Color(0xFF00F0FF),
    primaryForeground: Color(0xFF080512),
    foreground: Color(0xFFF3E8FF),
    muted: Color(0xFFB49CE0),
    warning: Color(0xFFFFE600),
    destructive: Color(0xFFFF2A85),
    success: Color(0xFF39FF14),
    chartBlue: Color(0xFFFF2A85),
  );

  static const retroAmber = AppColors(
    background: Color(0xFF14100A),
    card: Color(0xFF1C160E),
    sidebar: Color(0xFF0F0C07),
    surface: Color(0xFF261E13),
    border: Color(0xFF4A3920),
    primary: Color(0xFFFFB000),
    primaryForeground: Color(0xFF14100A),
    foreground: Color(0xFFFFE4B5),
    muted: Color(0xFFC8A878),
    warning: Color(0xFFFFD166),
    destructive: Color(0xFFE85D3F),
    success: Color(0xFFA3D977),
    chartBlue: Color(0xFFFF8C42),
  );

  static const light = AppColors(
    background: Color(0xFFF0F0F8),
    card: Color(0xFFE8E8F4),
    sidebar: Color(0xFFE2E2EE),
    surface: Color(0xFFDADAEA),
    border: Color(0xFFCCCCDE),
    primary: Color(0xFF0D8F6F),
    primaryForeground: Color(0xFFFFFFFF),
    foreground: Color(0xFF1A1A2E),
    muted: Color(0xFF5A5A7A),
    warning: Color(0xFFAA6010),
    destructive: Color(0xFFCC2233),
    success: Color(0xFF0D8F6F),
    chartBlue: Color(0xFF2A5AB0),
  );

  static const warmLight = AppColors(
    background: Color(0xFFEBE5D9),
    card: Color(0xFFE3DCCD),
    sidebar: Color(0xFFDDD5C4),
    surface: Color(0xFFD5CCB9),
    border: Color(0xFFC2B7A3),
    primary: Color(0xFF2F6F5E),
    primaryForeground: Color(0xFFFAF7F0),
    foreground: Color(0xFF2E2A24),
    muted: Color(0xFF61584C),
    warning: Color(0xFF9C5E14),
    destructive: Color(0xFFB53B38),
    destructiveForeground: Color(0xFFFAF7F0),
    success: Color(0xFF2F7354),
    chartBlue: Color(0xFF3A6A94),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? card,
    Color? sidebar,
    Color? surface,
    Color? border,
    Color? primary,
    Color? primaryForeground,
    Color? foreground,
    Color? muted,
    Color? warning,
    Color? destructive,
    Color? destructiveForeground,
    Color? success,
    Color? chartBlue,
  }) {
    return AppColors(
      background: background ?? this.background,
      card: card ?? this.card,
      sidebar: sidebar ?? this.sidebar,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primaryForeground: primaryForeground ?? this.primaryForeground,
      foreground: foreground ?? this.foreground,
      muted: muted ?? this.muted,
      warning: warning ?? this.warning,
      destructive: destructive ?? this.destructive,
      destructiveForeground:
          destructiveForeground ?? this.destructiveForeground,
      success: success ?? this.success,
      chartBlue: chartBlue ?? this.chartBlue,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryForeground: Color.lerp(
        primaryForeground,
        other.primaryForeground,
        t,
      )!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      destructiveForeground: Color.lerp(
        destructiveForeground,
        other.destructiveForeground,
        t,
      )!,
      success: Color.lerp(success, other.success, t)!,
      chartBlue: Color.lerp(chartBlue, other.chartBlue, t)!,
    );
  }
}

/// Convenience extension on [BuildContext] to access [AppColors].
extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.darkBlue;
}

/// Main application theme definitions and centralized typography tokens.
class AppTheme {
  static const String uiFontFamily = 'Segoe UI';
  static const List<String> uiFontFallback = [
    'Segoe UI',
    'SF Pro Text',
    'Roboto',
    'sans-serif',
  ];

  static const String monoFontFamily = 'Consolas';
  static const List<String> monoFontFallback = [
    'Consolas',
    'Menlo',
    'Monaco',
    'Courier New',
    'monospace',
  ];

  /// Builds a monospace [TextStyle] with cross-platform fallbacks.
  static TextStyle monoTextStyle({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontFamilyFallback: monoFontFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData get lightTheme => _build(AppColors.light, Brightness.light);
  static ThemeData get warmLightTheme =>
      _build(AppColors.warmLight, Brightness.light);
  static ThemeData get darkTheme => _build(AppColors.dark, Brightness.dark);
  static ThemeData get darkBlueTheme =>
      _build(AppColors.darkBlue, Brightness.dark);
  static ThemeData get greenTheme => _build(AppColors.green, Brightness.dark);
  static ThemeData get mediumTheme => _build(AppColors.medium, Brightness.dark);
  static ThemeData get pinkTheme => _build(AppColors.pink, Brightness.dark);
  static ThemeData get yellowGreyTheme =>
      _build(AppColors.yellowGrey, Brightness.dark);
  static ThemeData get cyberpunkTheme =>
      _build(AppColors.cyberpunk, Brightness.dark);
  static ThemeData get retroAmberTheme =>
      _build(AppColors.retroAmber, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final borderSide = BorderSide(color: c.border);
    final focusedSide = BorderSide(color: c.primary, width: 1.5);
    final errorSide = BorderSide(color: c.destructive, width: 1.5);

    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: c.background,
      fontFamily: uiFontFamily,
      fontFamilyFallback: uiFontFallback,
      focusColor: c.primary.withValues(alpha: 0.18),
      hoverColor: c.primary.withValues(alpha: 0.08),
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.primary,
        brightness: brightness,
        primary: c.primary,
        onPrimary: c.primaryForeground,
        surface: c.card,
        onSurface: c.foreground,
        error: c.destructive,
        onError: c.destructiveForeground,
      ),
      extensions: [c],
      cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: borderSide,
        ),
      ),
      dividerColor: c.border,
      textTheme: TextTheme(
        titleLarge: TextStyle(
          color: c.foreground,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: c.foreground,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(color: c.foreground, fontSize: 14),
        bodyMedium: TextStyle(color: c.foreground, fontSize: 13),
        bodySmall: TextStyle(color: c.muted, fontSize: 11),
        labelSmall: monoTextStyle(
          color: c.muted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.1,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: c.surface,
        hintStyle: TextStyle(fontSize: 12, color: c.muted),
        labelStyle: TextStyle(fontSize: 12, color: c.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: borderSide,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: borderSide,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: focusedSide,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: errorSide,
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: errorSide,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        backgroundColor: c.card,
        contentTextStyle: TextStyle(color: c.foreground, fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.primaryForeground,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(c.foreground),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return focusedSide;
            }
            return borderSide;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12)),
        ),
      ),
    );
  }
}

/// Builds an xterm [TerminalTheme] mapped from [AppColors] for high-contrast output.
TerminalTheme buildTerminalTheme(AppColors c, Brightness brightness) {
  final isLight = brightness == Brightness.light;
  return TerminalTheme(
    cursor: c.primary,
    selection: c.primary.withValues(alpha: 0.30),
    foreground: c.foreground,
    background: c.card,
    black: isLight ? const Color(0xFF2E2E2E) : const Color(0xFF000000),
    red: isLight ? const Color(0xFFC72E2E) : const Color(0xFFCD3131),
    green: isLight ? const Color(0xFF0B8A3E) : const Color(0xFF0DBC79),
    yellow: isLight ? const Color(0xFF8A6D0B) : const Color(0xFFE5E510),
    blue: isLight ? const Color(0xFF1C5DD8) : const Color(0xFF2472C8),
    magenta: isLight ? const Color(0xFFA021A0) : const Color(0xFFBC3FBC),
    cyan: isLight ? const Color(0xFF0A7E8C) : const Color(0xFF11A8CD),
    white: isLight ? const Color(0xFF2E2E2E) : const Color(0xFFE5E5E5),
    brightBlack: isLight ? const Color(0xFF6A6A6A) : const Color(0xFF666666),
    brightRed: const Color(0xFFF14C4C),
    brightGreen: const Color(0xFF23D18B),
    brightYellow: isLight ? const Color(0xFF9A7A0A) : const Color(0xFFF5F543),
    brightBlue: const Color(0xFF3B8EEA),
    brightMagenta: const Color(0xFFD670D6),
    brightCyan: const Color(0xFF29B8DB),
    brightWhite: isLight ? const Color(0xFF1A1A1A) : const Color(0xFFFFFFFF),
    searchHitBackground: c.warning,
    searchHitBackgroundCurrent: c.primary,
    searchHitForeground: c.primaryForeground,
  );
}
