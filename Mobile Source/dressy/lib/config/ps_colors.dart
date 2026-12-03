// Copyright (c) 2019, the PS Project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// PS license that can be found in the LICENSE file.

import 'package:flutter/material.dart';

import '../core/vendor/utils/utils.dart';
import '../core/vendor/viewobject/mobile_color.dart';

/// Colors Config For the whole App
/// Please change the color based on your brand need.

class PsColors {
  PsColors._();

  ///
  /// Fashion Editorial Brand Constants
  ///
  static const Color backgroundColor = Color(0xFFFBF8F3); // Warm Alabaster
  static const Color surfaceColor = Color(0xFFFFFFFF); // Pure White cards/sheets
  static const Color burgundy = Color(0xFFED7768); // Brand Primary #ED7768
  static const Color primarySoftTint = Color(0xFFFDF1EF); // Soft coral tint #FDF1EF
  static const Color bottomBarColor = Color(0xFFFFFFFF); // Pure White docked surface
  static const Color sellButtonColor = Color(0xFFED7768); // Brand Primary sell button
  static const Color cardBorderColor = Color(0xFFEFEAE2); // Warm-Sand 1px hairline
  static const Color searchBorderColor = Color(0xFFEAE4DC); // Search pill hairline
  static const Color coralBorderTint = Color(0xFFF5C7C0); // Soft coral pill border
  static const Color primaryInk = Color(0xFF1C1B1A); // Deep Charcoal primary ink
  static const Color secondaryInk = Color(0xFF7A756E); // Warm Slate secondary ink

  ///
  /// Primary Colors (Coral-terracotta palette #ED7768)
  ///
  static Color primary50 = const Color(0xFFFDF1EF);
  static Color primary100 = const Color(0xFFFBE2DF);
  static Color primary200 = const Color(0xFFF8C8C2);
  static Color primary300 = const Color(0xFFF4A69C);
  static Color primary400 = const Color(0xFFF08E82);
  static Color primary500 = const Color(0xFFED7768);
  static Color primary600 = const Color(0xFFD96253);
  static Color primary700 = const Color(0xFFB84B3E);
  static Color primary800 = const Color(0xFF963B30);
  static Color primary900 = const Color(0xFF752D25);

  ///
  /// Text Colors
  ///
  static Color text50 = const Color(0xFFFBF8F3);
  static Color text100 = const Color(0xFFF5F1EB);
  static Color text200 = const Color(0xFFEFEAE2);
  static Color text300 = const Color(0xFFD6CFC6);
  static Color text400 = const Color(0xFF9C968E);
  static Color text500 = const Color(0xFF7A756E);
  static Color text600 = const Color(0xFF7A756E);
  static Color text700 = const Color(0xFF423E3A);
  static Color text800 = const Color(0xFF1C1B1A);
  static Color text900 = const Color(0xFF1C1B1A);

  ///
  /// Accent Colors
  ///
  static Color accent50 = const Color(0xFFFDF2F8);
  static Color accent100 = const Color(0xFFFCE7F3);
  static Color accent200 = const Color(0xFFFACEE7);
  static Color accent300 = const Color(0xFFF9A8D4);
  static Color accent400 = const Color(0xFFF372B5);
  static Color accent500 = const Color(0xFFEB4898);
  static Color accent600 = const Color(0xFFDB2777);
  static Color accent700 = const Color(0xFFBE185D);
  static Color accent800 = const Color(0xFF9C174D);
  static Color accent900 = const Color(0xFF831843);

  ///
  /// Sematic - Success Colors
  ///
  static Color success50 = const Color(0xFFECFDF5);
  static Color success100 = const Color(0xFFD1FAE5);
  static Color success200 = const Color(0xFFA7F3D0);
  static Color success300 = const Color(0xFF6EE7B7);
  static Color success400 = const Color(0xFF34D399);
  static Color success500 = const Color(0xFF10B981);
  static Color success600 = const Color(0xFF059669);
  static Color success700 = const Color(0xFF047857);
  static Color success800 = const Color(0xFF065F46);
  static Color success900 = const Color(0xFF064E3B);

  ///
  /// Sematic - Error Colors
  ///
  static Color error50 = const Color(0xFFFEF2F2);
  static Color error100 = const Color(0xFFFEE2E2);
  static Color error200 = const Color(0xFFFECACA);
  static Color error300 = const Color(0xFFFCA5A5);
  static Color error400 = const Color(0xFFF87171);
  static Color error500 = const Color(0xFFEF4444);
  static Color error600 = const Color(0xFFDC2626);
  static Color error700 = const Color(0xFFB91C1C);
  static Color error800 = const Color(0xFF991B1B);
  static Color error900 = const Color(0xFF7F1D1D);

