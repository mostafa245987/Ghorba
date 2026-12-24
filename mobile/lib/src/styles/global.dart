import 'package:flutter/material.dart';

/// Global design tokens and theme configuration for the Moghtareb (مُغْتَرِب) app.
/// Mirrors `src/styles/global.ts` from the reference project structure.
abstract final class AppColors {
  // Brand & Surfaces
  static const Color navy = Color(0xFF0A3954);
  static const Color navyDark = Color(0xFF06293D);
  static const Color navyLight = Color(0xFF144B6B);

  static const Color terracotta = Color(0xFFB83B0B);
  static const Color orangeAction = Color(0xFFF05A28);
  static const Color orangeSoft = Color(0xFFFFEFE8);

  static const Color gold = Color(0xFFD9A726);
  static const Color goldBright = Color(0xFFF5C84B);
  static const Color goldSoft = Color(0xFFFFF5D6);
  static const Color goldBorder = Color(0xFFF1D58A);

  static const Color background = Color(0xFFFAF6F0);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF4EDE4);
  static const Color surfaceWarm = Color(0xFFF8F2EA);
  static const Color border = Color(0xFFECE2D5);

  // Semantic
  static const Color success = Color(0xFF15803D);
  static const Color successBright = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFE6F7EE);

  static const Color danger = Color(0xFFC21E1E);
  static const Color dangerDark = Color(0xFFA31616);
  static const Color dangerSoft = Color(0xFFFEECEC);

  static const Color info = Color(0xFF1D4ED8);
  static const Color infoSoft = Color(0xFFEBF3FE);

  // Typography
  static const Color textPrimary = Color(0xFF102A3D);
  static const Color textSecondary = Color(0xFF5D6B78);
  static const Color textMuted = Color(0xFF8C97A3);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;
}

abstract final class AppShadows {
  static List<BoxShadow> get card => [
    BoxShadow(
      color: AppColors.navyDark.withValues(alpha: 0.05),
      blurRadius: 14,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get elevated => [
    BoxShadow(
      color: AppColors.navyDark.withValues(alpha: 0.12),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}

abstract final class AppTextStyles {
  static const TextStyle h1 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  static const TextStyle h2 = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  static const TextStyle h3 = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  static const TextStyle bodySecondary = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
    height: 1.35,
  );
}

abstract final class AppTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.light(
        primary: AppColors.navy,
        secondary: AppColors.terracotta,
        surface: AppColors.surface,
        error: AppColors.danger,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.4),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
      ),
    );
  }
}

/// Retain normal row alignment, reflow crowded labels on narrow screens.
class AdaptiveLine extends StatelessWidget {
  final List<Widget> children;
  const AdaptiveLine({super.key, required this.children});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth >= 320 &&
          MediaQuery.textScalerOf(context).scale(14) <= 15) {
        return Row(children: children);
      }
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 6,
        children: [
          for (final w in children)
            if (w is! Spacer) w is Flexible ? w.child : w,
        ],
      );
    },
  );
}
