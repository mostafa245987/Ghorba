import 'package:flutter/material.dart';
import '../../components/home_header.dart';
import '../../components/place_card.dart';
import '../../components/service_category_grid.dart';
import '../../components/technician_card.dart';
import '../../components/tip_banner.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../../utils/notifications.dart';
import '../governorate_detail_screen.dart';
import '../service_detail_screen.dart';

/// Screen 4: Home Dashboard ("أهلاً بك يا أحمد في المعادي!").
/// Mirrors `src/app/(tabs)/index.tsx`.
class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  final ValueChanged<String> onOpenExploreCategory;

  const HomeScreen({
    super.key,
    required this.onSwitchTab,
    required this.onOpenExploreCategory,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _searchQuery = '';

  void _openDistrictPicker(AppStorage storage) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تغيير المحافظة أو الحي', style: AppTextStyles.h3),
              const SizedBox(height: 10),
              ...MockData.governorates.map((gov) {
                final selected = gov == storage.selectedGovernorate;
                return ListTile(
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: selected ? AppColors.terracotta : AppColors.navy,
                  ),
                  title: Text(gov),
                  trailing: selected
                      ? const Icon(Icons.check_rounded,
                          color: AppColors.terracotta)
                      : null,
                  onTap: () {
                    storage.setGovernorate(gov);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    final places = MockData.nearbyPlaces.where((p) {
      if (_searchQuery.trim().isEmpty) return true;
      return p.name.contains(_searchQuery) || p.badgeText.contains(_searchQuery);
    }).take(2).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeHeader(
              userName: storage.firstName,
              city: storage.currentCity,
              district: storage.currentDistrict,
              searchQuery: _searchQuery,
              onSearchChanged: (val) => setState(() => _searchQuery = val),
              onLocationTap: () => _openDistrictPicker(storage),
              onNotificationTap: () => AppNotifications.showToast(
                context,
                'لا توجد إشعارات جديدة حالياً',
              ),
              onProfileTap: () => widget.onSwitchTab(4),
              onFilterTap: () => widget.onSwitchTab(1),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Featured Newcomer Guide Card ("أنا جديد هنا في المعادي")
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Street Thumbnail Illustration
                            Container(
                              width: 86,
                              height: 98,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFF4F772D),
                                    Color(0xFF90A955),
                                    Color(0xFF31572C),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: const Icon(
                                Icons.park_outlined,
                                color: Colors.white,
                                size: 38,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.menu_book_rounded,
                                        size: 13,
                                        color: AppColors.terracotta,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'دليل المغترب الجديد',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.terracotta,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'أنا جديد هنا في ${storage.currentDistrict}',
                                    style: AppTextStyles.h3,
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'خريطة تفاعلية لأول ٧ أيام: محطات المترو، مكاتب البريد، فروع الاتصالات، وأفضل أماكن المعيشة.',
                                    style: AppTextStyles.bodySecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: FilledButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const GovernorateDetailScreen(),
                                          ),
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.terracotta,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(AppRadius.md),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'افتح الدليل',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        const Row(
                          children: [
                            Icon(Icons.verified_outlined,
                                size: 13, color: AppColors.textMuted),
                            SizedBox(width: 5),
                            Text('محدث للأسبوع الحالي',
                                style: AppTextStyles.caption),
                            Spacer(),
                            Text('قراءة ٤ دقائق', style: AppTextStyles.caption),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Core Services Section
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الخدمات الأساسية', style: AppTextStyles.h2),
                            Text(
                              'كل ما يلزمك ليتم يومك بسهولة',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onSwitchTab(1),
                        child: const Text(
                          'عرض الكل >',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  ServiceCategoryGrid(
                    categories: MockData.categories,
                    onCategoryTap: (category) {
                      if (category.id == 'technicians') {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ServiceDetailScreen(),
                          ),
                        );
                      } else {
                        widget.onOpenExploreCategory(category.id);
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  // Popular Places Near You
                  Row(
                    children: [
                      const Text(
                        'أشهر الأماكن في محيطك',
                        style: AppTextStyles.h2,
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          storage.currentDistrict,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyDark,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _CircleArrowButton(
                        icon: Icons.chevron_left_rounded,
                        onTap: () => widget.onSwitchTab(1),
                      ),
                      const SizedBox(width: 6),
                      _CircleArrowButton(
                        icon: Icons.chevron_right_rounded,
                        onTap: () => widget.onSwitchTab(1),
                      ),
                    ],
                  ),
                  const Text(
                    'ترشيحات موثوقة من سكان الحي القدامى',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 10),

                  if (places.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'لا توجد نتائج مطابقة لبحثك.',
                        style: AppTextStyles.bodySecondary,
                        textAlign: TextAlign.center,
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
                            '${place.name} — ${place.address} (${place.phone})',
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 12),

                  // Trusted Technicians Section
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                color: AppColors.navy,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'صنايعية موثوقون',
                                    style: AppTextStyles.h3,
                                  ),
                                  Text(
                                    'فحص هويات وتقييمات حقيقية من الجيران',
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Text(
                                'مضمون',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TechnicianCard(
                          technician: MockData.primaryTechnician,
                          onInspectTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ServiceDetailScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Daily Local Tip Banner
                  TipBanner(
                    title: 'نصيحة مغترب اليوم ب${storage.currentDistrict}',
                    body:
                        'شارع 9 هو شريان الحركة والمطاعم؛ تجنب الزحام المروري بالاعتماد على محطة مترو المعادي ومحطة ثكنات المعادي.',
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

class _CircleArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleArrowButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 18, color: AppColors.navy),
      ),
    );
  }
}
