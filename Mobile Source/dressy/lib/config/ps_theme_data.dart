import 'package:flutter/material.dart';
import '../core/vendor/constant/ps_constants.dart';
import 'ps_colors.dart';

/// Shared editorial serif TextStyle matching Dressy's luxury design system.
TextStyle editorialSerifStyle({
  double fontSize = 18,
  FontWeight fontWeight = FontWeight.w700,
  Color? color,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: 'PlayfairDisplay',
    fontFamilyFallback: const <String>['Georgia', 'serif'],
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color ?? PsColors.primaryInk,
    height: height,
    letterSpacing: letterSpacing,
  );
}

ThemeData themeData(ThemeData baseTheme) {
  if (baseTheme.brightness == Brightness.dark) {
    // Dark Theme
    return baseTheme.copyWith(
      primaryColor: PsColors.primary300,
      primaryColorDark: PsColors.achromatic800,
      primaryColorLight: PsColors.achromatic800,
      scaffoldBackgroundColor: PsColors.achromatic800,
      textTheme: TextTheme(
        displayLarge: TextStyle(
            color: PsColors.text50,
            fontFamily: 'PlayfairDisplay',
            fontFamilyFallback: const <String>['Georgia', 'serif']),
        displayMedium: TextStyle(
            color: PsColors.text50,
            fontFamily: 'PlayfairDisplay',
            fontFamilyFallback: const <String>['Georgia', 'serif']),
        displaySmall: TextStyle(
            color: PsColors.text50,
            fontFamily: 'PlayfairDisplay',
            fontFamilyFallback: const <String>['Georgia', 'serif']),
        headlineMedium: TextStyle(
          color: PsColors.text50,
          fontFamily: 'PlayfairDisplay',
          fontFamilyFallback: const <String>['Georgia', 'serif'],
        ),
        headlineSmall: TextStyle(
            color: PsColors.text50,
            fontFamily: 'PlayfairDisplay',
            fontFamilyFallback: const <String>['Georgia', 'serif'],
            fontWeight: FontWeight.bold),
        titleLarge: TextStyle(
            color: PsColors.text50,
            fontFamily: 'PlayfairDisplay',
            fontFamilyFallback: const <String>['Georgia', 'serif']),
        titleMedium: TextStyle(
            color: PsColors.text50,
            fontFamily: PsConst.ps_default_font_family,
            fontWeight: FontWeight.bold),
        titleSmall: TextStyle(
            color: PsColors.text50,
            fontFamily: PsConst.ps_default_font_family,
            fontWeight: FontWeight.bold),
        bodyLarge: TextStyle(
          color: PsColors.text50,
          fontFamily: PsConst.ps_default_font_family,
        ),
        bodyMedium: TextStyle(
            color: PsColors.text50,
            fontFamily: PsConst.ps_default_font_family,
            fontWeight: FontWeight.bold),
        labelLarge: TextStyle(
            color: PsColors.text50,
            fontFamily: PsConst.ps_default_font_family),
        bodySmall: TextStyle(
            color: PsColors.text300,
            fontFamily: PsConst.ps_default_font_family),
        labelSmall: TextStyle(
            color: PsColors.text300,
            fontFamily: PsConst.ps_default_font_family),
      ),
      iconTheme: IconThemeData(color: PsColors.primary300),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: PsColors.primary500,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: PsColors.cardBorderColor, width: 1.0),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: PsColors.primary300,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: PsColors.achromatic800,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  } else {
    // Editorial Warm Alabaster & Pure White Theme
    return baseTheme.copyWith(
        primaryColor: PsColors.primary500,
        primaryColorDark: PsColors.achromatic50,
        primaryColorLight: PsColors.achromatic50,
        scaffoldBackgroundColor: PsColors.backgroundColor,
        cardColor: PsColors.surfaceColor,
        dividerColor: PsColors.cardBorderColor,
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: PsColors.primary500,
          onPrimary: Colors.white,
          secondary: PsColors.primarySoftTint,
          surface: PsColors.surfaceColor,
          onSurface: PsColors.primaryInk,
          outlineVariant: PsColors.cardBorderColor,
        ),
        cardTheme: CardThemeData(
          color: PsColors.surfaceColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: PsColors.cardBorderColor, width: 1),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: PsColors.cardBorderColor,
          thickness: 1,
          space: 1,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: PsColors.surfaceColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: PsColors.cardBorderColor, width: 1),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: PsColors.surfaceColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: PsColors.surfaceColor,
          hintStyle: TextStyle(
            color: PsColors.secondaryInk,
            fontFamily: PsConst.ps_default_font_family,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: PsColors.cardBorderColor, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: PsColors.cardBorderColor, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: PsColors.primary500, width: 1.2),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: PsColors.primary500,
            foregroundColor: Colors.white,
            elevation: 0,
            shadowColor: Colors.transparent,
            textStyle: const TextStyle(
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: PsColors.primary500,
            side: BorderSide(color: PsColors.primary500, width: 1.1),
            textStyle: const TextStyle(
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: PsColors.primary500,
            textStyle: const TextStyle(
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textTheme: TextTheme(
          displayLarge: editorialSerifStyle(
              fontSize: 32, fontWeight: FontWeight.w700),
          displayMedium: editorialSerifStyle(
              fontSize: 28, fontWeight: FontWeight.w700),
          displaySmall: editorialSerifStyle(
              fontSize: 24, fontWeight: FontWeight.w700),
          headlineMedium: editorialSerifStyle(
              fontSize: 22, fontWeight: FontWeight.w700),
          headlineSmall: editorialSerifStyle(
              fontSize: 20, fontWeight: FontWeight.w700),
          titleLarge: editorialSerifStyle(
              fontSize: 18, fontWeight: FontWeight.w700),
          titleMedium: TextStyle(
              color: PsColors.primaryInk,
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w700),
          titleSmall: TextStyle(
              color: PsColors.primaryInk,
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w600),
          bodyLarge: TextStyle(
            color: PsColors.primaryInk,
            fontFamily: PsConst.ps_default_font_family,
          ),
          bodyMedium: TextStyle(
              color: PsColors.primaryInk,
              fontFamily: PsConst.ps_default_font_family,
              fontWeight: FontWeight.w600),
          labelLarge: TextStyle(
              color: PsColors.primaryInk,
              fontFamily: PsConst.ps_default_font_family),
          bodySmall: TextStyle(
              color: PsColors.secondaryInk,
              fontFamily: PsConst.ps_default_font_family),
          labelSmall: TextStyle(
              color: PsColors.secondaryInk,
              fontFamily: PsConst.ps_default_font_family),
        ),
        iconTheme: IconThemeData(color: PsColors.primary500),
        appBarTheme: AppBarTheme(
          backgroundColor: PsColors.backgroundColor,
          foregroundColor: PsColors.primaryInk,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: const IconThemeData(color: PsColors.primaryInk),
          titleTextStyle: editorialSerifStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: PsColors.primaryInk,
          ),
        ));
  }
}
