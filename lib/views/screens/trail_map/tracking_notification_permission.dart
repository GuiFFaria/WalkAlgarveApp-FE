import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

/// Asks to show the notification of the Android foreground service.
///
/// Only Android has that notification; before Android 13 the plugin grants it
/// without a prompt. The answer never matters: tracking runs without it.
Future<void> askToShowTrackingNotification({
  TargetPlatform? platform,
  bool isWeb = kIsWeb,
}) async {
  if (isWeb || (platform ?? defaultTargetPlatform) != TargetPlatform.android) {
    return;
  }
  try {
    await Permission.notification.request();
  } catch (e) {
    DebugLogger.error("TrailMap", "Notification permission", e);
  }
}