  ///
  /// Sematic - Warning Colors
  ///
  static Color warning50 = const Color(0xFFFFFBEB);
  static Color warning100 = const Color(0xFFFEF3C7);
  static Color warning200 = const Color(0xFFFDE68A);
  static Color warning300 = const Color(0xFFFCD34D);
  static Color warning400 = const Color(0xFFFBBF24);
  static Color warning500 = const Color(0xFFF59E0B);
  static Color warning600 = const Color(0xFFD97706);
  static Color warning700 = const Color(0xFFB45309);
  static Color warning800 = const Color(0xFF92400E);
  static Color warning900 = const Color(0xFF78350F);

  ///
  /// Sematic - Info Colors
  ///
  static Color info50 = const Color(0xFFEFF6FF);
  static Color info100 = const Color(0xFFDBEAFE);
  static Color info200 = const Color(0xFFBFDBFE);
  static Color info300 = const Color(0xFF93C5FD);
  static Color info400 = const Color(0xFF60A5FA);
  static Color info500 = const Color(0xFF3B82F6);
  static Color info600 = const Color(0xFF2563EB);
  static Color info700 = const Color(0xFF1D4ED8);
  static Color info800 = const Color(0xFF1E40AF);
  static Color info900 = const Color(0xFF1E3A8A);

  ///
  /// Achromatic Colors
  ///
  static Color achromatic50 = const Color(0xFFFFFFFF);
  static Color achromatic100 = const Color(0xFFEBEBEB);
  static Color achromatic200 = const Color(0xFFD6D6D6);
  static Color achromatic300 = const Color(0xFFB8B8B8);
  static Color achromatic400 = const Color(0xFF999999);
  static Color achromatic500 = const Color(0xFF858585);
  static Color achromatic600 = const Color(0xFF666666);
  static Color achromatic700 = const Color(0xFF474747);
  static Color achromatic800 = const Color(0xFF292929);
  static Color achromatic900 = const Color(0xFF121212);

  ///
  /// Brand Colors
  ///
  static Color facebookColor = const Color(0xFF3B5999);
  static Color googleColor = const Color(0xFFDD4B39);
  static Color phoneColor = const Color(0xFF38C141);
  static Color appleColor = const Color(0xFF000000);
  static Color paypalColor = const Color(0xFF003087);
  static Color stripeColor = const Color(0xFF00AFE1);
  static Color razorColor = const Color(0xFF003087);
  static Color paystackColor = const Color(0xFF00C3F7);

