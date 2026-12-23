import 'package:flutter/material.dart';
import '../styles/global.dart';

/// Warm beige/amber informational or tip banner card used across onboarding,
/// OTP, home, and service detail screens.
class TipBanner extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color backgroundColor;
  final Color? borderColor;

  const TipBanner({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.lightbulb_outline_rounded,
    this.iconBg = const Color(0xFFFDE4DF),
    this.iconColor = AppColors.terracotta,
    this.backgroundColor = AppColors.surfaceMuted,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: AppTextStyles.bodySecondary.copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
