import 'package:flutter/material.dart';

/// Design tokens. Single source of truth for colour, spacing, radius and
/// elevation across the app — screens must not hardcode these values.
class AppColors {
  // Palette ported from the Booklytics "steel_blue" theme (Steel Frost),
  // `tokens.css` → `[data-theme="steel_blue"]`.

  // ── Surfaces ──
  static const Color background = Color(0xFF0E1318);
  static const Color backgroundElevated = Color(0xFF1A2129);
  static const Color surface = Color(0xFF1A2129);
  static const Color surfaceLight = Color(0xFF25303C);
  static const Color surfaceGlass = Color(0xBD1A2129);

  /// Faint white wash used behind ghost buttons and inset cards.
  static const Color surfaceSubtle = Color(0x05FFFFFF);

  /// Card wash from the Booklytics `.book-card`: white at 4 % over the page.
  static const Color cardWash = Color(0x0AFFFFFF);

  /// Year in Review tile washes: 3 % for stat tiles, 2.5 % for highlights.
  static const Color tileWash = Color(0x08FFFFFF);
  static const Color tileWashSoft = Color(0x06FFFFFF);

  /// The hairline used around highlight tiles (accent at 7 %).
  static const Color borderHairline = Color(0x127FA8D4);

  // ── Accent ──
  static const Color accent = Color(0xFF7FA8D4);
  static const Color accentHover = Color(0xFF9BBDE0);
  static const Color accentGlow = Color(0x4D7FA8D4);
  static const Color accentClear = Color(0x007FA8D4);
  static const Color accent08 = Color(0x147FA8D4);
  static const Color accent10 = Color(0x1A7FA8D4);
  static const Color accent12 = Color(0x1F7FA8D4);
  static const Color accent18 = Color(0x2E7FA8D4);
  static const Color accent28 = Color(0x477FA8D4);
  static const Color accent35 = Color(0x597FA8D4);

  // ── Text ──
  static const Color textPrimary = Color(0xFFE4EBF2);
  static const Color textSecondary = Color(0xFFB4C2D2);
  static const Color textMuted = Color(0x94E4EBF2);
  static const Color textFaint = Color(0x52E4EBF2);

  // ── Borders ──
  static const Color borderGlass = Color(0x2496A8BE);
  static const Color borderSoft = Color(0x2E96A8BE);
  static const Color borderStrong = Color(0x5796A8BE);
  static const Color focusRing = Color(0x737FA8D4);

  // ── Status ──
  static const Color success = Color(0xFF34D399);
  static const Color info = Color(0xFF60A5FA);
  static const Color warning = Color(0xFFFBBF24);
  static const Color error = Color(0xFFFB7185);

  // ── Rarity (game semantics, deliberately outside the accent scale) ──
  static const Color rarityFoundling = Color(0xFF9EABA4);
  static const Color rarityStray = Color(0xFF4CA6FF);
  static const Color rarityExplorer = Color(0xFF9B51E0);
  static const Color rarityAristocrat = Color(0xFFFF5A5A);
  static const Color rarityPhantom = Color(0xFFFFD700);

  /// The five tiers the backend rolls in `card_creator.roll_rarity`.
  static Color forRarity(String? rarity) {
    switch (rarity) {
      case 'stray':
        return rarityStray;
      case 'explorer':
        return rarityExplorer;
      case 'aristocrat':
        return rarityAristocrat;
      case 'phantom':
        return rarityPhantom;
      default:
        return rarityFoundling;
    }
  }
}

class AppSpacing {
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 20;
  static const double x5 = 32;
  static const double x6 = 48;
}

class AppRadius {
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 999;
}

