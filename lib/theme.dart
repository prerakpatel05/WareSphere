import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Core WareSphere brand and semantic colour tokens.
class WareSphereColors {
  WareSphereColors._();

  // Brand palette
  static const Color mustard = Color(0xFFD4A843);
  static const Color mustardHover = Color(0xFFC39632);
  static const Color softMustard = Color(0xFFFAF1D9);
  static const Color charcoal = Color(0xFF202B3C);
  static const Color charcoalElevated = Color(0xFF2A384D);

  // Surfaces (Light)
  static const Color appBackground = Color(0xFFF7F8FA);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color subtleFillLight = Color(0xFFF1F5F9);

  // Surfaces (Dark)
  static const Color darkAppBackground = Color(0xFF111822);
  static const Color darkCardBackground = Color(0xFF1A2332);
  static const Color darkElevatedCard = Color(0xFF222D40);
  static const Color borderDark = Color(0xFF2D3A4F);

  // Typography & semantic
  static const Color primaryTextLight = Color(0xFF202B3C);
  static const Color secondaryText = Color(0xFF64748B);
  static const Color primaryTextDark = Color(0xFFF1F5F9);
  static const Color secondaryTextDark = Color(0xFF94A3B8);

  static const Color success = Color(0xFF23856D);
  static const Color successSoft = Color(0xFFE6F4F0);
  static const Color error = Color(0xFFC74747);
  static const Color errorSoft = Color(0xFFFAE8E8);
  static const Color warning = Color(0xFFB7791F);
  static const Color info = Color(0xFF31648F);
}

/// Consistent spacing scale: 8, 12, 16, 20, 24.
class WareSphereSpacing {
  WareSphereSpacing._();

  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
}

/// Consistent border radius tokens (16–20px cards).
class WareSphereRadius {
  WareSphereRadius._();

  static const double sm = 10.0;
  static const double md = 14.0;
  static const double card = 18.0;
  static const double hero = 20.0;
  static const double sheet = 24.0;
}

class LightModeColors {
  static const lightPrimary = WareSphereColors.charcoal;
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryContainer = WareSphereColors.softMustard;
  static const lightOnPrimaryContainer = WareSphereColors.charcoal;
  static const lightSecondary = WareSphereColors.mustard;
  static const lightOnSecondary = WareSphereColors.charcoal;
  static const lightTertiary = WareSphereColors.success;
  static const lightOnTertiary = Color(0xFFFFFFFF);
  static const lightError = WareSphereColors.error;
  static const lightOnError = Color(0xFFFFFFFF);
  static const lightErrorContainer = WareSphereColors.errorSoft;
  static const lightOnErrorContainer = Color(0xFF5C1919);
  static const lightInversePrimary = WareSphereColors.mustard;
  static const lightShadow = Color(0xFF0F172A);
  static const lightSurface = WareSphereColors.appBackground;
  static const lightOnSurface = WareSphereColors.primaryTextLight;
  static const lightAppBarBackground = WareSphereColors.cardBackground;
}

class DarkModeColors {
  static const darkPrimary = WareSphereColors.mustard;
  static const darkOnPrimary = WareSphereColors.charcoal;
  static const darkPrimaryContainer = WareSphereColors.charcoalElevated;
  static const darkOnPrimaryContainer = WareSphereColors.softMustard;
  static const darkSecondary = WareSphereColors.mustard;
  static const darkOnSecondary = WareSphereColors.charcoal;
  static const darkTertiary = Color(0xFF4CC4A6);
  static const darkOnTertiary = Color(0xFF0A2E25);
  static const darkError = Color(0xFFE57373);
  static const darkOnError = Color(0xFF471010);
  static const darkErrorContainer = Color(0xFF4D1F24);
  static const darkOnErrorContainer = Color(0xFFFDE2E2);
  static const darkInversePrimary = WareSphereColors.charcoal;
  static const darkShadow = Color(0xFF000000);
  static const darkSurface = WareSphereColors.darkAppBackground;
  static const darkOnSurface = WareSphereColors.primaryTextDark;
  static const darkAppBarBackground = WareSphereColors.darkCardBackground;
}

