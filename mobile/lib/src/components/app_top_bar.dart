import 'package:flutter/material.dart';

import '../styles/global.dart';
import 'share_button.dart';

/// Subtle dotted grid pattern painter used on dark navy app bars.
class DottedHeaderPainter extends CustomPainter {
  const DottedHeaderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;
    const step = 16.0;
    for (double y = 8; y < size.height; y += step) {
      for (double x = 8; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Shared dark navy top app bar across detail, OTP, booking, tracking, and invoice screens.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? action;
  final String? shareLabel;
  final bool showShare;
  final bool showSpeedometer;
  final VoidCallback? onProfileTap;
  final VoidCallback? onBackTap;

  const AppTopBar({
    super.key,
    this.action,
    required this.title,
    this.shareLabel,
    this.showShare = true,
    this.showSpeedometer = false,
    this.onProfileTap,
    this.onBackTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.navy,
      child: CustomPaint(
        painter: const DottedHeaderPainter(),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 58,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onBackTap ?? () => Navigator.maybePop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (showSpeedometer)
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(
                        Icons.speed_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  if (showShare) ShareButton(shareLabel: shareLabel ?? title),
                  if (action != null)
                    action!
                  else
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: InkWell(
                        onTap: onProfileTap,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.navyDark,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Icon(
                            Icons.person_outline_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