/// Text roles shared by dialogs, menus and section headers.
class AppText {
  static const TextStyle dialogTitle = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1.25,
    color: AppColors.textPrimary,
  );

  /// Small caption above or below a group of controls.
  static const TextStyle sectionLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    height: 1.1,
    color: AppColors.textMuted,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13,
    height: 1.55,
    color: AppColors.textMuted,
  );

  // ── Display roles ──
  // Booklytics gets its punch by running Inter to w800 at display sizes with
  // negative tracking, and by giving those sizes to *numbers*, not to names.

  static const _tabular = [FontFeature.tabularFigures()];

  /// Collection count and other headline numerals.
  static const TextStyle d1 = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1,
    color: AppColors.textPrimary,
    fontFeatures: _tabular,
  );

  /// The one live, ticking number on a screen.
  static const TextStyle d2 = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1,
    color: AppColors.accent,
    fontFeatures: _tabular,
  );

  static const TextStyle h1 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.48,
    height: 1.15,
    color: AppColors.textPrimary,
  );

  static const TextStyle h2 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.18,
    height: 1.25,
    color: AppColors.textPrimary,
  );

  static const TextStyle h3 = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.textSecondary,
  );

  /// `.home-kicker` — section caption.
  static const TextStyle kicker = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.0,
    height: 1.1,
    color: AppColors.textFaint,
  );

  /// `.genre-chip` label.
  static const TextStyle chip = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    height: 1,
  );

  static const TextStyle meta = TextStyle(
    fontSize: 12,
    height: 1.4,
    color: AppColors.textMuted,
    fontFeatures: _tabular,
  );

  static const TextStyle fine = TextStyle(
    fontSize: 10.5,
    height: 1.35,
    color: AppColors.textFaint,
  );

  static const TextStyle link = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.accent,
  );
}

class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4)),
  ];
  static const List<BoxShadow> glass = [
    BoxShadow(color: Color(0x4D000000), blurRadius: 32, offset: Offset(0, 8)),
  ];
}

class AppTheme {
  /// Inter — the same Google Fonts variable build Booklytics ships.
  static const String fontFamily = 'Inter';

  static ThemeData get darkTheme {
    const base = TextStyle(color: AppColors.textPrimary);

    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: AppTheme.fontFamily,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.accent,
      splashColor: AppColors.accent12,
      highlightColor: AppColors.accent10,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        onPrimary: AppColors.background,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.error,
      ),

      textTheme: const TextTheme(
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: AppColors.textPrimary),
        bodySmall: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary),
        labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.3),
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.4,
          color: AppColors.textPrimary,
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: AppColors.borderSoft),
        ),
        titleTextStyle: base.copyWith(fontSize: 17, fontWeight: FontWeight.bold),
        contentTextStyle: base.copyWith(fontSize: 14, height: 1.45),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: AppColors.textFaint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accent18,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.accent, size: 26);
          }
          return const IconThemeData(color: AppColors.textSecondary, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          const style = TextStyle(fontSize: 11, fontWeight: FontWeight.w600);
          if (states.contains(WidgetState.selected)) {
            return style.copyWith(color: AppColors.accent);
          }
          return style.copyWith(color: AppColors.textSecondary);
        }),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.background,
          disabledBackgroundColor: AppColors.surfaceLight,
          disabledForegroundColor: AppColors.textFaint,
          elevation: 0,
          // .btn-primary — pill, 12px / 28px, 14/700
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          // .btn-secondary — pill, accent wash, 10px / 18px, 13/600
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.accent08,
          side: const BorderSide(color: AppColors.accent28),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.borderGlass),
        ),
      ),

      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        subtitleTextStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x1),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.borderGlass,
        thickness: 1,
        space: 1,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.background : AppColors.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.accent : AppColors.surfaceLight),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.accent : Colors.transparent),
        checkColor: WidgetStateProperty.all(AppColors.background),
        side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLight,
        hintStyle: const TextStyle(color: AppColors.textFaint),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.x3, vertical: AppSpacing.x3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: const BorderSide(color: AppColors.borderGlass),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: const BorderSide(color: AppColors.borderGlass),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceLight,
        contentTextStyle: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
    );
  }
}
