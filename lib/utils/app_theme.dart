import 'package:flutter/material.dart';

class AppTheme {
  // Primary Colors
  static const Color mychanicBlue = Color(0xFF1A365D);
  static const Color techBlue = Color(0xFF2563EB);
  static const Color successGreen = Color(0xFF059669);
  static const Color warningOrange = Color(0xFFD97706);
  static const Color errorRed = Color(0xFFDC2626);

  // Neutral Colors
  static const Color charcoal = Color(0xFF374151);
  static const Color darkGray = Color(0xFF4B5563);
  static const Color mediumGray = Color(0xFF6B7280);
  static const Color lightGray = Color(0xFFE5E7EB);
  static const Color backgroundGray = Color(0xFFF9FAFB);
  static const Color pureWhite = Color(0xFFFFFFFF);

  // Aliases for backward compatibility
  static const Color primaryColor = mychanicBlue;

  // Semantic Colors
  static const Color dtcCode = Color(0xFF7C3AED);
  static const Color vehicleInfo = Color(0xFF0891B2);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: mychanicBlue,
        brightness: Brightness.light,
        primary: mychanicBlue,
        secondary: techBlue,
        surface: pureWhite,
        error: errorRed,
      ),
      
      // App Bar Theme
      appBarTheme: const AppBarTheme(
        backgroundColor: mychanicBlue,
        foregroundColor: pureWhite,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: pureWhite,
        ),
      ),

      // Text Theme
      textTheme: const TextTheme(
        // H1 - Page Headers
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: mychanicBlue,
          height: 1.2,
        ),
        
        // H2 - Section Headers
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: charcoal,
          height: 1.3,
        ),
        
        // H3 - Subsection Headers
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: charcoal,
          height: 1.4,
        ),
        
        // Body Large - Primary text
        bodyLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.normal,
          color: charcoal,
          height: 1.5,
        ),
        
        // Body Medium - Secondary text
        bodyMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.normal,
          color: mediumGray,
          height: 1.5,
        ),
        
        // Body Small - Captions
        bodySmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.normal,
          color: mediumGray,
          height: 1.4,
        ),
        
        // Labels
        labelLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: charcoal,
        ),
      ),

      // Card Theme
      cardTheme: CardThemeData(
        color: pureWhite,
        elevation: 2,
        shadowColor: charcoal.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),

      // Elevated Button Theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: techBlue,
          foregroundColor: pureWhite,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Outlined Button Theme
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: techBlue,
          side: const BorderSide(color: techBlue, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Input Decoration Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: lightGray),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: lightGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: techBlue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: errorRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: errorRed, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: const TextStyle(color: mediumGray),
        hintStyle: const TextStyle(color: mediumGray),
      ),

      // Chip Theme
      chipTheme: ChipThemeData(
        backgroundColor: lightGray,
        selectedColor: techBlue,
        disabledColor: lightGray.withValues(alpha: 0.5),
        labelStyle: const TextStyle(color: charcoal),
        secondaryLabelStyle: const TextStyle(color: pureWhite),
        brightness: Brightness.light,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),

      // Bottom Navigation Bar Theme
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: pureWhite,
        selectedItemColor: techBlue,
        unselectedItemColor: mediumGray,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),

      // Scaffold Background
      scaffoldBackgroundColor: backgroundGray,
      
      // Divider Theme
      dividerTheme: const DividerThemeData(
        color: lightGray,
        thickness: 1,
      ),
    );
  }

  // Status-specific colors for diagnostic steps
  static Color getStepStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'passed':
        return successGreen;
      case 'failed':
        return errorRed;
      case 'warning':
        return warningOrange;
      case 'pending':
        return mediumGray;
      case 'skipped':
        return mediumGray;
      default:
        return charcoal;
    }
  }

  // DTC-specific styling
  static TextStyle get dtcCodeStyle => const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: dtcCode,
    fontFamily: 'monospace',
  );

  // Vehicle info styling
  static TextStyle get vehicleInfoStyle => const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: vehicleInfo,
  );
}