class FontSizes {
  static const double displayLarge = 57.0;
  static const double displayMedium = 45.0;
  static const double displaySmall = 36.0;
  static const double headlineLarge = 30.0;
  static const double headlineMedium = 24.0;
  static const double headlineSmall = 20.0;
  static const double titleLarge = 19.0;
  static const double titleMedium = 16.0;
  static const double titleSmall = 14.0;
  static const double labelLarge = 15.0;
  static const double labelMedium = 13.0;
  static const double labelSmall = 11.0;
  static const double bodyLarge = 16.0;
  static const double bodyMedium = 14.0;
  static const double bodySmall = 12.0;
}

TextTheme _buildInterTextTheme({
  required Color primaryColor,
  required Color secondaryColor,
}) {
  return TextTheme(
    displayLarge: GoogleFonts.inter(
      fontSize: FontSizes.displayLarge,
      fontWeight: FontWeight.w400,
      color: primaryColor,
    ),
    displayMedium: GoogleFonts.inter(
      fontSize: FontSizes.displayMedium,
      fontWeight: FontWeight.w400,
      color: primaryColor,
    ),
    displaySmall: GoogleFonts.inter(
      fontSize: FontSizes.displaySmall,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: primaryColor,
    ),
    headlineLarge: GoogleFonts.inter(
      fontSize: FontSizes.headlineLarge,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: primaryColor,
    ),
    headlineMedium: GoogleFonts.inter(
      fontSize: FontSizes.headlineMedium,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: primaryColor,
    ),
    headlineSmall: GoogleFonts.inter(
      fontSize: FontSizes.headlineSmall,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: primaryColor,
    ),
    titleLarge: GoogleFonts.inter(
      fontSize: FontSizes.titleLarge,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.15,
      color: primaryColor,
    ),
    titleMedium: GoogleFonts.inter(
      fontSize: FontSizes.titleMedium,
      fontWeight: FontWeight.w600,
      color: primaryColor,
    ),
    titleSmall: GoogleFonts.inter(
      fontSize: FontSizes.titleSmall,
      fontWeight: FontWeight.w600,
      color: primaryColor,
    ),
    labelLarge: GoogleFonts.inter(
      fontSize: FontSizes.labelLarge,
      fontWeight: FontWeight.w600,
      color: primaryColor,
    ),
    labelMedium: GoogleFonts.inter(
      fontSize: FontSizes.labelMedium,
      fontWeight: FontWeight.w600,
      color: primaryColor,
    ),
    labelSmall: GoogleFonts.inter(
      fontSize: FontSizes.labelSmall,
      fontWeight: FontWeight.w600,
      color: secondaryColor,
    ),
    bodyLarge: GoogleFonts.inter(
      fontSize: FontSizes.bodyLarge,
      fontWeight: FontWeight.w400,
      color: primaryColor,
    ),
    bodyMedium: GoogleFonts.inter(
      fontSize: FontSizes.bodyMedium,
      fontWeight: FontWeight.w400,
      color: primaryColor,
    ),
    bodySmall: GoogleFonts.inter(
      fontSize: FontSizes.bodySmall,
      fontWeight: FontWeight.w400,
      color: secondaryColor,
    ),
  );
}

