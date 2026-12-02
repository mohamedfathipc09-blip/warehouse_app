import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central palette. Screens must take colors from the theme or from here,
/// never from literals. Brand colors come from the Fast Buildings logo.
class AppColors {
  AppColors._();

  // Brand
  static const navy = Color(0xFF1F2147);
  static const teal = Color(0xFF3F8F86);
  static const tealDark = Color(0xFF2E7168);
  static const mint = Color(0xFF7FD1C8);

  // Light surfaces
  static const lightBg = Color(0xFFF4F5F8);
  static const lightCard = Colors.white;
  static const lightBorder = Color(0xFFD9DCE5);
  static const lightText = Color(0xFF1B1D36);
  static const lightMuted = Color(0xFF5B6075);

  // Dark surfaces
  static const darkBg = Color(0xFF12142B);
  static const darkCard = Color(0xFF1C1F3D);
  static const darkBorder = Color(0xFF3A3E63);
  static const darkText = Color(0xFFEDEEF6);
  static const darkMuted = Color(0xFFA9ADC6);

  // Stock status (checked for contrast on white and on the dark card)
  static const ok = Color(0xFF1F8A4C);
  static const low = Color(0xFFC96A00);
  static const out = Color(0xFFC83232);
  static const info = Color(0xFF2F6FB5);

  // Misc
  static const scrim = Color(0x99000000);
  static const onScrim = Colors.white;
}

/// Light and dark themes (Material 3), Cairo font, RTL friendly.
class AppTheme {
  /// Theme used ONLY by the login and first-admin setup screens, which the
  /// owner approved on 2026-12-02 (v8). It is the pre-Phase-1 theme, so the
  /// new palette/font cannot change how those two screens look.
  static ThemeData approvedAuth() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFF39C12), brightness: Brightness.light),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      );

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? AppColors.darkBg : AppColors.lightBg;
    final card = dark ? AppColors.darkCard : AppColors.lightCard;
    final border = dark ? AppColors.darkBorder : AppColors.lightBorder;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final muted = dark ? AppColors.darkMuted : AppColors.lightMuted;
    final primary = dark ? AppColors.mint : AppColors.tealDark;
    final focus = dark ? AppColors.mint : AppColors.teal;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      brightness: b,
    ).copyWith(
      primary: primary,
      onPrimary: dark ? AppColors.navy : Colors.white,
      primaryContainer: dark ? const Color(0xFF244E4A) : const Color(0xFFD5EBE8),
      onPrimaryContainer: dark ? AppColors.darkText : AppColors.tealDark,
      secondary: AppColors.teal,
      surface: card,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: bg,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: dark ? const Color(0xFF252950) : const Color(0xFFEDEFF4),
      surfaceContainerHighest: dark ? const Color(0xFF2C3059) : const Color(0xFFE6E9F0),
      outline: muted,
      outlineVariant: border,
      error: dark ? const Color(0xFFFF8A80) : AppColors.out,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
    );
    final textTheme = GoogleFonts.cairoTextTheme(base.textTheme)
        .apply(bodyColor: text, displayColor: text);

    OutlineInputBorder outline(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w));

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.darkCard : const Color(0xFFFAFBFD),
        hintStyle: TextStyle(color: muted),
        labelStyle: TextStyle(color: muted),
        floatingLabelStyle: TextStyle(color: focus, fontWeight: FontWeight.w600),
        prefixIconColor: muted,
        suffixIconColor: muted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: outline(border, 1),
        enabledBorder: outline(border, 1),
        focusedBorder: outline(focus, 2),
        errorBorder: outline(scheme.error, 1),
        focusedErrorBorder: outline(scheme.error, 2),
        disabledBorder: outline(border.withValues(alpha: 0.5), 1),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(52),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: textTheme.titleMedium
              ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 48),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? primary : muted)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: textTheme.bodySmall?.fontFamily,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? primary : muted)),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: card,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: primary),
        unselectedIconTheme: IconThemeData(color: muted),
        selectedLabelTextStyle:
            TextStyle(color: primary, fontWeight: FontWeight.w700, fontSize: 12),
        unselectedLabelTextStyle: TextStyle(color: muted, fontSize: 12),
        labelType: NavigationRailLabelType.all,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: border),
        selectedColor: scheme.primaryContainer,
        labelStyle: TextStyle(color: text),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1),
      popupMenuTheme: PopupMenuThemeData(
          color: card, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
      ),
    );
  }
}
