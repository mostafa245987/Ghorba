import 'package:flutter/material.dart';
import '../storage/app_storage.dart';
import '../styles/global.dart';
import 'onboarding_screen.dart';

/// Root application layout configuring theme, RTL directionality, and local state scope.
/// Mirrors `src/app/_layout.tsx`.
class AppLayout extends StatefulWidget {
  final Widget? home;

  const AppLayout({super.key, this.home});

  @override
  State<AppLayout> createState() => _AppLayoutState();
}

class _AppLayoutState extends State<AppLayout> {
  final AppStorage _storage = AppStorage();

  @override
  void dispose() {
    _storage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStorageScope(
      storage: _storage,
      child: MaterialApp(
        title: 'مُغْتَرِب',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        builder: (context, child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: widget.home ?? const OnboardingScreen(),
      ),
    );
  }
}
