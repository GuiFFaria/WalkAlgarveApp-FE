import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// Location settings that keep a walk tracked with the phone locked.
///
/// Android runs the stream in a foreground service (hence the notification);
/// iOS relies on the `location` background mode. Other platforms have no
/// background tracking and get the defaults. Pass [background] false for the
/// plain settings, used when background tracking is refused.
LocationSettings trackingSettings({
  required TargetPlatform platform,
  required AppLocalizations translations,
  bool isWeb = kIsWeb,
  bool background = true,
}) {
  if (!background || isWeb) return const LocationSettings();

  return switch (platform) {
    TargetPlatform.android => AndroidSettings(
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: translations.tracking_notification_title,
        notificationText: translations.tracking_notification_text,
        notificationChannelName: translations.tracking_notification_channel,
        enableWakeLock: true,
        setOngoing: true,
      ),
    ),
    TargetPlatform.iOS => AppleSettings(
      allowBackgroundLocationUpdates: true,
      showBackgroundLocationIndicator: true,
      pauseLocationUpdatesAutomatically: false,
    ),
    _ => const LocationSettings(),
  };
}
