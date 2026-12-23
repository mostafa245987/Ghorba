import 'package:flutter/material.dart';

import '../storage/app_storage.dart';
import '../styles/global.dart';
import '../core/session.dart';
import 'auth_api.dart';
import 'onboarding_screen.dart';
import 'tabs/tabs_layout.dart';

class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({
    super.key,
    required SessionController session,
    required super.child,
  }) : super(notifier: session);
  static SessionController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}

class AppLayout extends StatefulWidget {
  final Widget? home;
  const AppLayout({super.key, this.home});
  @override
  State<AppLayout> createState() => _AppLayoutState();
}

class _AppLayoutState extends State<AppLayout> {
  final session = AuthApi.enabled ? SessionController.live() : null;
  @override
  void initState() {
    super.initState();
    session?.restore();
  }

  @override
  void dispose() {
    session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    if (s == null) return _Shell(home: widget.home ?? const OnboardingScreen());
    return SessionScope(
      session: s,
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final page = switch (s.phase) {
            Phase.signedIn => const TabsLayout(initialIndex: 4),
            Phase.signedOut => const OnboardingScreen(),
            Phase.offline || Phase.locked => Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.notice ?? 'تعذر استعادة الجلسة'),
                        if (s.phase == Phase.offline)
                          FilledButton(
                            onPressed: s.restore,
                            child: const Text('إعادة المحاولة'),
                          ),
                        TextButton(
                          onPressed: () => s.clear(),
                          child: const Text('مسح الجلسة وتسجيل الدخول'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _ => const Scaffold(
              body: Center(child: Text('جارٍ التحقق من الجلسة…')),
            ),
          };
          return _Shell(key: ValueKey((s.phase, s.generation)), home: page);
        },
      ),
    );
  }
}

// Replacing this shell drops the complete Navigator stack and all user-scoped state.
class _Shell extends StatefulWidget {
  final Widget home;
  const _Shell({super.key, required this.home});
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  final storage = AppStorage(live: AuthApi.enabled);
  @override
  void dispose() {
    storage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppStorageScope(
    storage: storage,
    child: MaterialApp(
      title: 'مُغْتَرِب',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: widget.home,
    ),
  );
}