ThemeData get lightTheme {
  final textTheme = _buildInterTextTheme(
    primaryColor: WareSphereColors.primaryTextLight,
    secondaryColor: WareSphereColors.secondaryText,
  );
  const colorScheme = ColorScheme.light(
    primary: WareSphereColors.charcoal,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: WareSphereColors.softMustard,
    onPrimaryContainer: WareSphereColors.charcoal,
    secondary: WareSphereColors.mustard,
    onSecondary: WareSphereColors.charcoal,
    secondaryContainer: WareSphereColors.softMustard,
    onSecondaryContainer: WareSphereColors.charcoal,
    tertiary: WareSphereColors.success,
    onTertiary: Color(0xFFFFFFFF),
    error: WareSphereColors.error,
    onError: Color(0xFFFFFFFF),
    errorContainer: WareSphereColors.errorSoft,
    onErrorContainer: Color(0xFF5C1919),
    inversePrimary: WareSphereColors.mustard,
    shadow: LightModeColors.lightShadow,
    surface: WareSphereColors.appBackground,
    onSurface: WareSphereColors.primaryTextLight,
    surfaceVariant: WareSphereColors.cardBackground,
    onSurfaceVariant: WareSphereColors.secondaryText,
    outline: WareSphereColors.borderLight,
    outlineVariant: WareSphereColors.borderLight,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: WareSphereColors.appBackground,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: WareSphereColors.cardBackground,
      foregroundColor: WareSphereColors.charcoal,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: WareSphereColors.charcoal,
        letterSpacing: -0.2,
      ),
      shape: const Border(
        bottom: BorderSide(color: WareSphereColors.borderLight, width: 1),
      ),
    ),
    cardTheme: CardTheme(
      color: WareSphereColors.cardBackground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.card),
        side: const BorderSide(color: WareSphereColors.borderLight, width: 1),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: WareSphereColors.borderLight,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: WareSphereColors.mustard,
        foregroundColor: WareSphereColors.charcoal,
        disabledBackgroundColor: WareSphereColors.borderLight,
        disabledForegroundColor: WareSphereColors.secondaryText,
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WareSphereRadius.md),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: WareSphereColors.charcoal,
        side: const BorderSide(color: WareSphereColors.borderLight),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WareSphereRadius.md),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: WareSphereColors.charcoal,
        textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: WareSphereColors.mustard,
      foregroundColor: WareSphereColors.charcoal,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WareSphereColors.cardBackground,
      hintStyle: GoogleFonts.inter(
        color: WareSphereColors.secondaryText,
        fontSize: 14,
      ),
      labelStyle: GoogleFonts.inter(
        color: WareSphereColors.secondaryText,
        fontSize: 14,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.borderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.mustard, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.error, width: 1.6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: WareSphereColors.cardBackground,
      selectedColor: WareSphereColors.softMustard,
      disabledColor: WareSphereColors.subtleFillLight,
      side: const BorderSide(color: WareSphereColors.borderLight),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
      ),
      labelStyle: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: WareSphereColors.charcoal,
      ),
      checkmarkColor: WareSphereColors.charcoal,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: WareSphereColors.cardBackground,
      surfaceTintColor: Colors.transparent,
      indicatorColor: WareSphereColors.softMustard,
      height: 68,
      elevation: 0,
      iconTheme: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return const IconThemeData(color: WareSphereColors.charcoal, size: 22);
        }
        return const IconThemeData(color: WareSphereColors.secondaryText, size: 22);
      }),
      labelTextStyle: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: WareSphereColors.charcoal,
          );
        }
        return GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: WareSphereColors.secondaryText,
        );
      }),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return WareSphereColors.softMustard;
          }
          return WareSphereColors.cardBackground;
        }),
        foregroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return WareSphereColors.charcoal;
          }
          return WareSphereColors.secondaryText;
        }),
        side: const MaterialStatePropertyAll(
          BorderSide(color: WareSphereColors.borderLight),
        ),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(WareSphereRadius.md),
          ),
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: WareSphereColors.cardBackground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(WareSphereRadius.sheet)),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: WareSphereColors.cardBackground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.hero),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: WareSphereColors.charcoal,
      contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

