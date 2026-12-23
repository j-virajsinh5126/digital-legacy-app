
import 'package:flutter/material.dart';

/// Central visual system for Digital Legacy.
class AppTheme {
  AppTheme._();

  // --------------------------------------------------
  // COLORS
  // --------------------------------------------------

  static const Color electricBlue = Color(0xFF007AFF);
  static const Color skyCyan = Color(0xFF00C6FF);
  static const Color royalBlue = Color(0xFF0052CC);
  static const Color mediumBlue = Color(0xFF2563EB);
  static const Color lightBlue = Color(0xFF60A5FA);
  static const Color deepBlue = Color(0xFF1E3A8A);

  static const Color pageBackground = Color(0xFFF5F7FF);
  static const Color softBlue = Color(0xFFEBF4FF);
  static const Color borderBlue = Color(0xFFD8E6FF);

  static const Color primaryText = Color(0xFF0F172A);
  static const Color secondaryText = Color(0xFF475569);
  static const Color mutedText = Color(0xFF94A3B8);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBackground = Color(0xFFFEF2F2);

  // --------------------------------------------------
  // SHARED BUTTON SHAPES
  // --------------------------------------------------

  static RoundedRectangleBorder get buttonShape =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      );

  static RoundedRectangleBorder get dialogShape =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      );

  // --------------------------------------------------
  // LIGHT THEME
  // --------------------------------------------------

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,

    scaffoldBackgroundColor: pageBackground,

    colorScheme: const ColorScheme(
      brightness: Brightness.light,
      primary: electricBlue,
      onPrimary: Colors.white,
      secondary: skyCyan,
      onSecondary: deepBlue,
      error: danger,
      onError: Colors.white,
      surface: Colors.white,
      onSurface: primaryText,
      outline: borderBlue,
      surfaceContainerHighest: Color(0xFFE8EEF9),
    ),

    // TYPOGRAPHY

    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w800,
      ),
      headlineMedium: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w800,
      ),
      headlineSmall: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w800,
      ),
      titleLarge: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w700,
      ),
      titleSmall: TextStyle(
        color: primaryText,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: primaryText),
      bodyMedium: TextStyle(color: secondaryText),
      bodySmall: TextStyle(color: secondaryText),
    ),

    // APP BAR

    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: primaryText,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: primaryText,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),

    // CARDS

    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(
          color: Color(0xFFE8EEF9),
        ),
      ),
    ),

    // INPUT FIELDS

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: mutedText),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: borderBlue),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: borderBlue),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: electricBlue,
          width: 1.6,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: danger),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: danger,
          width: 1.6,
        ),
      ),

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
    ),

    // ELEVATED BUTTONS

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: electricBlue,
        disabledBackgroundColor: lightBlue,
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 14,
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: buttonShape,
      ),
    ),

    // FILLED BUTTONS

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: electricBlue,
        disabledBackgroundColor: lightBlue,
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 14,
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: buttonShape,
      ),
    ),

    // OUTLINED BUTTONS

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: secondaryText,
        backgroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 14,
        ),
        side: const BorderSide(
          color: Color(0xFFCBD5E1),
          width: 1.2,
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: buttonShape,
      ),
    ),

    // TEXT BUTTONS

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: royalBlue,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: buttonShape,
      ),
    ),

    // DIALOGS

    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: dialogShape,
      titleTextStyle: const TextStyle(
        color: primaryText,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: const TextStyle(
        color: secondaryText,
        fontSize: 14,
        height: 1.5,
      ),
    ),

    // NAVIGATION BAR

    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      backgroundColor: Colors.white,
      indicatorColor: softBlue,
      elevation: 8,

      labelTextStyle:
          WidgetStateProperty.resolveWith((states) {
        final selected =
            states.contains(WidgetState.selected);

        return TextStyle(
          fontSize: 11,
          fontWeight:
              selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? royalBlue : secondaryText,
        );
      }),

      iconTheme:
          WidgetStateProperty.resolveWith((states) {
        final selected =
            states.contains(WidgetState.selected);

        return IconThemeData(
          color: selected ? royalBlue : secondaryText,
          size: 23,
        );
      }),
    ),

    // DIVIDERS

    dividerTheme: const DividerThemeData(
      color: Color(0xFFE8EEF9),
      thickness: 1,
    ),

    // SNACKBARS

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );

  // --------------------------------------------------
  // DARK THEME
  // --------------------------------------------------

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,

    scaffoldBackgroundColor: const Color(0xFF0B1120),

    colorScheme: const ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF60A5FA),
      onPrimary: Color(0xFF071426),
      secondary: Color(0xFF38BDF8),
      onSecondary: Color(0xFF071426),
      error: Color(0xFFF87171),
      onError: Color(0xFF1F0808),
      surface: Color(0xFF172033),
      onSurface: Color(0xFFF1F5F9),
      outline: Color(0xFF334155),
      surfaceContainerHighest: Color(0xFF253247),
    ),

    // TYPOGRAPHY

    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w800,
      ),
      headlineMedium: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w800,
      ),
      headlineSmall: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w800,
      ),
      titleLarge: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w700,
      ),
      titleSmall: TextStyle(
        color: Color(0xFFF8FAFC),
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: Color(0xFFE2E8F0)),
      bodyMedium: TextStyle(color: Color(0xFFCBD5E1)),
      bodySmall: TextStyle(color: Color(0xFF94A3B8)),
    ),

    // APP BAR

    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: Color(0xFFF8FAFC),
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: Color(0xFFF8FAFC),
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),

    // CARDS

    cardTheme: CardThemeData(
      color: const Color(0xFF172033),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(
          color: Color(0xFF334155),
        ),
      ),
    ),

    // INPUT FIELDS

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF172033),
      hintStyle: const TextStyle(
        color: Color(0xFF94A3B8),
      ),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Color(0xFF334155),
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Color(0xFF334155),
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Color(0xFF60A5FA),
          width: 1.6,
        ),
      ),
    ),

    // ELEVATED BUTTONS

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF2563EB),
        minimumSize: const Size(0, 50),
        elevation: 0,
        shape: buttonShape,
      ),
    ),

    // FILLED BUTTONS

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF2563EB),
        minimumSize: const Size(0, 50),
        elevation: 0,
        shape: buttonShape,
      ),
    ),

    // OUTLINED BUTTONS

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFE2E8F0),
        side: const BorderSide(
          color: Color(0xFF475569),
        ),
        minimumSize: const Size(0, 50),
        shape: buttonShape,
      ),
    ),

    // TEXT BUTTONS

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF60A5FA),
        shape: buttonShape,
      ),
    ),

    // DIALOGS

    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF172033),
      surfaceTintColor: Colors.transparent,
      shape: dialogShape,
      titleTextStyle: const TextStyle(
        color: Color(0xFFF8FAFC),
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: const TextStyle(
        color: Color(0xFFCBD5E1),
        fontSize: 14,
        height: 1.5,
      ),
    ),

    // NAVIGATION BAR

    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      backgroundColor: const Color(0xFF172033),
      indicatorColor: const Color(0xFF263D5C),
      elevation: 8,

      labelTextStyle:
          WidgetStateProperty.resolveWith((states) {
        final selected =
            states.contains(WidgetState.selected);

        return TextStyle(
          fontSize: 11,
          fontWeight:
              selected ? FontWeight.w800 : FontWeight.w500,
          color: selected
              ? const Color(0xFF60A5FA)
              : const Color(0xFF94A3B8),
        );
      }),

      iconTheme:
          WidgetStateProperty.resolveWith((states) {
        final selected =
            states.contains(WidgetState.selected);

        return IconThemeData(
          color: selected
              ? const Color(0xFF60A5FA)
              : const Color(0xFF94A3B8),
          size: 23,
        );
      }),
    ),

    // DIVIDERS

    dividerTheme: const DividerThemeData(
      color: Color(0xFF334155),
      thickness: 1,
    ),

    // SNACKBARS

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );
}
