import 'package:flutter/material.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';

/// Interactive checklist row for the First Week Newcomer Guide screen.
class ChecklistItemRow extends StatelessWidget {
  final ChecklistTask task;
  final bool isDone;
  final VoidCallback onToggle;

  const ChecklistItemRow({
    super.key,
    required this.task,
    required this.isDone,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final statusLabel = isDone
        ? 'تم'
        : (task.isRequired ? 'مطلوب' : 'متبقي');
    final statusBg = isDone
        ? AppColors.infoSoft
        : (task.isRequired ? AppColors.terracotta : AppColors.surfaceMuted);
    final statusTextColor = isDone
        ? AppColors.navy
        : (task.isRequired ? Colors.white : AppColors.textSecondary);

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.surfaceWarm,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(
              isDone
                  ? Icons.check_circle_outline_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: isDone
                  ? AppColors.navy
                  : (task.isRequired
                      ? AppColors.terracotta
                      : AppColors.textMuted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                task.title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isDone ? FontWeight.w500 : FontWeight.w700,
                  color: isDone ? AppColors.textMuted : AppColors.textPrimary,
                  decoration:
                      isDone ? TextDecoration.lineThrough : TextDecoration.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isDone || task.isRequired
                      ? Colors.transparent
                      : AppColors.border,
                ),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: statusTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