  static void replaceColor(MobileColor mobileColor) {
    primary50 = Utils.codeToColor(mobileColor.primary50, primary50);
    primary100 = Utils.codeToColor(mobileColor.primary100, primary100);
    primary200 = Utils.codeToColor(mobileColor.primary200, primary200);
    primary300 = Utils.codeToColor(mobileColor.primary300, primary300);
    primary400 = Utils.codeToColor(mobileColor.primary400, primary400);
    primary500 = Utils.codeToColor(mobileColor.primary500, primary500);
    primary600 = Utils.codeToColor(mobileColor.primary600, primary600);
    primary700 = Utils.codeToColor(mobileColor.primary700, primary700);
    primary800 = Utils.codeToColor(mobileColor.primary800, primary800);
    primary900 = Utils.codeToColor(mobileColor.primary900, primary900);

    text50 = Utils.codeToColor(mobileColor.text50, text50);
    text100 = Utils.codeToColor(mobileColor.text100, text100);
    text200 = Utils.codeToColor(mobileColor.text200, text200);
    text300 = Utils.codeToColor(mobileColor.text300, text300);
    text400 = Utils.codeToColor(mobileColor.text400, text400);
    text500 = Utils.codeToColor(mobileColor.text500, text500);
    text600 = Utils.codeToColor(mobileColor.text600, text600);
    text700 = Utils.codeToColor(mobileColor.text700, text700);
    text800 = Utils.codeToColor(mobileColor.text800, text800);
    text900 = Utils.codeToColor(mobileColor.text900, text900);

    accent50 = Utils.codeToColor(mobileColor.accent50, accent50);
    accent100 = Utils.codeToColor(mobileColor.accent100, accent100);
    accent200 = Utils.codeToColor(mobileColor.accent200, accent200);
    accent300 = Utils.codeToColor(mobileColor.accent300, accent300);
    accent400 = Utils.codeToColor(mobileColor.accent400, accent400);
    accent500 = Utils.codeToColor(mobileColor.accent500, accent500);
    accent600 = Utils.codeToColor(mobileColor.accent600, accent600);
    accent700 = Utils.codeToColor(mobileColor.accent700, accent700);
    accent800 = Utils.codeToColor(mobileColor.accent800, accent800);
    accent900 = Utils.codeToColor(mobileColor.accent900, accent900);

    success50 = Utils.codeToColor(mobileColor.success50, success50);
    success100 = Utils.codeToColor(mobileColor.success100, success100);
    success200 = Utils.codeToColor(mobileColor.success200, success200);
    success300 = Utils.codeToColor(mobileColor.success300, success300);
    success400 = Utils.codeToColor(mobileColor.success400, success400);
    success500 = Utils.codeToColor(mobileColor.success500, success500);
    success600 = Utils.codeToColor(mobileColor.success600, success600);
    success700 = Utils.codeToColor(mobileColor.success700, success700);
    success800 = Utils.codeToColor(mobileColor.success800, success800);
    success900 = Utils.codeToColor(mobileColor.success900, success900);

    error50 = Utils.codeToColor(mobileColor.error50, error50);
    error100 = Utils.codeToColor(mobileColor.error100, error100);
    error200 = Utils.codeToColor(mobileColor.error200, error200);
    error300 = Utils.codeToColor(mobileColor.error300, error300);
    error400 = Utils.codeToColor(mobileColor.error400, error400);
    error500 = Utils.codeToColor(mobileColor.error500, error500);
    error600 = Utils.codeToColor(mobileColor.error600, error600);
    error700 = Utils.codeToColor(mobileColor.error700, error700);
    error800 = Utils.codeToColor(mobileColor.error800, error800);
    error900 = Utils.codeToColor(mobileColor.error900, error900);

    warning50 = Utils.codeToColor(mobileColor.warning50, warning50);
    warning100 = Utils.codeToColor(mobileColor.warning100, warning100);
    warning200 = Utils.codeToColor(mobileColor.warning200, warning200);
    warning300 = Utils.codeToColor(mobileColor.warning300, warning300);
    warning400 = Utils.codeToColor(mobileColor.warning400, warning400);
    warning500 = Utils.codeToColor(mobileColor.warning500, warning500);
    warning600 = Utils.codeToColor(mobileColor.warning600, warning600);
    warning700 = Utils.codeToColor(mobileColor.warning700, warning700);
    warning800 = Utils.codeToColor(mobileColor.warning800, warning800);
    warning900 = Utils.codeToColor(mobileColor.warning900, warning900);

    info50 = Utils.codeToColor(mobileColor.info50, info50);
    info100 = Utils.codeToColor(mobileColor.info100, info100);
    info200 = Utils.codeToColor(mobileColor.info200, info200);
    info300 = Utils.codeToColor(mobileColor.info300, info300);
    info400 = Utils.codeToColor(mobileColor.info400, info400);
    info500 = Utils.codeToColor(mobileColor.info500, info500);
    info600 = Utils.codeToColor(mobileColor.info600, info600);
    info700 = Utils.codeToColor(mobileColor.info700, info700);
    info800 = Utils.codeToColor(mobileColor.info800, info800);
    info900 = Utils.codeToColor(mobileColor.info900, info900);

    achromatic50 = Utils.codeToColor(mobileColor.achromatic50, achromatic50);
    achromatic100 = Utils.codeToColor(mobileColor.achromatic100, achromatic100);
    achromatic200 = Utils.codeToColor(mobileColor.achromatic200, achromatic200);
    achromatic300 = Utils.codeToColor(mobileColor.achromatic300, achromatic300);
    achromatic400 = Utils.codeToColor(mobileColor.achromatic400, achromatic400);
    achromatic500 = Utils.codeToColor(mobileColor.achromatic500, achromatic500);
    achromatic600 = Utils.codeToColor(mobileColor.achromatic600, achromatic600);
    achromatic700 = Utils.codeToColor(mobileColor.achromatic700, achromatic700);
    achromatic800 = Utils.codeToColor(mobileColor.achromatic800, achromatic800);
    achromatic900 = Utils.codeToColor(mobileColor.achromatic900, achromatic900);

    facebookColor = Utils.codeToColor(mobileColor.facebookColor, facebookColor);
    googleColor = Utils.codeToColor(mobileColor.googleColor, googleColor);
    phoneColor = Utils.codeToColor(mobileColor.phoneColor, phoneColor);
    appleColor = Utils.codeToColor(mobileColor.appleColor, appleColor);
    paypalColor = Utils.codeToColor(mobileColor.paypalColor, paypalColor);
    stripeColor = Utils.codeToColor(mobileColor.stripeColor, stripeColor);
    razorColor = Utils.codeToColor(mobileColor.razorColor, razorColor);
    paystackColor = Utils.codeToColor(mobileColor.paystackColor, paystackColor);

    // Keep locked editorial contrast & #ED7768 brand tokens intact even if cached API colors differ
    primary50 = primarySoftTint;
    primary500 = burgundy;
    text50 = backgroundColor;
    text200 = cardBorderColor;
    text500 = secondaryInk;
    text600 = secondaryInk;
    text800 = primaryInk;
    text900 = primaryInk;
    achromatic50 = surfaceColor;
  }
}
