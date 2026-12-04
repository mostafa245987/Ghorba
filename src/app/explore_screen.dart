import 'package:flutter/material.dart';
import '../../components/app_top_bar.dart';
import '../../components/place_card.dart';
import '../../components/technician_card.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../../utils/notifications.dart';
import '../service_detail_screen.dart';

/// Explore Services & Neighborhood Places tab ("استكشف").
class ExploreScreen extends StatefulWidget {
  final String initialCategoryId;

  const ExploreScreen({super.key, this.initialCategoryId = 'all'});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategoryId;
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _selectedCategory = widget.initialCategoryId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    final places = MockData.nearbyPlaces.where((place) {
      if (_selectedCategory == 'all') return true;
      return place.categoryId == _selectedCategory;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'استكشف خدمات ${storage.currentDistrict}',
        showShare: false,
        onBackTap: () {},
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: const Text('الكل'),
                      selected: _selectedCategory == 'all',
                      showCheckmark: false,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = 'all'),
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _selectedCategory == 'all'
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ...MockData.categories.map((cat) {
                    final active = _selectedCategory == cat.id;
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(cat.title),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat.id),
                        selectedColor: AppColors.navy,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: active ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text('صنايعية موثوقون قريبون منك', style: AppTextStyles.h3),
            const SizedBox(height: 10),
            TechnicianCard(
              technician: MockData.primaryTechnician,
              onInspectTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ServiceDetailScreen(),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('أماكن وخدمات الحي الموثقة', style: AppTextStyles.h3),
            const SizedBox(height: 10),
            if (places.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'لا توجد أماكن مسجلة في هذا التصنيف حالياً.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
              )
            else
              ...places.map((place) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PlaceCard(
                    place: place,
                    isSaved: storage.isSaved(place.id),
                    onBookmarkTap: () => storage.toggleSaved(place.id),
                    onActionTap: () => AppNotifications.showToast(
                      context,
                      '${place.name} — ${place.address}',
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
