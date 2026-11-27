// lib/ui/cam/cam_tokens.dart
// ══════════════════════════════════════════════════════════════
// react-web's design tokens (src/app/tokens.css), for the screens ported
// from the React site: the same colours, spacing, type sizes and radii, so
// a screen built from them matches its React page. Values are the resolved
// CSS values (1rem = 16px).
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

/// Colours (--cam-*).
abstract final class CamColors {
  static const green = Color(0xFF00766C); // --cam-green / --cam-primary
  static const greenDark = Color(0xFF004D40); // --cam-green-dark
  static const primaryTint = Color(0xFFE6F0EF); // --cam-primary-tint
  static const flagGreen = Color(0xFF0E5C2B);
  static const flagRed = Color(0xFFCE1126);
  static const flagYellow = Color(0xFFFCD116);
  static const official = Color(0xFF021F40); // --cam-official (logo navy)
  static const text = Color(0xFF1E293B);
  static const textMuted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const borderStrong = Color(0xFF8492A6);
  static const fieldBorder = Color(0xFF475569);
  static const bg = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF0F4F8);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate600 = Color(0xFF475569);
  static const error = Color(0xFFB3261E);
  static const errorBg = Color(0xFFFBECEB);
  static const errorBorder = Color(0xFFF2B8B5);
  static const successBg = Color(0xFFE6F0EF);
  static const successBorder = Color(0xFFB5D6D2);
  static const warningBg = Color(0xFFFDF3DC);
  static const amberText = Color(0xFF92400E);
  static const focus = Color(0xFF00766C);
}

/// Spacing (--cam-space-*), radii and the auth-card measures.
abstract final class CamSpace {
  static const s1 = 4.0;
  static const s2 = 8.0;
  static const s3 = 12.0;
  static const s4 = 16.0;
  static const s5 = 24.0;
  static const s6 = 32.0;
  static const s7 = 48.0;
  static const s8 = 64.0;
  static const s9 = 80.0;

  static const radiusSm = 2.0;
  static const radiusControl = 8.0;
  static const radiusLg = 12.0;

  static const authCardPad = 26.0;
  static const authCardPadBottom = 22.0;
  static const authTabGap = 22.0;
  static const authInset10 = 10.0;
  static const authBlockGap = 20.0;
  static const authCheckGap = 7.0;
  static const authFooterPadY = 14.0;
  static const choiceSize = 18.0;
  static const fieldStackGap = 6.0;

  static const containerCompact = 380.0;
  static const containerForm = 640.0;
}

/// Type (--cam-font-*). Inter is the sans face, Newsreader the serif one,
/// both bundled (pubspec.yaml), as react-web loads them with next/font.
abstract final class CamType {
  static const sans = 'Inter';
  static const serif = 'Newsreader';

  static const size3xs = 12.0;
  static const size2xs = 12.0;
  static const sizeXs = 13.0;
  static const sizeSm = 14.0;
  static const sizeBase = 15.0;
  static const sizeLg = 18.0;
  static const sizeXl = 24.0;
  static const size2xl = 25.0;
  static const size3xl = 32.0;
  static const stepTitle = 20.0;

  static const lineTight = 1.2;
  static const lineUi = 1.4;
  static const lineTitle = 1.25;
  static const lineCopy = 1.45;

  static TextStyle style({
    double size = sizeBase,
    FontWeight weight = FontWeight.w400,
    Color color = CamColors.text,
    double? height,
    String family = sans,
    TextDecoration? decoration,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        decoration: decoration,
        decorationColor: decoration == null ? null : color,
        letterSpacing: letterSpacing,
      );
}
