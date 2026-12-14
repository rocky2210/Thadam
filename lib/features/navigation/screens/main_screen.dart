import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:thadam/features/home/screens/home_screen.dart';
import 'package:thadam/features/list/screens/media_list_screen.dart';
import 'package:thadam/features/calendar/screens/calendar_screen.dart';
import 'package:thadam/features/browse/screens/browse_screen.dart';
import 'package:thadam/features/profile/screens/profile_screen.dart';

/// The main app shell with five top-level tabs in an IndexedStack.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late AppStartPage _selectedPage;
  final _mountedTabs = <AppStartPage>{};

  Widget _page(AppStartPage page) => switch (page) {
    AppStartPage.home => const HomeScreen(),
    AppStartPage.list => MediaListScreen(isActive: _selectedPage == page),
    AppStartPage.calendar => const CalendarScreen(),
    AppStartPage.browse => const BrowseScreen(),
    AppStartPage.profile => const ProfileScreen(),
  };

  @override
  void initState() {
    super.initState();
    _selectedPage = SettingsManager().defaultStartPage;
    _mountedTabs.add(_selectedPage);
    // Restore cached airing reminders even when My List starts offscreen.
    if (getIt<AuthService>().isLoggedIn) {
      _mountedTabs.add(AppStartPage.list);
    }
  }

  void _onItemTapped(AppStartPage page) {
    if (_selectedPage == page) return;
    setState(() {
      _selectedPage = page;
      _mountedTabs.add(page);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([SettingsManager(), getIt<AuthService>()]),
      builder: (context, _) {
        final settings = SettingsManager();
        final isFloating = settings.navBarStyle == NavBarStyle.floating;

        return Scaffold(
          extendBody: isFloating,
          body: IndexedStack(
            key: ValueKey(getIt<AuthService>().currentAccount?.id),
            index: _selectedPage.index,
            children: [
              for (final page in AppStartPage.values)
                if (_mountedTabs.contains(page))
                  TickerMode(enabled: page == _selectedPage, child: _page(page))
                else
                  const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: ThadamBottomNav(
            selectedPage: _selectedPage,
            pageOrder: settings.navigationOrder,
            onDestinationSelected: _onItemTapped,
            floating: isFloating,
          ),
        );
      },
    );
  }
}
