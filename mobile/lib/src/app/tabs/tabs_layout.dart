import '../directory_page.dart';
import '../auth_api.dart';

import 'package:flutter/material.dart';

import '../../styles/global.dart';
import 'account_screen.dart';
import 'community_screen.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';

/// 5-Tab Bottom Navigation Shell.
/// Mirrors `src/app/(tabs)/_layout.tsx`.
class TabsLayout extends StatefulWidget {
  final int initialIndex;

  const TabsLayout({super.key, this.initialIndex = 0});

  @override
  State<TabsLayout> createState() => _TabsLayoutState();
}

class _TabsLayoutState extends State<TabsLayout> {
  late int _currentIndex;
  String _exploreCategory = 'all';

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _openExploreWithCategory(String categoryId) {
    setState(() {
      _exploreCategory = categoryId;
      _currentIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = AuthApi.enabled
        ? [
            for (final (i, tab) in ['home', 'explore', 'map'].indexed)
              if (i == _currentIndex)
                DirectoryPage(tab, key: ValueKey(tab))
              else
                const SizedBox.shrink(),
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('هذا القسم غير متصل بالخادم بعد'),
              ),
            ),
            const AccountScreen(),
          ]
        : [
            HomeScreen(
              onSwitchTab: _switchTab,
              onOpenExploreCategory: _openExploreWithCategory,
            ),
            ExploreScreen(initialCategoryId: _exploreCategory),
            const MapScreen(),
            CommunityScreen(onProfileTap: () => _switchTab(4)),
            const AccountScreen(),
          ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.orangeSoft,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? AppColors.terracotta
                    : AppColors.textSecondary,
              );
            }),
          ),
          child: NavigationBar(
            height: 66,
            selectedIndex: _currentIndex,
            onDestinationSelected: _switchTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, color: AppColors.textSecondary),
                selectedIcon: Icon(
                  Icons.home_rounded,
                  color: AppColors.terracotta,
                ),
                label: 'الرئيسية',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.explore_outlined,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  Icons.explore_rounded,
                  color: AppColors.terracotta,
                ),
                label: 'استكشف',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined, color: AppColors.textSecondary),
                selectedIcon: Icon(
                  Icons.map_rounded,
                  color: AppColors.terracotta,
                ),
                label: 'الخريطة',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.groups_outlined,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  Icons.groups_rounded,
                  color: AppColors.terracotta,
                ),
                label: 'المجتمع',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.textSecondary,
                ),
                selectedIcon: Icon(
                  Icons.person_rounded,
                  color: AppColors.terracotta,
                ),
                label: 'حسابي',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
