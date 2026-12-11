import 'package:flutter/material.dart';

/// 构建亮色主题 — 温润纸张 · 呼吸感
ThemeData buildLightTheme(Color primaryColor) {
  return ThemeData(
    scaffoldBackgroundColor: const Color(0xFFF9F8F6),
    colorScheme: ColorScheme(
      brightness: Brightness.light,
      primary: primaryColor,
      onPrimary: primaryColor.computeLuminance() > 0.5
          ? const Color(0xFF3A1A22)
          : Colors.white,
      secondary: primaryColor,
      onSecondary: const Color(0xFF3A1A22),
      surface: const Color(0xFFF9F8F6),
      onSurface: const Color(0xFF333333),
      error: const Color(0xFFC44A4A),
      onError: Colors.white,
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: Color(0xFF333333),
        height: 1.2,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: Color(0xFF333333),
        height: 1.25,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Color(0xFF333333),
        height: 1.35,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: Color(0xFF333333),
        height: 1.4,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: Color(0xFF4A4A4A),
        height: 1.6,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: Color(0xFF6A6A66),
        height: 1.6,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: Color(0xFF9A9A96),
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xFF8A8A86),
        height: 1.4,
        letterSpacing: 0.5,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: Color(0xFF8E8E96),
        height: 1.3,
        letterSpacing: 0.3,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFF9F8F6),
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFF333333),
        fontSize: 22,
        height: 1.3,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Color(0xFF333333)),
      actionsIconTheme: IconThemeData(color: Color(0xFF333333)),
    ),
    iconTheme: const IconThemeData(color: Color(0xFF8A8A86)),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      color: Colors.white,
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFFF9F8F6),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: primaryColor,
            height: 1.3,
          );
        }
        return const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: Color(0xFF8A8A86),
          height: 1.3,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(color: primaryColor, size: 24);
        }
        return const IconThemeData(color: Color(0xFF8A8A86), size: 24);
      }),
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE8E8E5),
      thickness: 0.5,
      space: 1,
    ),
    useMaterial3: true,
  );
}

