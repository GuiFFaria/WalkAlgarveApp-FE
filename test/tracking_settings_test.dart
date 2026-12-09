import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/tracking_settings.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  test('android tracks from a foreground service with a notification', () {
    final settings = trackingSettings(
      platform: TargetPlatform.android,
      translations: en,
    );

    expect(settings, isA<AndroidSettings>());
    final notification =
        (settings as AndroidSettings).foregroundNotificationConfig!;
    expect(notification.notificationTitle, en.tracking_notification_title);
    expect(notification.notificationText, en.tracking_notification_text);
    expect(notification.enableWakeLock, isTrue);
    expect(notification.setOngoing, isTrue);
  });

  test('the notification follows the language of the app', () {
    final settings = trackingSettings(
      platform: TargetPlatform.android,
      translations: pt,
    ) as AndroidSettings;

    expect(
      settings.foregroundNotificationConfig!.notificationTitle,
      pt.tracking_notification_title,
    );
    expect(
      pt.tracking_notification_title,
      isNot(en.tracking_notification_title),
    );
  });

  test('ios keeps updating in the background and shows the indicator', () {
    final settings = trackingSettings(
      platform: TargetPlatform.iOS,
      translations: en,
    ) as AppleSettings;

    expect(settings.allowBackgroundLocationUpdates, isTrue);
    expect(settings.showBackgroundLocationIndicator, isTrue);
    expect(settings.pauseLocationUpdatesAutomatically, isFalse);
  });

  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.fuchsia,
  ]) {
    test('$platform gets the default settings', () {
      final settings = trackingSettings(platform: platform, translations: en);

      expect(settings, isNot(isA<AndroidSettings>()));
      expect(settings, isNot(isA<AppleSettings>()));
    });
  }

  test('the web gets the default settings whatever the platform', () {
    final settings = trackingSettings(
      platform: TargetPlatform.android,
      translations: en,
      isWeb: true,
    );

    expect(settings, isNot(isA<AndroidSettings>()));
  });

  test('without background tracking no service or indicator is asked for', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      final settings = trackingSettings(
        platform: platform,
        translations: en,
        background: false,
      );

      expect(settings, isNot(isA<AndroidSettings>()));
      expect(settings, isNot(isA<AppleSettings>()));
    }
  });

  test('the notification texts are the expected ones in each language', () {
    expect(en.tracking_notification_title, 'Walk Algarve is tracking your walk');
    expect(en.tracking_notification_text, 'Tap to return to the map');
    expect(pt.tracking_notification_title, 'O Walk Algarve está a registar o seu percurso');
    expect(pt.tracking_notification_text, 'Toque para voltar ao mapa');
  });
}
