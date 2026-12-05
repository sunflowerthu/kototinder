import 'package:material_ui/material_ui.dart';

final kototinderTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff9d3e2d))
      .copyWith(
        primary: const Color(0xff953b2b),
        secondary: const Color(0xff365346),
        surface: const Color(0xfffbf4e9),
        surfaceContainer: const Color(0xfff3e8d9),
        surfaceContainerHigh: const Color(0xffeee2d1),
        onSurface: const Color(0xff222e27),
        secondaryContainer: const Color(0xffdce9dd),
        onSecondaryContainer: const Color(0xff223e31),
      ),
  appBarTheme: const AppBarThemeData(
    centerTitle: false,
    titleTextStyle: TextStyle(
      fontFamily: 'serif',
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: Color(0xff222e27),
    ),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: Color(0xfff3e8d9),
    indicatorColor: Color(0xffdce9dd),
  ),
);
