import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'brand.dart';
import 'pro_service.dart';
import 'repo.dart';
import 'store.dart';
import 'ui/home_screen.dart';
import 'ui/menu_screen.dart';
import 'ui/plan_screen.dart';
import 'ui/events_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Repo.I.load();
  await store.load();
  // Reconcile with Play in the background — cached entitlement already showed
  // the right state, so startup never waits on the network.
  unawaited(proService.init());
  runApp(const SouffleApp());
}

class SouffleApp extends StatelessWidget {
  const SouffleApp({super.key});
  @override
  Widget build(BuildContext context) {
    // Rebuild the whole app when theme mode or font scale changes.
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Light by default; 2 = Dark. (Legacy value 0 falls through to light.)
        final dark = store.themeMode == 2;
        Brand.dark = dark; // color getters read this before the tree builds
        // The home the splash hands off to (accessibility-wrapped on Windows).
        final shell = Platform.isWindows
            ? const ExcludeSemantics(child: HomeShell())
            : const HomeShell();
        Widget home = SplashScreen(next: shell);
        if (Platform.isWindows) home = ExcludeSemantics(child: home);
        return MaterialApp(
          title: 'Soufflé',
          debugShowCheckedModeBanner: false,
          theme: Brand.themeFor(dark),
          // App-wide font scaling — proportional, no distortion. The app is
          // phone-first; on desktop it runs in a phone-shaped window (set in
          // windows/runner/main.cpp) so layouts render naturally.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(store.textScale)),
            child: child!,
          ),
          home: home,
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  void _go(int i) => setState(() => _tab = i);

  // (icon, selectedIcon, label) for each destination.
  static const _navItems = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.restaurant_menu, Icons.restaurant_menu, 'Recipes'),
    (Icons.event_note, Icons.event_note, 'Planner'),
    (Icons.celebration_outlined, Icons.celebration, 'Catering'),
    (Icons.grid_view, Icons.grid_view, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    // Home can jump to other tabs via _go; the rest are self-contained.
    final screens = [
      HomeScreen(onNavigate: _go),
      const RecipesScreen(),
      const PlanScreen(),
      const CateringTab(),
      const MoreScreen(),
    ];
    final desktop =
        Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    // Rebuild on theme change too, so the chrome re-colors with the rest.
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Desktop: a real left sidebar (like a native program), not a phone
        // tab bar. Mobile: the bottom navigation bar.
        if (desktop) {
          return Scaffold(
            body: Row(children: [
              _sidebar(),
              Container(width: 1, color: Brand.leafFill),
              Expanded(child: IndexedStack(index: _tab, children: screens)),
            ]),
          );
        }
        return Scaffold(
          body: IndexedStack(index: _tab, children: screens),
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: Brand.paper,
              indicatorColor: Brand.gold.withValues(alpha: 0.22),
              iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
                  color: s.contains(WidgetState.selected)
                      ? Brand.gold
                      : Brand.muted)),
              labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
                  fontSize: 11,
                  fontWeight: s.contains(WidgetState.selected)
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: s.contains(WidgetState.selected)
                      ? Brand.gold
                      : Brand.muted)),
            ),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _go,
              destinations: [
                for (final it in _navItems)
                  NavigationDestination(
                      icon: Icon(it.$1),
                      selectedIcon: Icon(it.$2),
                      label: it.$3),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The desktop left navigation sidebar: wordmark on top, destinations below.
  Widget _sidebar() => Container(
        width: 214,
        // Leaf is the sidebar ground per the palette - the same value in both
        // themes, so this pane stays dark even in the light theme.
        color: Brand.leafFill,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 20, 22),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Brand.wordmark(size: 19, tagline: false, onDark: true),
              ),
            ),
            for (var i = 0; i < _navItems.length; i++)
              _navTile(i, _navItems[i].$1, _navItems[i].$2, _navItems[i].$3),
            const Spacer(),
          ],
        ),
      );

  Widget _navTile(int i, IconData icon, IconData sel, String label) {
    final on = _tab == i;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        // Selected item is a brass fill; its label takes the ink ground.
        color: on ? Brand.brass : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _go(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(on ? sel : icon,
                  size: 20,
                  color: on
                      ? Brand.onFill(Brand.brass)
                      : const Color(0xFFC9CCBB)),
              const SizedBox(width: 14),
              Text(label,
                  style: TextStyle(
                      fontSize: 14.5,
                      fontFamily: Brand.displayFace,
                      color: on
                          ? Brand.onFill(Brand.brass)
                          : const Color(0xFFE8E4D6))),
            ]),
          ),
        ),
      ),
    );
  }
}
