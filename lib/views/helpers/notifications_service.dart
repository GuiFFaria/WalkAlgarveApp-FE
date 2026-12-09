import 'dart:async';

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';
import 'package:walk_algarve_app/views/helpers/weekly_summary.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_style.dart';

/// Where a tapped notification leads.
enum NotificationTarget {
  badge,
  weeklySummary;

  static NotificationTarget? fromPayload(String? payload) =>
      NotificationTarget.values.asNameMap()[payload];
}

enum NotificationChannel { badges, weekly }

/// What the service needs from the device, so tests can stand in for it.
abstract class NotificationsGateway {
  /// [onTap] gets the payload of a notification the user opened.
  Future<void> init(void Function(String? payload) onTap);

  /// The payload of the notification that launched the app, if one did.
  Future<String?> launchPayload();

  Future<void> show({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required String title,
    required String body,
    required String payload,
  });

  Future<void> schedule({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<bool> hasPermission();

  Future<bool> requestPermission();
}

/// Shows the badge notification and keeps the weekly summary scheduled.
class NotificationsService {
  NotificationsService({
    required NotificationsGateway gateway,
    Future<String> Function()? timezoneName,
  }) : _gateway = gateway,
       _timezoneName =
           timezoneName ??
           (() async => (await FlutterTimezone.getLocalTimezone()).identifier);

  static const weeklyId = 1;

  final NotificationsGateway _gateway;
  final Future<String> Function() _timezoneName;
  final _taps = StreamController<NotificationTarget>.broadcast();
  bool _ready = false;
  bool _zonesLoaded = false;

  /// Notifications the user opened while the app was running.
  Stream<NotificationTarget> get taps => _taps.stream;

  /// The zone last read from the device.
  tz.Location get location => tz.local;

  /// Reads the device's zone again, as the user may have travelled or changed
  /// it since the app started. Null if it can't be told, when a time written
  /// in it would be a guess.
  Future<tz.Location?> currentLocation() async {
    try {
      if (!_zonesLoaded) {
        tz_data.initializeTimeZones();
        _zonesLoaded = true;
      }
      final zone = tz.getLocation(await _timezoneName());
      tz.setLocalLocation(zone);
      return zone;
    } catch (e) {
      DebugLogger.error('Notifications', 'Time zone unknown', e);
      return null;
    }
  }

  /// Never throws: without notifications the app still works.
  Future<void> init() async {
    if (_ready) return;
    await currentLocation();
    try {
      await _gateway.init(_onTap);
      _ready = true;
    } catch (e) {
      DebugLogger.error('Notifications', 'Init failed', e);
    }
  }

  void _onTap(String? payload) {
    final target = NotificationTarget.fromPayload(payload);
    if (target != null) _taps.add(target);
  }

  Future<NotificationTarget?> launchTarget() async {
    if (!_ready) return null;
    try {
      return NotificationTarget.fromPayload(await _gateway.launchPayload());
    } catch (e) {
      DebugLogger.error('Notifications', 'Launch details unreadable', e);
      return null;
    }
  }

  Future<bool> hasPermission() => _guard(_gateway.hasPermission, false);

  Future<bool> requestPermission() => _guard(_gateway.requestPermission, false);

  /// One id per badge, so a badge never shows twice.
  static int badgeId(BadgeStatus badge) =>
      100 + badge.track.index * 10 + badge.tier.index;

  /// Whether the notification was handed to the system.
  Future<bool> showBadge(BadgeStatus badge, AppLocalizations t) =>
      _guard(() async {
        await _gateway.show(
          id: badgeId(badge),
          channel: NotificationChannel.badges,
          channelName: t.notification_badges_title,
          title: t.badge_celebration_title,
          body: t.badge_celebration_line(
            badge.trackName(t),
            badge.tierName(t),
            badge.achievement(t),
          ),
          payload: NotificationTarget.badge.name,
        );
        return true;
      }, false);

  /// Replaces any summary already scheduled.
  Future<void> scheduleWeekly({
    required double km,
    required WeeklySummaryWindow window,
    required AppLocalizations t,
  }) => _guard(
    () => _gateway.schedule(
      id: weeklyId,
      channel: NotificationChannel.weekly,
      channelName: t.notification_weekly_title,
      at: window.deliveryAt,
      title: t.weekly_summary_notification_title,
      body: t.weekly_summary_notification_body(
        WalkFormat.distance(km, t.localeName),
      ),
      payload: NotificationTarget.weeklySummary.name,
    ),
    null,
  );

  Future<void> cancelWeekly() => _guard(() => _gateway.cancel(weeklyId), null);

  Future<void> cancelAll() => _guard(_gateway.cancelAll, null);

  Future<T> _guard<T>(Future<T> Function() action, T fallback) async {
    if (!_ready) return fallback;
    try {
      return await action();
    } catch (e) {
      DebugLogger.error('Notifications', 'Call failed', e);
      return fallback;
    }
  }
}
