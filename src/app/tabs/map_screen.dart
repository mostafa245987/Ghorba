import 'package:flutter/material.dart';
import '../../components/app_top_bar.dart';
import '../../components/map_preview_card.dart';
import '../../components/primary_button.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../governorate_detail_screen.dart';
import '../tracking_screen.dart';

/// Interactive offline Neighborhood Map tab ("الخريطة").
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'خريطة ${storage.currentDistrict} التفاعلية',
        showShare: false,
        onBackTap: () {},
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MapPreviewCard(
              height: 290,
              showRouteAndCourier: true,
              locationBadgeText: 'سكنك: ${storage.currentDistrict}',
              onRecenterTap: () {},
            ),
            const SizedBox(height: 16),
            Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('أقرب نقاط مهمة حولك', style: AppTextStyles.h3),
                    const SizedBox(height: 10),
                    ...MockData.nearbyPlaces.take(3).map((place) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: place.thumbColor,
                          child: Icon(place.thumbIcon,
                              color: Colors.white, size: 18),
                        ),
                        title: Text(place.name,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800)),
                        subtitle:
                            Text(place.address, style: AppTextStyles.caption),
                        trailing: Text(
                          place.distanceText,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.terracotta,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'كتيب البداية السريعة',
                    backgroundColor: AppColors.navy,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GovernorateDetailScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryButton(
                    label: 'تتبع طلب صيانة',
                    backgroundColor: AppColors.terracotta,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TrackingScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
