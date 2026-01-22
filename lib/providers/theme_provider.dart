import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_palette.dart';

class ThemeProvider extends ChangeNotifier {
  static const _kPalette = "palette_key";

  AppPalette _palette = Palettes.purplePink;

  AppPalette get palette => _palette;

  ThemeData get theme => ThemeData(
    brightness: Brightness.light,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
  );

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString(_kPalette) ?? Palettes.purplePink.key;
    setPalette(Palettes.byKey(key), save: false);
  }

  Future<void> setPalette(AppPalette p, {bool save = true}) async {
    _palette = p;
    AppColors.setPalette(p);
    if (save) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPalette, p.key);
    }
    notifyListeners();
  }
}
