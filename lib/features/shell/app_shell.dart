import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/humrah_logo.dart';
import '../alerts/presentation/alerts_centre_screen.dart';
import '../announcements/data/announcement_repository.dart';
import '../auth/auth_service.dart';
import '../home/presentation/home_screen.dart';
import '../map/live_map_screen.dart';
import '../more/more_screen.dart';
import '../routes/presentation/routes_screen.dart';

/// App shell: five pages (Home, Live Track, Routes, Alerts, More).
/// Bottom NavigationBar on narrow screens, NavigationRail on wide
/// screens. The Alerts destination carries the unread badge.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  /// Pages build on first visit and stay alive after, so the Live
  /// Track GPS stream does not start until the page is opened.
  final Set<int> _visited = {0};

  void _openTab(int index) => setState(() {
        _index = index;
        _visited.add(index);
      });

  @override
  Widget build(BuildContext context) {
    // Watch the language so the rail labels and the Guest label
    // rebuild immediately when it changes.
    context.watch<LanguageService>();
    final l10n = AppLocalizations.of(context);
    final announcements = context.watch<AnnouncementRepository>();
    final auth = context.watch<AuthService>();
    final unread = announcements.unreadCount;
    final pages = <Widget>[
      HomeScreen(onOpenTab: _openTab),
      // Not const: const pages would skip rebuilding on language change.
      // ignore: prefer_const_constructors
      LiveMapScreen(embedded: true),
      // ignore: prefer_const_constructors
      RoutesScreen(),
      // ignore: prefer_const_constructors
      AlertsCentreScreen(),
      // ignore: prefer_const_constructors
      MoreScreen(),
    ];
    final destinations = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home, l10n.navHome),
      (Icons.my_location_outlined, Icons.my_location, l10n.navLiveTrack),
      (Icons.route_outlined, Icons.route, l10n.navRoutes),
      (Icons.notifications_outlined, Icons.notifications, l10n.navAlerts),
      (Icons.more_horiz, Icons.more_horiz, l10n.navMore),
    ];

    // Selected state must be unmistakable: deep teal filled pill with a
    // white icon; unselected icons are dark teal on white/cream. The
    // amber alerts badge stays visible on both.
    Widget badgeIcon(IconData icon, int i, {required bool selected}) {
      final widget = Icon(
        icon,
        color: selected ? Colors.white : AppTheme.primaryTealDark,
      );
      if (i != 3 || unread == 0) return widget;
      return Badge(
        label: Text('$unread',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700)),
        backgroundColor: AppTheme.amberBright,
        child: widget,
      );
    }

    const selectedLabel = TextStyle(
      color: AppTheme.primaryTeal,
      fontWeight: FontWeight.w700,
    );
    const unselectedLabel = TextStyle(
      color: AppTheme.primaryTealDark,
      fontWeight: FontWeight.w500,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final body = IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < pages.length; i++)
              _visited.contains(i) ? pages[i] : const SizedBox.shrink(),
          ],
        );
        return Scaffold(
          appBar: AppBar(
            title: const HumrahWordmark(),
            actions: [
              if (auth.photoUrl != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundImage: NetworkImage(auth.photoUrl!),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: Center(
                    child: Text(
                      auth.isGuest
                          ? l10n.guestUser
                          : (auth.displayName ?? auth.email ?? ''),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              if (auth.isDemo)
                MaterialBanner(
                  content: Text(l10n.demoBanner),
                  leading: const Icon(Icons.science_outlined),
                  actions: const [SizedBox.shrink()],
                ),
              Expanded(
                child: wide
                    ? Row(
                        children: [
                          NavigationRail(
                            selectedIndex: _index,
                            onDestinationSelected: _openTab,
                            labelType: NavigationRailLabelType.all,
                            backgroundColor: Colors.white,
                            indicatorColor: AppTheme.primaryTeal,
                            selectedLabelTextStyle: selectedLabel,
                            unselectedLabelTextStyle: unselectedLabel,
                            selectedIconTheme:
                                const IconThemeData(color: Colors.white),
                            unselectedIconTheme: const IconThemeData(
                                color: AppTheme.primaryTealDark),
                            destinations: [
                              for (var i = 0; i < destinations.length; i++)
                                NavigationRailDestination(
                                  icon: badgeIcon(destinations[i].$1, i,
                                      selected: false),
                                  selectedIcon: badgeIcon(destinations[i].$2, i,
                                      selected: true),
                                  label: Text(destinations[i].$3),
                                ),
                            ],
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: body),
                        ],
                      )
                    : body,
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _openTab,
                  backgroundColor: Colors.white,
                  indicatorColor: AppTheme.primaryTeal,
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? selectedLabel
                        : unselectedLabel,
                  ),
                  destinations: [
                    for (var i = 0; i < destinations.length; i++)
                      NavigationDestination(
                        icon: badgeIcon(destinations[i].$1, i, selected: false),
                        selectedIcon:
                            badgeIcon(destinations[i].$2, i, selected: true),
                        label: destinations[i].$3,
                      ),
                  ],
                ),
        );
      },
    );
  }
}
