import '../directory_page.dart' show filterPanel, directoryPages;
import '../app_layout.dart' show SessionScope;

import 'package:flutter/material.dart';

import '../../components/app_top_bar.dart';
import '../../components/place_card.dart';
import '../../components/technician_card.dart';
import '../../core/session.dart';
import '../../data/directory.dart';
import '../../data/live_gui.dart';
import '../../storage/app_storage.dart';
import '../../storage/mock_data.dart';
import '../../styles/global.dart';
import '../../utils/notifications.dart';
import '../auth_api.dart';
import '../service_detail_screen.dart';

/// Explore Services & Neighborhood Places tab ("استكشف").
class ExploreScreen extends StatefulWidget {
  final String? governorate;
  final String initialCategoryId;

  const ExploreScreen({
    super.key,
    this.governorate,
    this.initialCategoryId = 'all',
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late String _selectedCategory;
  DirectoryController? _live;
  bool _liveReady = false;

  bool get _isLive => AuthApi.enabled;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategoryId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isLive && !_liveReady) {
      _liveReady = true;

      _live = DirectoryController(DirectoryRepository(SessionScope.of(context)))
        ..gov = widget.governorate ?? ''
        ..category = _selectedCategory == 'all' ? '' : _selectedCategory;
      _live!.open('explore');
    }
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _selectedCategory = widget.initialCategoryId;
      if (_isLive && _live != null) {
        _live!.category = widget.initialCategoryId == 'all'
            ? ''
            : widget.initialCategoryId;
        _live!.open('explore', start: 0);
      }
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

  void _openDetail(BuildContext context, String kind, String id) {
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
    final liveItems = m == null ? <Json>[] : records(m.result);
    final liveProviders = liveItems
        .where((x) => x['kind'] == 'provider')
        .toList();
    final livePlaces = liveItems.where((x) => x['kind'] == 'place').toList();

    final places = m == null
        ? MockData.nearbyPlacesFor(storage.currentCity).where((place) {
            if (_selectedCategory == 'all') return true;
            return place.categoryId == _selectedCategory;
          }).toList()
        : livePlaces.map(livePlace).toList();
    final providers = m == null
        ? [MockData.primaryTechnician]
        : liveProviders.map((x) => liveTechnician(x)).toList();
    final categories = m == null
        ? MockData.categoriesFor(storage.currentCity)
        : liveCategories(m.categories);
    final selectedId = m == null
        ? _selectedCategory
        : (m.category.isEmpty ? 'all' : m.category);
    final district = m == null ? storage.currentDistrict : _liveDistrict(m);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'استكشف خدمات $district',
        showShare: false,
        onBackTap: () {},
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(12) > 15 ? 56 : 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: const Text('الكل'),
                      selected: selectedId == 'all',
                      showCheckmark: false,
                      onSelected: (_) => _selectCategory(m, 'all'),
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: selectedId == 'all'
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ...categories.map((cat) {
                    final active = selectedId == cat.id;
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(cat.title),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) => _selectCategory(m, cat.id),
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
            if (m != null && m.centers.isNotEmpty) filterPanel(m),
            if (m != null && m.busy && m.result.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (m != null && m.error != null && m.result.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  m.error!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.center,
                child: FilledButton(
                  onPressed: () => m.load(),
                  child: const Text('إعادة التحميل'),
                ),
              ),
            ] else ...[
              const Text('مقدمو الخدمات المعتمدون', style: AppTextStyles.h3),
              const SizedBox(height: 10),
              if (providers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'لا يوجد فنّيون متاحون في هذا التصنيف حالياً.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySecondary,
                  ),
                )
              else
                ...providers.asMap().entries.map((entry) {
                  final index = entry.key;
                  final tech = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TechnicianCard(
                      technician: tech,
                      feeText: m == null
                          ? null
                          : liveFeeText(liveProviders[index]).isEmpty
                          ? '—'
                          : '${liveFeeText(liveProviders[index])} ج.م',
                      metaText: m == null
                          ? null
                          : liveProviderMeta(liveProviders[index]),
                      metaIcon: m == null ? null : Icons.verified_outlined,
                      onInspectTap: () {
                        if (m == null) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ServiceDetailScreen(),
                            ),
                          );
                        } else {
                          _openDetail(
                            context,
                            'provider',
                            liveText(liveProviders[index]['id']),
                          );
                        }
                      },
                    ),
                  );
                }),
              const SizedBox(height: 18),
              const Text('أماكن وخدمات الحي', style: AppTextStyles.h3),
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
                ...places.asMap().entries.map((entry) {
                  final place = entry.value;
                  Json row = const {};
                  if (m != null) {
                    for (final item in livePlaces) {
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
                          : () => _openDetail(
                              context,
                              'place',
                              liveText(row['id']),
                            ),
                      onActionTap: () => m == null
                          ? AppNotifications.showToast(
                              context,
                              '${place.name} — ${place.address}',
                            )
                          : _openDetail(context, 'place', liveText(row['id'])),
                    ),
                  );
                }),
            ],
            if (m != null) directoryPages(m),
          ],
        ),
      ),
    );
  }

  void _selectCategory(DirectoryController? m, String id) {
    setState(() => _selectedCategory = id);
    if (m != null) {
      m.category = id == 'all' ? '' : id;
      m.open('explore', start: 0);
    }
  }
}
