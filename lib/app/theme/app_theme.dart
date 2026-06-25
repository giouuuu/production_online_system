import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';

class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  const AppThemeTokens({
    required this.surfaceMuted,
    required this.surfaceStrong,
    required this.outlineSoft,
    required this.heroGradient,
    required this.pagePadding,
    required this.sectionGap,
    required this.cardRadius,
    required this.pillRadius,
  });

  final Color surfaceMuted;
  final Color surfaceStrong;
  final Color outlineSoft;
  final Gradient heroGradient;
  final double pagePadding;
  final double sectionGap;
  final double cardRadius;
  final double pillRadius;

  @override
  AppThemeTokens copyWith({
    Color? surfaceMuted,
    Color? surfaceStrong,
    Color? outlineSoft,
    Gradient? heroGradient,
    double? pagePadding,
    double? sectionGap,
    double? cardRadius,
    double? pillRadius,
  }) {
    return AppThemeTokens(
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceStrong: surfaceStrong ?? this.surfaceStrong,
      outlineSoft: outlineSoft ?? this.outlineSoft,
      heroGradient: heroGradient ?? this.heroGradient,
      pagePadding: pagePadding ?? this.pagePadding,
      sectionGap: sectionGap ?? this.sectionGap,
      cardRadius: cardRadius ?? this.cardRadius,
      pillRadius: pillRadius ?? this.pillRadius,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) {
      return this;
    }

    return AppThemeTokens(
      surfaceMuted:
          Color.lerp(surfaceMuted, other.surfaceMuted, t) ?? surfaceMuted,
      surfaceStrong:
          Color.lerp(surfaceStrong, other.surfaceStrong, t) ?? surfaceStrong,
      outlineSoft: Color.lerp(outlineSoft, other.outlineSoft, t) ?? outlineSoft,
      heroGradient:
          LinearGradient.lerp(
            heroGradient as LinearGradient,
            other.heroGradient as LinearGradient,
            t,
          ) ??
          heroGradient,
      pagePadding: lerpDouble(pagePadding, other.pagePadding, t) ?? pagePadding,
      sectionGap: lerpDouble(sectionGap, other.sectionGap, t) ?? sectionGap,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t) ?? cardRadius,
      pillRadius: lerpDouble(pillRadius, other.pillRadius, t) ?? pillRadius,
    );
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.black,
      onPrimary: AppColors.white,
      secondary: AppColors.graphite,
      onSecondary: AppColors.white,
      error: Color(0xFFB3261E),
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.black,
      surfaceContainerHighest: AppColors.cloud,
      onSurfaceVariant: AppColors.steel,
      outline: AppColors.silver,
      outlineVariant: AppColors.pearl,
      shadow: Color(0x14000000),
      scrim: Color(0x80000000),
      inverseSurface: AppColors.black,
      onInverseSurface: AppColors.white,
      inversePrimary: AppColors.cloud,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.cloud,
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          height: 1.05,
        ),
        headlineMedium: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
        bodySmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          height: 1.3,
        ),
        labelLarge: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.pearl),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.white,
        side: const BorderSide(color: AppColors.pearl),
        labelStyle: base.textTheme.labelLarge?.copyWith(color: AppColors.black),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.pearl,
        thickness: 1,
        space: 1,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.black,
        unselectedLabelColor: AppColors.steel,
        labelStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
        dividerColor: AppColors.pearl,
        indicatorSize: TabBarIndicatorSize.tab,
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.black,
          foregroundColor: AppColors.white,
          minimumSize: const Size.fromHeight(44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.black,
          minimumSize: const Size.fromHeight(44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          side: const BorderSide(color: AppColors.silver),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      extensions: const <ThemeExtension<dynamic>>[
        AppThemeTokens(
          surfaceMuted: AppColors.cloud,
          surfaceStrong: AppColors.charcoal,
          outlineSoft: AppColors.pearl,
          heroGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[AppColors.white, AppColors.cloud, AppColors.pearl],
          ),
          pagePadding: 20,
          sectionGap: 20,
          cardRadius: 24,
          pillRadius: 999,
        ),
      ],
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.white,
      onPrimary: AppColors.black,
      secondary: AppColors.silver,
      onSecondary: AppColors.black,
      error: Color(0xFFF2B8B5),
      onError: AppColors.black,
      surface: AppColors.black,
      onSurface: AppColors.white,
      surfaceContainerHighest: AppColors.charcoal,
      onSurfaceVariant: AppColors.silver,
      outline: AppColors.graphite,
      outlineVariant: AppColors.slate,
      shadow: Color(0x40000000),
      scrim: Color(0x99000000),
      inverseSurface: AppColors.white,
      onInverseSurface: AppColors.black,
      inversePrimary: AppColors.black,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.charcoal,
      textTheme: light().textTheme.apply(
        bodyColor: AppColors.white,
        displayColor: AppColors.white,
      ),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.black,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF16191C),
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.graphite),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.charcoal,
        side: const BorderSide(color: AppColors.graphite),
        labelStyle: base.textTheme.labelLarge?.copyWith(color: AppColors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.graphite,
        thickness: 1,
        space: 1,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.white,
        unselectedLabelColor: AppColors.silver,
        labelStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
        dividerColor: AppColors.graphite,
        indicatorSize: TabBarIndicatorSize.tab,
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.black,
          minimumSize: const Size.fromHeight(44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.white,
          minimumSize: const Size.fromHeight(44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          side: const BorderSide(color: AppColors.graphite),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      extensions: const <ThemeExtension<dynamic>>[
        AppThemeTokens(
          surfaceMuted: AppColors.charcoal,
          surfaceStrong: AppColors.black,
          outlineSoft: AppColors.graphite,
          heroGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AppColors.charcoal,
              AppColors.black,
              AppColors.graphite,
            ],
          ),
          pagePadding: 20,
          sectionGap: 20,
          cardRadius: 24,
          pillRadius: 999,
        ),
      ],
    );
  }
}

extension AppThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  bool get isDarkMode => theme.brightness == Brightness.dark;

  AppThemeTokens get tokens =>
      theme.extension<AppThemeTokens>() ??
      const AppThemeTokens(
        surfaceMuted: AppColors.cloud,
        surfaceStrong: AppColors.charcoal,
        outlineSoft: AppColors.pearl,
        heroGradient: LinearGradient(
          colors: <Color>[AppColors.white, AppColors.cloud],
        ),
        pagePadding: 20,
        sectionGap: 20,
        cardRadius: 24,
        pillRadius: 999,
      );

  Color get shellScaffoldColor =>
      isDarkMode ? AppColors.charcoal : AppColors.cloud;

  Color get shellPanelColor => isDarkMode ? AppColors.black : AppColors.white;

  Color get shellPanelMutedColor =>
      isDarkMode ? const Color(0xFF16191C) : AppColors.cloud;

  Color get shellCanvasColor =>
      isDarkMode ? const Color(0xFF121212) : AppColors.white;

  Color get shellBorderColor =>
      isDarkMode ? AppColors.graphite : AppColors.pearl;

  Color get shellPrimaryTextColor =>
      isDarkMode ? AppColors.white : AppColors.black;

  Color get shellMutedTextColor =>
      isDarkMode ? AppColors.silver : AppColors.steel;

  Color get shellSoftTextColor => isDarkMode ? AppColors.ash : AppColors.slate;

  Color get shellAccentColor => isDarkMode ? AppColors.white : AppColors.black;
}
