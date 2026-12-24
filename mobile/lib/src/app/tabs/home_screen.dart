import 'dart:async';

import '../app_layout.dart' show SessionScope;

import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../data/directory.dart';
import '../../data/live_gui.dart';
import '../../components/home_header.dart';
import '../../components/place_card.dart';
import '../../components/service_category_grid.dart';
import '../../components/technician_card.dart';
import '../../components/tip_banner.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../../utils/notifications.dart';
import '../auth_api.dart';
import '../directory_page.dart';
import '../governorate_detail_screen.dart';
import '../service_detail_screen.dart';

/// Screen 4: Home Dashboard ("أهلاً بك يا أحمد في المعادي!").
/// Mirrors `src/app/(tabs)/index.tsx`.
class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  final ValueChanged<String>? onLocation;
  final ValueChanged<String> onOpenExploreCategory;

  const HomeScreen({
    super.key,
    required this.onSwitchTab,
    this.onLocation,
    required this.onOpenExploreCategory,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _searchQuery = '';
  Timer? _searchDebounce;
  DirectoryController? _live;
  bool _liveReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AuthApi.enabled && !_liveReady) {
      _liveReady = true;
      _live = DirectoryController(DirectoryRepository(SessionScope.of(context)))
        ..open('home');
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _live?.dispose();
    super.dispose();
  }

  void _runLiveSearch(String value) {
    final m = _live;
    if (m == null || m.centers.isEmpty) return;
    final trimmed = value.trim();
    if (m.query == trimmed && !m.busy && m.error == null) return;
    m.query = trimmed;
    m.open('home', start: 0);
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
    if (!AuthApi.enabled) return;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _runLiveSearch(value);
    });
  }

  void _onSearchSubmitted(String value) {
    _searchDebounce?.cancel();
    setState(() => _searchQuery = value);
    if (AuthApi.enabled) _runLiveSearch(value);
  }

  String _firstName(Object? full) {
    final value = liveText(full).trim();
    if (value.isEmpty) return 'مغترب';
    return value.split(RegExp(r'\s+')).first;
  }

  String _centerName(DirectoryController m) => m.centers.isEmpty
      ? ''
      : liveText(
          m.centers.firstWhere(
            (x) => x['id'] == m.gov,
            orElse: () => m.centers.first,
          )['name'],
        );

  String _districtName(DirectoryController m) {
    if (m.district.isEmpty) return _centerName(m);
    final row = m.districts.firstWhere(
      (x) => x['id'] == m.district,
      orElse: () => m.districts.first,
    );
    return liveText(row['name']);
  }

  void _openLiveDetail(BuildContext context, String kind, String id) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ServiceDetailScreen(kind: kind, id: id),
          ),
        )
        .then((_) {
          if (mounted) _live?.load();
        });
  }

  void _openLiveGovernoratePicker(DirectoryController m) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('تغيير المحافظة', style: AppTextStyles.h3),
                const SizedBox(height: 10),
                ...m.centers.map((center) {
                  final id = liveText(center['id']);
                  final selected = id == m.gov;
                  return ListTile(
                    leading: Icon(
                      Icons.location_on_outlined,
                      color: selected ? AppColors.terracotta : AppColors.navy,
                    ),
                    title: Text(liveText(center['name'])),
                    trailing: selected
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppColors.terracotta,
                          )
                        : null,
                    onTap: () {
                      m.locate(id);
                      widget.onLocation?.call(id);
                      Navigator.pop(ctx);
                      m.open('home');
                    },
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openDistrictPicker(AppStorage storage) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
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
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.terracotta,
                        )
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
    if (AuthApi.enabled) {
      final m = _live;
      if (m == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return ListenableBuilder(
        listenable: m,
        builder: (context, _) => m.busy && m.centers.isEmpty
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : m.error != null && m.centers.isEmpty
            ? Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => m.open('home'),
                    child: Text('${m.error} • إعادة المحاولة'),
                  ),
                ),
              )
            : _body(context, storage, m),
      );
    }
    return _body(context, storage, null);
  }

  Widget _body(
    BuildContext context,
    AppStorage storage,
    DirectoryController? m,
  ) {
    final liveItems = m == null ? <Json>[] : records(m.result);
    final livePlaceRows = liveItems.where((x) => x['kind'] == 'place').toList();
    final liveProviderRows = liveItems
        .where((x) => x['kind'] == 'provider')
        .toList();
    final userName = m == null
        ? storage.firstName
        : _firstName(m.profile['fullName']);
    final city = m == null ? storage.currentCity : _centerName(m);
    final district = m == null ? storage.currentDistrict : _districtName(m);
    final categories = m == null
        ? MockData.categoriesFor(storage.currentCity)
        : liveCategories(m.categories);
    final mockPlaces = m == null
        ? (() {
            final list = [...MockData.nearbyPlacesFor(storage.currentCity)];
            if (storage.currentCity == 'أسوان') {
              list.sort((a, b) {
                final aMatch = a.distanceText == storage.currentDistrict ? 0 : 1;
                final bMatch = b.distanceText == storage.currentDistrict ? 0 : 1;
                if (aMatch != bMatch) return aMatch - bMatch;
                return (b.rating ?? 0).compareTo(a.rating ?? 0);
              });
            }
            return list;
          })()
        : const <NearbyPlace>[];
    final isSearching = _searchQuery.trim().isNotEmpty;
    final places = m == null
        ? mockPlaces
              .where((p) {
                if (!isSearching) return true;
                final q = _searchQuery.trim();
                return p.name.contains(q) ||
                    p.badgeText.contains(q) ||
                    p.distanceText.contains(q) ||
                    p.address.contains(q);
              })
              .take(isSearching ? 20 : (storage.currentCity == 'أسوان' ? 6 : 2))
              .toList()
        : livePlaceRows
              .map(livePlace)
              .take(isSearching ? 20 : 2)
              .toList();
    final liveTechRow = liveProviderRows.isEmpty
        ? null
        : liveProviderRows.first;
    final technician = m == null
        ? MockData.primaryTechnician
        : liveTechRow == null
        ? null
        : liveTechnician(liveTechRow);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeHeader(
              userName: userName,
              city: city,
              district: district,
              searchQuery: _searchQuery,
              onSearchChanged: _onSearchChanged,
              onSearchSubmitted: _onSearchSubmitted,
              onLocationTap: () => m == null
                  ? _openDistrictPicker(storage)
                  : _openLiveGovernoratePicker(m),
              onNotificationTap: () => AppNotifications.showToast(
                context,
                m == null
                    ? 'لا توجد إشعارات جديدة حالياً'
                    : 'الإشعارات غير متصلة بعد',
              ),
              onProfileTap: () => widget.onSwitchTab(4),
              onFilterTap: () => widget.onSwitchTab(1),
            ),

            if (m != null && m.busy) const LinearProgressIndicator(),

            if (isSearching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'نتائج البحث عن "${_searchQuery.trim()}"',
                            style: AppTextStyles.h3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (m == null || !m.busy)
                          Text(
                            '${places.length} نتيجة',
                            style: AppTextStyles.caption,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (m != null && m.error != null)
                      TextButton(
                        onPressed: () => _runLiveSearch(_searchQuery),
                        child: Text('${m.error} • إعادة المحاولة'),
                      )
                    else if (m != null && m.busy)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            'جارٍ البحث...',
                            style: AppTextStyles.bodySecondary,
                          ),
                        ),
                      )
                    else if (places.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'لا توجد نتائج مطابقة لبحثك.',
                          style: AppTextStyles.bodySecondary,
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      ...places.map((place) {
                        Json row = const {};
                        if (m != null) {
                          for (final item in livePlaceRows) {
                            if (liveText(item['id']) == place.id) {
                              row = item;
                              break;
                            }
                          }
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PlaceCard(
                            place: place,
                            isSaved: m == null
                                ? storage.isSaved(place.id)
                                : flagValue(row['saved']),
                            onBookmarkTap: () => m == null
                                ? storage.toggleSaved(place.id)
                                : m.save('saved/place/${row['id']}', {
                                    'saved': !flagValue(row['saved']),
                                  }),
                            onTap: m == null
                                ? null
                                : () => _openLiveDetail(
                                    context,
                                    'place',
                                    liveText(row['id']),
                                  ),
                            onActionTap: () => m == null
                                ? AppNotifications.showToast(
                                    context,
                                    '${place.name} — ${place.address} (${place.phone})',
                                  )
                                : _openLiveDetail(
                                    context,
                                    'place',
                                    liveText(row['id']),
                                  ),
                          ),
                        );
                      }),
                  ],
                ),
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
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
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
                                  const AdaptiveLine(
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
                                    'أنا جديد هنا في $district',
                                    style: AppTextStyles.h3,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    m != null
                                        ? "قائمة مهام ونصائح محلية للبدء في محافظتك"
                                        : 'خريطة تفاعلية لأول ٧ أيام: محطات المترو، مكاتب البريد، فروع الاتصالات، وأفضل أماكن المعيشة.',
                                    style: AppTextStyles.bodySecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: FilledButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => m == null
                                                ? const GovernorateDetailScreen()
                                                : const DirectoryPage('guide'),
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
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.md,
                                          ),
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
                        if (m == null)
                          const AdaptiveLine(
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                size: 13,
                                color: AppColors.textMuted,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'محدث للأسبوع الحالي',
                                style: AppTextStyles.caption,
                              ),
                              Spacer(),
                              Text(
                                'قراءة ٤ دقائق',
                                style: AppTextStyles.caption,
                              ),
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
                        onPressed: () => widget.onOpenExploreCategory('all'),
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
                    categories: categories,
                    onCategoryTap: (category) {
                      if (m != null) {
                        widget.onOpenExploreCategory(category.id);
                      } else if (category.id == 'technicians') {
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
                  AdaptiveLine(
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
                          district,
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
                    'استكشف الأماكن حسب المحافظة والحي',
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
                      Json row = const {};
                      if (m != null) {
                        for (final item in livePlaceRows) {
                          if (liveText(item['id']) == place.id) {
                            row = item;
                            break;
                          }
                        }
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PlaceCard(
                          place: place,
                          isSaved: m == null
                              ? storage.isSaved(place.id)
                              : flagValue(row['saved']),
                          onBookmarkTap: () => m == null
                              ? storage.toggleSaved(place.id)
                              : m.save('saved/place/${row['id']}', {
                                  'saved': !flagValue(row['saved']),
                                }),
                          onTap: m == null
                              ? null
                              : () => _openLiveDetail(
                                  context,
                                  'place',
                                  liveText(row['id']),
                                ),
                          onActionTap: () => m == null
                              ? AppNotifications.showToast(
                                  context,
                                  '${place.name} — ${place.address} (${place.phone})',
                                )
                              : _openLiveDetail(
                                  context,
                                  'place',
                                  liveText(row['id']),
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
                                    'بيانات مقدمي الخدمات وتقييماتهم',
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
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Text(
                                'خدمات',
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
                        if (technician == null)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'لا يوجد فنّيون متاحون حالياً في محافظتك.',
                              style: AppTextStyles.bodySecondary,
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          TechnicianCard(
                            technician: technician,
                            feeText: m == null
                                ? null
                                : liveFeeText(liveTechRow!).isEmpty
                                ? '—'
                                : '${liveFeeText(liveTechRow)} ج.م',
                            metaText: m == null
                                ? null
                                : liveProviderMeta(liveTechRow!),
                            metaIcon: m == null
                                ? null
                                : Icons.verified_outlined,
                            onInspectTap: () {
                              if (m == null) {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const ServiceDetailScreen(),
                                  ),
                                );
                              } else {
                                _openLiveDetail(
                                  context,
                                  'provider',
                                  liveText(liveTechRow!['id']),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Daily Local Tip Banner
                  if (m == null)
                    TipBanner(
                      title: 'نصيحة مغترب اليوم ب$district',
                      body: 'شارع 9 هو شريان الحركة والمطاعم؛ تجنب الزحام المروري بالاعتماد على محطة مترو المعادي ومحطة ثكنات المعادي.',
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
