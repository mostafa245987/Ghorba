import '../booking_page.dart';
import '../app_layout.dart' show SessionScope;

import 'package:flutter/material.dart';

import '../../components/app_top_bar.dart';
import '../../components/map_preview_card.dart';
import '../../components/primary_button.dart';
import '../../core/session.dart';
import '../../data/directory.dart';
import '../../data/live_gui.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../auth_api.dart';
import '../directory_page.dart';
import '../neighborhood_map.dart';
import '../governorate_detail_screen.dart';
import '../service_detail_screen.dart';
import '../tracking_screen.dart';

/// Interactive Neighborhood Map tab ("الخريطة").
class MapScreen extends StatefulWidget {
  final String? governorate;
  final MapTileFactory? tileFactory;
  const MapScreen({super.key, this.governorate, this.tileFactory});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  DirectoryController? _live;
  bool _liveReady = false;

  bool get _isLive => AuthApi.enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isLive && !_liveReady) {
      _liveReady = true;
      _live = DirectoryController(DirectoryRepository(SessionScope.of(context)))
        ..gov = widget.governorate ?? ''
        ..open('map');
    }
  }

  @override
  void dispose() {
    _live?.dispose();
    super.dispose();
  }

  String _liveDistrict(DirectoryController m) {
    if (m.district.isEmpty) {
      return liveText(
        m.centers.where((x) => x['id'] == m.gov).firstOrNull?['name'],
      );
    }
    final row = m.districts.firstWhere(
      (x) => x['id'] == m.district,
      orElse: () => m.districts.first,
    );
    return liveText(row['name']);
  }

  void _openDetail(BuildContext context, Json item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(
          kind: liveText(item['kind']),
          id: liveText(item['id']),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    if (_isLive) {
      final m = _live;
      if (m == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return ListenableBuilder(
        listenable: m,
        builder: (context, _) => _body(context, storage, m),
      );
    }
    return _body(context, storage, null);
  }

  Widget _body(
    BuildContext context,
    AppStorage storage,
    DirectoryController? m,
  ) {
    final items = m == null ? <Json>[] : records(m.result);
    final district = m == null ? storage.currentDistrict : _liveDistrict(m);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'خريطة $district التفاعلية',
        showShare: false,
        onBackTap: () {},
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (m != null && m.centers.isNotEmpty) filterPanel(m),
            if (m != null)
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (m.busy && items.isEmpty)
                      const SizedBox(
                        height: 290,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (m.error != null && items.isEmpty)
                      SizedBox(
                        height: 290,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  m.error!,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.bodySecondary,
                                ),
                                const SizedBox(height: 10),
                                FilledButton(
                                  onPressed: () => m.load(),
                                  child: const Text('إعادة التحميل'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 290,
                        child: MarkerMap(
                          items,
                          double.tryParse(m.lat) ?? double.nan,
                          double.tryParse(m.lon) ?? double.nan,
                          double.tryParse(m.radius) ?? double.nan,
                          (x) => _openDetail(context, x),
                          tileFactory: widget.tileFactory,
                        ),
                      ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      color: AppColors.surfaceMuted,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'المواقع تقريبية • الشمال لأعلى',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'المركز ${m.lat} ، ${m.lon} • ${m.radius} م',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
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
                    if (m == null)
                      ...(() {
                        final list = [
                          ...MockData.nearbyPlacesFor(storage.currentCity),
                        ];
                        if (storage.currentCity == 'أسوان') {
                          list.sort((a, b) {
                            final aMatch =
                                a.distanceText == storage.currentDistrict
                                ? 0
                                : 1;
                            final bMatch =
                                b.distanceText == storage.currentDistrict
                                ? 0
                                : 1;
                            return aMatch - bMatch;
                          });
                        }
                        return list.take(storage.currentCity == 'أسوان' ? 8 : 3);
                      })().map((place) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: place.thumbColor,
                            child: Icon(
                              place.thumbIcon,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            place.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            place.address,
                            style: AppTextStyles.caption,
                          ),
                          trailing: Text(
                            place.distanceText,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.terracotta,
                            ),
                          ),
                        );
                      })
                    else if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'لا توجد نتائج قريبة ضمن النطاق الحالي.',
                          style: AppTextStyles.bodySecondary,
                        ),
                      )
                    else
                      ...items.map((item) {
                        final place = livePlace(item);
                        final distance = liveDistance(item['distance']);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => _openDetail(context, item),
                          leading: CircleAvatar(
                            backgroundColor: place.thumbColor,
                            child: Icon(
                              place.thumbIcon,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            itemSubtitle(item),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption,
                          ),
                          trailing: distance.isEmpty
                              ? null
                              : Text(
                                  distance,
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
            if (m != null) directoryPages(m),
            const SizedBox(height: 14),
            AdaptiveLine(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'كتيب البداية السريعة',
                    backgroundColor: AppColors.navy,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => m == null
                            ? const GovernorateDetailScreen()
                            : const DirectoryPage('guide'),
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
                        builder: (_) => m == null
                            ? const TrackingScreen()
                            : const BookingPage(),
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
