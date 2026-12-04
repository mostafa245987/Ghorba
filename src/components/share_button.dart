import 'package:flutter/material.dart';
import '../utils/notifications.dart';

/// Reusable top-bar share action button. Mirrors `src/components/ShareButton.tsx`.
class ShareButton extends StatelessWidget {
  final String shareLabel;
  final Color iconColor;

  const ShareButton({
    super.key,
    required this.shareLabel,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'مشاركة',
      onPressed: () {
        AppNotifications.showToast(
          context,
          'تم تجهيز رابط مشاركة: $shareLabel',
          icon: Icons.share_outlined,
        );
      },
      icon: Icon(Icons.share_outlined, color: iconColor, size: 20),
    );
  }
}
