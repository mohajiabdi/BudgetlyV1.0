import 'package:flutter/material.dart';

class AppPalette {
  final String key; // saved in prefs
  final String name;
  final Color primary;
  final Color secondary;

  const AppPalette({
    required this.key,
    required this.name,
    required this.primary,
    required this.secondary,
  });

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primary, secondary],
  );
}

class Palettes {
  // 1) Default mockup
  static const purplePink = AppPalette(
    key: "purple_pink",
    name: "Purple → Pink",
    primary: Color(0xFFA855F7),
    secondary: Color(0xFFEC4899),
  );

  // 2) Indigo Rose (soft)
  static const indigoRose = AppPalette(
    key: "indigo_rose",
    name: "Indigo → Rose",
    primary: Color(0xFF6366F1),
    secondary: Color(0xFFF472B6),
  );

  // 3) Ocean (calm)
  static const ocean = AppPalette(
    key: "ocean",
    name: "Blue → Cyan",
    primary: Color(0xFF3B82F6),
    secondary: Color(0xFF22D3EE),
  );

  // 4) Emerald Sea (soft green)
  static const emeraldSea = AppPalette(
    key: "emerald_sea",
    name: "Emerald → Teal",
    primary: Color(0xFF10B981),
    secondary: Color(0xFF14B8A6),
  );

  // 5) Sage Mint (very soft)
  static const sageMint = AppPalette(
    key: "sage_mint",
    name: "Sage → Mint",
    primary: Color(0xFF34D399),
    secondary: Color(0xFFA7F3D0),
  );

  // 6) Sunset (not neon)
  static const sunset = AppPalette(
    key: "sunset",
    name: "Coral → Pink",
    primary: Color(0xFFFB7185),
    secondary: Color(0xFFF472B6),
  );

  // 7) Warm Gold (premium)
  static const warmGold = AppPalette(
    key: "warm_gold",
    name: "Gold → Amber",
    primary: Color(0xFFF59E0B),
    secondary: Color(0xFFFBBF24),
  );

  // 8) Copper (soft warm)
  static const copper = AppPalette(
    key: "copper",
    name: "Orange → Peach",
    primary: Color(0xFFFB923C),
    secondary: Color(0xFFFECACA),
  );

  // 9) Plum (deep + elegant)
  static const plum = AppPalette(
    key: "plum",
    name: "Plum → Violet",
    primary: Color(0xFF9333EA),
    secondary: Color(0xFF8B5CF6),
  );

  // 10) Midnight (dark-ish but still white UI)
  static const midnight = AppPalette(
    key: "midnight",
    name: "Navy → Indigo",
    primary: Color(0xFF1E3A8A),
    secondary: Color(0xFF6366F1),
  );

  static const all = <AppPalette>[
    purplePink,
    indigoRose,
    ocean,
    emeraldSea,
    sageMint,
    sunset,
    warmGold,
    copper,
    plum,
    midnight,
  ];

  static AppPalette byKey(String key) {
    return all.firstWhere((p) => p.key == key, orElse: () => purplePink);
  }
}
