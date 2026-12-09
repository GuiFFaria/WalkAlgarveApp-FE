import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/tracking_notification_permission.dart';

const channel = MethodChannel('flutter.baseflow.com/permissions/methods');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final asked = <MethodCall>[];

  void answer(Object? Function(MethodCall) reply) {
    asked.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          asked.add(call);
          return reply(call);
        });
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('android asks for the notification permission', () async {
    // 15 is the notification permission of the plugin; 1 is granted.
    answer((call) => call.method == 'requestPermissions' ? {15: 1} : 1);

    await askToShowTrackingNotification(platform: TargetPlatform.android);

    expect(asked.map((c) => c.method), contains('requestPermissions'));
  });

  for (final platform in [
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    test('$platform is not asked', () async {
      answer((_) => 1);

      await askToShowTrackingNotification(platform: platform);

      expect(asked, isEmpty);
    });
  }

  test('the web is not asked', () async {
    answer((_) => 1);

    await askToShowTrackingNotification(
      platform: TargetPlatform.android,
      isWeb: true,
    );

    expect(asked, isEmpty);
  });

  test('a denial is not an error', () async {
    answer((call) => call.method == 'requestPermissions' ? {15: 0} : 0);

    await expectLater(
      askToShowTrackingNotification(platform: TargetPlatform.android),
      completes,
    );
  });

  test('a failing request is swallowed', () async {
    answer((_) => throw PlatformException(code: 'boom'));

    await expectLater(
      askToShowTrackingNotification(platform: TargetPlatform.android),
      completes,
    );
  });
}
