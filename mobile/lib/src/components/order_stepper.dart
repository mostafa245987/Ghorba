import 'package:flutter/material.dart';
import '../styles/global.dart';

class OrderStepData {
  final String title;
  final String subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final IconData icon;

  const OrderStepData({
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.badgeColor,
    required this.icon,
  });
}

/// Vertical 4-step order progress stepper for the Live Tracking screen.
class OrderStepper extends StatelessWidget {
  final int activeIndex;
  final List<OrderStepData> steps;

  const OrderStepper({
    super.key,
    required this.activeIndex,
    required this.steps,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isDone = index < activeIndex;
        final isActive = index == activeIndex;
        final isLast = index == steps.length - 1;

        final circleBg = isDone
            ? AppColors.navy
            : (isActive ? AppColors.orangeAction : AppColors.surfaceMuted);
        final iconColor = (isDone || isActive) ? Colors.white : AppColors.textMuted;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: circleBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDone ? Icons.check_rounded : step.icon,
                      size: 15,
                      color: iconColor,
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        color: isDone ? AppColors.navy : AppColors.border,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              step.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: (isDone || isActive)
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: (isDone || isActive)
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (step.badgeText != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: step.badgeColor ?? AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                step.badgeText!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: step.badgeColor == AppColors.goldSoft
                                      ? AppColors.navyDark
                                      : (isActive
                                          ? AppColors.terracotta
                                          : AppColors.textSecondary),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.subtitle,
                        style: AppTextStyles.bodySecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