ThemeData get darkTheme {
  final textTheme = _buildInterTextTheme(
    primaryColor: WareSphereColors.primaryTextDark,
    secondaryColor: WareSphereColors.secondaryTextDark,
  );
  const colorScheme = ColorScheme.dark(
    primary: WareSphereColors.mustard,
    onPrimary: WareSphereColors.charcoal,
    primaryContainer: WareSphereColors.charcoalElevated,
    onPrimaryContainer: WareSphereColors.softMustard,
    secondary: WareSphereColors.mustard,
    onSecondary: WareSphereColors.charcoal,
    secondaryContainer: Color(0xFF332B19),
    onSecondaryContainer: WareSphereColors.softMustard,
    tertiary: DarkModeColors.darkTertiary,
    onTertiary: DarkModeColors.darkOnTertiary,
    error: DarkModeColors.darkError,
    onError: DarkModeColors.darkOnError,
    errorContainer: DarkModeColors.darkErrorContainer,
    onErrorContainer: DarkModeColors.darkOnErrorContainer,
    inversePrimary: WareSphereColors.charcoal,
    shadow: DarkModeColors.darkShadow,
    surface: WareSphereColors.darkAppBackground,
    onSurface: WareSphereColors.primaryTextDark,
    surfaceVariant: WareSphereColors.darkCardBackground,
    onSurfaceVariant: WareSphereColors.secondaryTextDark,
    outline: WareSphereColors.borderDark,
    outlineVariant: WareSphereColors.borderDark,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: WareSphereColors.darkAppBackground,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: WareSphereColors.darkCardBackground,
      foregroundColor: WareSphereColors.primaryTextDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: WareSphereColors.primaryTextDark,
        letterSpacing: -0.2,
      ),
      shape: const Border(
        bottom: BorderSide(color: WareSphereColors.borderDark, width: 1),
      ),
    ),
    cardTheme: CardTheme(
      color: WareSphereColors.darkCardBackground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.card),
        side: const BorderSide(color: WareSphereColors.borderDark, width: 1),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: WareSphereColors.borderDark,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: WareSphereColors.mustard,
        foregroundColor: WareSphereColors.charcoal,
        disabledBackgroundColor: WareSphereColors.borderDark,
        disabledForegroundColor: WareSphereColors.secondaryTextDark,
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WareSphereRadius.md),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: WareSphereColors.primaryTextDark,
        side: const BorderSide(color: WareSphereColors.borderDark),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WareSphereRadius.md),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: WareSphereColors.mustard,
        textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: WareSphereColors.mustard,
      foregroundColor: WareSphereColors.charcoal,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WareSphereColors.darkCardBackground,
      hintStyle: GoogleFonts.inter(
        color: WareSphereColors.secondaryTextDark,
        fontSize: 14,
      ),
      labelStyle: GoogleFonts.inter(
        color: WareSphereColors.secondaryTextDark,
        fontSize: 14,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.borderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: WareSphereColors.mustard, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: DarkModeColors.darkError),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
        borderSide: const BorderSide(color: DarkModeColors.darkError, width: 1.6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: WareSphereColors.darkCardBackground,
      selectedColor: const Color(0xFF3A311D),
      disabledColor: WareSphereColors.darkElevatedCard,
      side: const BorderSide(color: WareSphereColors.borderDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.md),
      ),
      labelStyle: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: WareSphereColors.primaryTextDark,
      ),
      checkmarkColor: WareSphereColors.mustard,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: WareSphereColors.darkCardBackground,
      surfaceTintColor: Colors.transparent,
      indicatorColor: const Color(0xFF3A311D),
      height: 68,
      elevation: 0,
      iconTheme: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return const IconThemeData(color: WareSphereColors.mustard, size: 22);
        }
        return const IconThemeData(color: WareSphereColors.secondaryTextDark, size: 22);
      }),
      labelTextStyle: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: WareSphereColors.mustard,
          );
        }
        return GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: WareSphereColors.secondaryTextDark,
        );
      }),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: WareSphereColors.darkCardBackground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(WareSphereRadius.sheet)),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: WareSphereColors.darkCardBackground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WareSphereRadius.hero),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: WareSphereColors.darkElevatedCard,
      contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
