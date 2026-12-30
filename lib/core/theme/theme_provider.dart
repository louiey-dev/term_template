import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import 'app_theme.dart';

/// Supported application theme modes.
enum AppThemeMode {
  light('Light', Icons.light_mode_outlined),
  warmLight('Warm Light', Icons.wb_twilight_outlined),
  dark('Dark', Icons.dark_mode_outlined),
  darkBlue('Dark Blue', Icons.nights_stay_outlined),
  medium('Medium', Icons.brightness_medium_outlined),
  green('Green', Icons.eco_outlined),
  pink('Pink', Icons.favorite_outline),
  yellowGrey('Yellow Grey', Icons.wb_sunny_outlined),
  cyberpunk('Cyberpunk', Icons.electric_bolt_outlined),
  retroAmber('Retro Amber', Icons.tungsten_outlined);

  const AppThemeMode(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Returns the [ThemeData] corresponding to this mode.
  ThemeData get themeData => switch (this) {
    AppThemeMode.light => AppTheme.lightTheme,
    AppThemeMode.warmLight => AppTheme.warmLightTheme,
    AppThemeMode.dark => AppTheme.darkTheme,
    AppThemeMode.darkBlue => AppTheme.darkBlueTheme,
    AppThemeMode.medium => AppTheme.mediumTheme,
    AppThemeMode.green => AppTheme.greenTheme,
    AppThemeMode.pink => AppTheme.pinkTheme,
    AppThemeMode.yellowGrey => AppTheme.yellowGreyTheme,
    AppThemeMode.cyberpunk => AppTheme.cyberpunkTheme,
    AppThemeMode.retroAmber => AppTheme.retroAmberTheme,
  };

  /// Returns the next [AppThemeMode] in the cycle:
  /// light -> dark -> darkBlue -> medium -> green -> pink -> yellowGrey -> light.
  AppThemeMode get next =>
      AppThemeMode.values[(index + 1) % AppThemeMode.values.length];
}

/// Provider for managing application theme mode (light, dark, darkBlue, medium, green, pink, yellowGrey),
/// persisted in the `app_settings` Hive box.
final themeModeProvider = NotifierProvider<ThemeModeNotifier, AppThemeMode>(
  ThemeModeNotifier.new,
);

/// Notifier that handles theme mode state and persistence.
class ThemeModeNotifier extends Notifier<AppThemeMode> {
  static const _key = 'theme_mode';

  @override
  AppThemeMode build() {
    if (Hive.isBoxOpen('app_settings')) {
      return _parse(Hive.box<String>('app_settings').get(_key));
    }
    return AppThemeMode.darkBlue;
  }

  /// Sets the active [AppThemeMode] and persists it to Hive.
  void set(AppThemeMode mode) {
    state = mode;
    if (Hive.isBoxOpen('app_settings')) {
      Hive.box<String>('app_settings').put(_key, mode.name);
    }
  }

  /// Cycles through light, dark, darkBlue, medium, green, pink, and yellowGrey themes.
  void toggle() => set(state.next);

  AppThemeMode _parse(String? raw) => switch (raw) {
    'light' => AppThemeMode.light,
    'warmLight' => AppThemeMode.warmLight,
    'dark' => AppThemeMode.dark,
    'darkBlue' => AppThemeMode.darkBlue,
    'medium' => AppThemeMode.medium,
    'green' => AppThemeMode.green,
    'pink' => AppThemeMode.pink,
    'yellowGrey' => AppThemeMode.yellowGrey,
    'cyberpunk' => AppThemeMode.cyberpunk,
    'retroAmber' => AppThemeMode.retroAmber,
    _ => AppThemeMode.darkBlue,
  };
}
