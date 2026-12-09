import 'dart:async';

import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/screens/achievements/achievements_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';

/// Opens the screen a tapped notification is about.
///
/// A tap that launches the app arrives before the splash screen has found out
/// whether anyone is signed in, so it waits for the first navigation to end.
/// A tap with no one signed in is dropped: the app already shows login then.
class NotificationRouter extends NavigatorObserver {
  NotificationRouter({
    required this.service,
    required this.auth,
    required this.navigatorKey,
  });

  final NotificationsService service;
  final AuthProvider auth;
  final GlobalKey<NavigatorState> navigatorKey;

  StreamSubscription<NotificationTarget>? _taps;
  NotificationTarget? _pending;
  bool _settled = false;

  Future<void> start() async {
    _taps = service.taps.listen(_open);
    final launch = await service.launchTarget();
    if (launch != null) _open(launch);
  }

  void dispose() => _taps?.cancel();

  void _open(NotificationTarget target) {
    if (!_settled) {
      _pending = target;
      return;
    }
    final state = navigatorKey.currentState;
    if (state == null || !auth.isLoggedIn) return;
    state.push(
      MaterialPageRoute(
        builder: (_) => switch (target) {
          NotificationTarget.badge => const AchievementsScreen(),
          NotificationTarget.weeklySummary => const TrailHistoryScreen(),
        },
      ),
    );
  }

  void _navigated() {
    if (_settled) return;
    _settled = true;
    final pending = _pending;
    _pending = null;
    if (pending == null) return;
    // After the route that settled things has finished being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _open(pending));
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _navigated();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _navigated();
  }
}
