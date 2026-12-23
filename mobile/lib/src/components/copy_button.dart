import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';

/// Reusable clipboard copy button. Mirrors `src/components/CopyButton.tsx`.
class CopyButton extends StatelessWidget {
  final String textToCopy;
  final String label;
  final String? feedbackMessage;
  final bool compact;

  const CopyButton({
    super.key,
    required this.textToCopy,
    this.label = 'نسخ',
    this.feedbackMessage,
    this.compact = false,
  });

  Future<void> _handleCopy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: textToCopy));
    if (!context.mounted) return;
    AppNotifications.showToast(
      context,
      feedbackMessage ?? 'تم نسخ "$textToCopy" بنجاح',
      icon: Icons.copy_all_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _handleCopy(context),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 5 : 8,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.copy_rounded, size: 14, color: AppColors.navy),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
