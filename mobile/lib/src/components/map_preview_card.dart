import 'package:flutter/material.dart';
import '../styles/global.dart';

/// Offline vector-painted neighborhood map for Booking & Live Tracking screens
/// (no external Google Maps API or network tile servers required).
class MapPreviewCard extends StatelessWidget {
  final double height;
  final bool showRouteAndCourier;
  final String? locationBadgeText;
  final String? footerLabel;
  final VoidCallback? onRecenterTap;

  const MapPreviewCard({
    super.key,
    this.height = 130,
    this.showRouteAndCourier = false,
    this.locationBadgeText,
    this.footerLabel,
    this.onRecenterTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            CustomPaint(
              size: Size.infinite,
              painter: _MaadiMapPainter(
                showRouteAndCourier: showRouteAndCourier,
              ),
            ),
            if (showRouteAndCourier) ...[
              // User home pin
              Positioned(
                top: height * 0.28,
                left: 92,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        boxShadow: AppShadows.card,
                      ),
                      child: Text(
                        locationBadgeText ?? 'موقعك: ش 10',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.terracotta,
                      size: 26,
                    ),
                  ],
                ),
              ),
              // Technician scooter pin
              Positioned(
                bottom: height * 0.14,
                right: 48,
                child: Column(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.orangeAction,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: AppShadows.elevated,
                      ),
                      child: const Icon(
                        Icons.two_wheeler_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navyDark,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: const Text(
                        '• في الطريق',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onRecenterTap != null)
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: InkWell(
                    onTap: onRecenterTap,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.card,
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: AppColors.navy,
                        size: 19,
                      ),
                    ),
                  ),
                ),
            ] else ...[
              const Center(
                child: Icon(
                  Icons.location_on_rounded,
                  color: AppColors.terracotta,
                  size: 32,
                ),
              ),
              if (footerLabel != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          AppColors.navyDark.withValues(alpha: 0.78),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.gps_fixed_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          footerLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MaadiMapPainter extends CustomPainter {
  final bool showRouteAndCourier;

  const _MaadiMapPainter({required this.showRouteAndCourier});

  @override
  void paint(Canvas canvas, Size size) {
    // Map background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE7EFF4),
    );

    // Nile river strip on the left
    final riverPath = Path()
      ..moveTo(size.width * 0.14, 0)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.45,
        size.width * 0.18,
        size.height,
      )
      ..lineTo(0, size.height)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(
      riverPath,
      Paint()..color = const Color(0xFFB5D6EE),
    );

    // Park green zones
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.52, size.height * 0.12, 70, 38),
        const Radius.circular(12),
      ),
      Paint()..color = const Color(0xFFCDE5D2),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.34, size.height * 0.62, 54, 34),
        const Radius.circular(10),
      ),
      Paint()..color = const Color(0xFFCDE5D2),
    );

    // City grid streets
    final streetPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke;

    for (final ratio in [0.22, 0.46, 0.72]) {
      canvas.drawLine(
        Offset(0, size.height * ratio),
        Offset(size.width, size.height * (ratio + 0.08)),
        streetPaint,
      );
    }
    for (final ratio in [0.3, 0.52, 0.76]) {
      canvas.drawLine(
        Offset(size.width * ratio, 0),
        Offset(size.width * (ratio - 0.06), size.height),
        streetPaint,
      );
    }

    // Highway line
    canvas.drawLine(
      Offset(size.width * 0.25, 0),
      Offset(size.width * 0.92, size.height),
      Paint()
        ..color = const Color(0xFFF3D59B)
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );

    // Active orange route path when tracking
    if (showRouteAndCourier) {
      final routePaint = Paint()
        ..color = AppColors.orangeAction
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final route = Path()
        ..moveTo(106, size.height * 0.42)
        ..lineTo(size.width * 0.56, size.height * 0.56)
        ..lineTo(size.width - 66, size.height * 0.78);
      canvas.drawPath(route, routePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MaadiMapPainter oldDelegate) =>
      oldDelegate.showRouteAndCourier != showRouteAndCourier;
}
