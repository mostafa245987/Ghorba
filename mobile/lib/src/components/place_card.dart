import 'package:flutter/material.dart';

import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/open_url.dart';

/// Card displaying a popular place in the user's neighborhood.
class PlaceCard extends StatelessWidget {
  final NearbyPlace place;
  final bool isSaved;
  final VoidCallback onBookmarkTap;
  final VoidCallback onActionTap;
  final VoidCallback? onTap;

  const PlaceCard({
    super.key,
    required this.place,
    required this.isSaved,
    required this.onBookmarkTap,
    required this.onActionTap,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ?? onActionTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            // Thumbnail Photo or Category Illustration
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    width: 84,
                    height: 88,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          place.thumbColor,
                          place.thumbColor.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                    child: place.imageUrl.isNotEmpty
                        ? Image.network(
                            place.imageUrl,
                            width: 84,
                            height: 88,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              place.thumbIcon,
                              color: Colors.white.withValues(alpha: 0.9),
                              size: 34,
                            ),
                          )
                        : Icon(
                            place.thumbIcon,
                            color: Colors.white.withValues(alpha: 0.9),
                            size: 34,
                          ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: place.badgeBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      place.badgeText,
                      style: TextStyle(
                        color: place.badgeTextColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: onBookmarkTap,
                        child: Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 20,
                          color: isSaved
                              ? AppColors.terracotta
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AdaptiveLine(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              place.statusIcon,
                              size: 11,
                              color: AppColors.navyDark,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              place.statusPill,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navyDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.near_me_outlined,
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        place.distanceText,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AdaptiveLine(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        place.rating?.toString() ?? '—',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        place.reviewsCount == null
                            ? ''
                            : '(${place.reviewsCount} تقييم)',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: place.mapsUrl.isNotEmpty
                            ? () => openExternalLink(
                                context,
                                place.mapsUrl,
                                failMessage: 'تعذر فتح الموقع على خرائط جوجل',
                              )
                            : onActionTap,
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                place.mapsUrl.isNotEmpty
                                    ? 'الموقع'
                                    : place.actionLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.terracotta,
                                  decoration: place.mapsUrl.isNotEmpty
                                      ? TextDecoration.underline
                                      : null,
                                  decorationColor: AppColors.terracotta,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                place.mapsUrl.isNotEmpty
                                    ? Icons.location_on_outlined
                                    : place.actionIcon,
                                size: 14,
                                color: AppColors.terracotta,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
