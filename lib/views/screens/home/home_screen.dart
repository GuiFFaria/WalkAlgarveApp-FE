import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/tab_bar/app_tab_bar_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/coming_soon/coming_soon_screen.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/screens/zones_list/zones_list_screen.dart';

/// The top-level screens behind the bottom tab bar. Screens pushed from a tab
/// cover the bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  late final WalkStore _walks = WalkStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<void> _connections;

  /// Walks saved offline are sent from here, which stays open while signed in.
  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _sendWalks);
    _connections = ConnectivityHelper.connections.listen((_) => _sendWalks());
    _sendWalks();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _connections.cancel();
    super.dispose();
  }

  void _sendWalks() => unawaited(_walks.sync());

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const ZonesListScreen(),
          ComingSoonScreen(
            title: translations.favorites,
            icon: Icons.favorite_border,
          ),
          TrailHistoryScreen(visible: _selectedIndex == 2),
          ProfileScreen(visible: _selectedIndex == 3),
        ],
      ),
      bottomNavigationBar: AppTabBarWidget(
        selectedIndex: _selectedIndex,
        onSelected: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}