/// 构建暗色主题 — 温润暖夜 · 呼吸感
ThemeData buildDarkTheme(Color primaryColor) {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF1C1C1A),
    colorScheme: ColorScheme(
      brightness: Brightness.dark,
      primary: primaryColor,
      onPrimary: primaryColor.computeLuminance() > 0.5
          ? const Color(0xFF3A1A22)
          : Colors.white,
      secondary: primaryColor,
      onSecondary: const Color(0xFF3A1A22),
      surface: const Color(0xFF1C1C1A),
      onSurface: const Color(0xFFEDEDF0),
      error: const Color(0xFFE57373),
      onError: const Color(0xFF1A1A1A),
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: Color(0xFFEDEDF0),
        height: 1.2,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: Color(0xFFEDEDF0),
        height: 1.25,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Color(0xFFEDEDF0),
        height: 1.35,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: Color(0xFFEDEDF0),
        height: 1.4,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: Color(0xFFEDEDF0),
        height: 1.6,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: Color(0xFFC8C8CC),
        height: 1.6,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: Color(0xFF7A7A82),
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xFF7A7A82),
        height: 1.4,
        letterSpacing: 0.5,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: Color(0xFF6B6B76),
        height: 1.3,
        letterSpacing: 0.3,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF1C1C1A),
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFFEDEDF0),
        fontSize: 22,
        height: 1.3,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Color(0xFFEDEDF0)),
      actionsIconTheme: IconThemeData(color: Color(0xFFEDEDF0)),
    ),
    iconTheme: const IconThemeData(color: Color(0xFF8E8E96)),
    primaryIconTheme: const IconThemeData(color: Color(0xFFEDEDF0)),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      color: const Color(0xFF24242C),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF1C1C1A),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: primaryColor,
          );
        }
        return const TextStyle(fontSize: 11, color: Color(0xFF6B6B76));
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(color: primaryColor);
        }
        return const IconThemeData(color: Color(0xFF6B6B76));
      }),
    ),
    bottomAppBarTheme: const BottomAppBarThemeData(color: Color(0xFF1C1C1A)),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF24242C),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Color(0xFFEDEDF0),
      ),
      contentTextStyle: const TextStyle(fontSize: 14, color: Color(0xFF8E8E96)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF24242C),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF333338)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF333338)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primaryColor),
      ),
      labelStyle: const TextStyle(color: Color(0xFF8E8E96)),
      hintStyle: const TextStyle(color: Color(0xFF6B6B76)),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF24242C),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF333338)),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: const Color(0xFF24242C),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(color: Color(0xFFEDEDF0), fontSize: 14),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStateProperty.all(const Color(0xFF24242C)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primaryColor;
        }
        return Colors.grey.shade500;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primaryColor.withValues(alpha: 0.3);
        }
        return const Color(0xFF333338);
      }),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFF24242C),
      labelStyle: const TextStyle(color: Color(0xFFEDEDF0)),
      secondaryLabelStyle: const TextStyle(color: Color(0xFF8E8E96)),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: const Color(0xFFEDEDF0),
        backgroundColor: primaryColor,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: primaryColor,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: primaryColor),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFEDEDF0),
        side: const BorderSide(color: Color(0xFF333338)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      checkColor: WidgetStateProperty.all(Colors.white),
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primaryColor;
        }
        return const Color(0xFF333338);
      }),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primaryColor;
        }
        return const Color(0xFF8E8E96);
      }),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primaryColor,
      circularTrackColor: const Color(0xFF333338),
      linearTrackColor: const Color(0xFF333338),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF333338), space: 1),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: const Color(0xFF24242C),
      headerBackgroundColor: const Color(0xFF1C1C1A),
      headerForegroundColor: const Color(0xFFEDEDF0),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.white;
        }
        return const Color(0xFFEDEDF0);
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primaryColor;
        }
        return null;
      }),
      todayForegroundColor: WidgetStateProperty.all(primaryColor),
      surfaceTintColor: Colors.transparent,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: const Color(0xFF24242C),
      hourMinuteColor: const Color(0xFF1C1C1A),
      hourMinuteTextColor: const Color(0xFFEDEDF0),
      dayPeriodTextColor: const Color(0xFFEDEDF0),
      dialHandColor: primaryColor,
      dialBackgroundColor: const Color(0xFF1C1C1A),
      dialTextColor: const Color(0xFFEDEDF0),
      entryModeIconColor: primaryColor,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF24242C),
      contentTextStyle: const TextStyle(color: Color(0xFFEDEDF0)),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF24242C),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(color: Color(0xFFEDEDF0), fontSize: 12),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF1C1C1A),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: primaryColor,
      unselectedLabelColor: const Color(0xFF6B6B76),
      indicatorColor: primaryColor,
    ),
  );
}

/// 构建液态玻璃 · 亮色主题
ThemeData buildLiquidLightTheme(Color primaryColor) {
  return buildLightTheme(primaryColor).copyWith(
    scaffoldBackgroundColor: const Color(0xFFF2F2F7),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFF333333),
        fontSize: 22,
        height: 1.3,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Color(0xFF333333)),
      actionsIconTheme: IconThemeData(color: Color(0xFF333333)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0xCCFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xF0FFFFFF),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xF0FFFFFF),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
  );
}

/// 构建液态玻璃 · 暗色主题
ThemeData buildLiquidDarkTheme(Color primaryColor) {
  return buildDarkTheme(primaryColor).copyWith(
    scaffoldBackgroundColor: const Color(0xFF0F0F12),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFFEDEDF0),
        fontSize: 22,
        height: 1.3,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Color(0xFFEDEDF0)),
      actionsIconTheme: IconThemeData(color: Color(0xFFEDEDF0)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0xCC24242C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xF024242C),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xF024242C),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
  );
}

/// liquid 模式滚动行为：禁用 Android stretch overscroll。
class NoOverscrollScrollBehavior extends MaterialScrollBehavior {
  const NoOverscrollScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}
