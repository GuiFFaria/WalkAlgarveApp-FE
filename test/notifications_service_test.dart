import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/local_notifications_gateway.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/helpers/weekly_summary.dart';

import 'notifications_support.dart';

BadgeStatus badge(BadgeTrack track, BadgeTier tier, {int goal = 50}) =>
    BadgeStatus(
      track: track,
      tier: tier,
      goal: goal,
      progress: goal.toDouble(),
      unlockedAt: DateTime.utc(2026, 1, 1),
    );

const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

void main() {
  late FakeGateway gateway;
  late NotificationsService service;

  setUp(() async {
    gateway = FakeGateway();
    service = await startedService(gateway);
  });

  AppLocalizations strings(String code) => lookupAppLocalizations(Locale(code));

  group('badge notification', () {
    for (final code in ['en', 'pt']) {
      test('says what the celebration says in $code', () async {
        final t = strings(code);
        final gold = badge(BadgeTrack.distance, BadgeTier.gold, goal: 100);

        await service.showBadge(gold, t);

        final shown = gateway.shown.single;
        expect(shown.title, t.badge_celebration_title);
        expect(
          shown.body,
          t.badge_celebration_line(
            t.badge_track_distance,
            t.badge_tier_gold,
            t.badge_achievement_distance(100),
          ),
        );
        expect(shown.channel, NotificationChannel.badges);
        expect(shown.payload, 'badge');
      });
    }

    test('says whether the system took it', () async {
      final t = strings('en');
      final tier = badge(BadgeTrack.trails, BadgeTier.bronze);

      expect(await service.showBadge(tier, t), isTrue);
      gateway.showFails = true;
      expect(await service.showBadge(tier, t), isFalse);
    });

    test('gives each badge its own id and the same one every time', () {
      final ids = {
        for (final track in BadgeTrack.values)
          for (final tier in BadgeTier.values)
            NotificationsService.badgeId(badge(track, tier)),
      };

      expect(ids, hasLength(9));
      expect(ids, isNot(contains(NotificationsService.weeklyId)));
      expect(
        NotificationsService.badgeId(
          badge(BadgeTrack.trails, BadgeTier.silver),
        ),
        NotificationsService.badgeId(
          badge(BadgeTrack.trails, BadgeTier.silver),
        ),
      );
    });
  });

  group('weekly summary', () {
    late WeeklySummaryWindow window;

    setUpAll(() {
      window = WeeklySummaryWindow.after(
        DateTime.utc(2026, 1, 14, 12),
        tz.getLocation('Europe/Lisbon'),
      );
    });

    test('is scheduled at the delivery time with the distance', () async {
      await service.scheduleWeekly(km: 12.34, window: window, t: strings('en'));

      final scheduled = gateway.scheduled[NotificationsService.weeklyId]!;
      expect(scheduled.at, window.deliveryAt);
      expect(scheduled.title, strings('en').weekly_summary_notification_title);
      expect(scheduled.body, contains('12.3 km'));
      expect(scheduled.payload, 'weeklySummary');
      expect(scheduled.channel, NotificationChannel.weekly);
    });

    test('is written in the language asked for', () async {
      await service.scheduleWeekly(km: 12.34, window: window, t: strings('pt'));

      final scheduled = gateway.scheduled[NotificationsService.weeklyId]!;
      expect(scheduled.body, contains('12,3 km'));
      expect(scheduled.body, contains('Caminhou'));
    });

    test('replaces the one already scheduled', () async {
      await service.scheduleWeekly(km: 5, window: window, t: strings('en'));
      await service.scheduleWeekly(km: 8, window: window, t: strings('en'));

      expect(gateway.scheduled, hasLength(1));
      expect(gateway.scheduled.values.single.body, contains('8.0 km'));
    });

    test('is cancelled on its own', () async {
      await service.scheduleWeekly(km: 5, window: window, t: strings('en'));
      await service.cancelWeekly();

      expect(gateway.scheduled, isEmpty);
    });

    test('is cancelled with everything else', () async {
      await service.scheduleWeekly(km: 5, window: window, t: strings('en'));
      await service.cancelAll();

      expect(gateway.scheduled, isEmpty);
      expect(gateway.cancelAllCalls, 1);
    });
  });

  group('taps', () {
    test('a tap while the app runs reaches the listeners', () async {
      final targets = <NotificationTarget>[];
      final sub = service.taps.listen(targets.add);

      gateway.onTap!('badge');
      gateway.onTap!('weeklySummary');
      await Future<void>.delayed(Duration.zero);

      expect(targets, [
        NotificationTarget.badge,
        NotificationTarget.weeklySummary,
      ]);
      await sub.cancel();
    });

    test('a payload nobody knows is ignored', () async {
      final targets = <NotificationTarget>[];
      final sub = service.taps.listen(targets.add);

      gateway.onTap!('something else');
      gateway.onTap!(null);
      await Future<void>.delayed(Duration.zero);

      expect(targets, isEmpty);
      await sub.cancel();
    });

    test('the notification that launched the app is found', () async {
      gateway.launch = 'weeklySummary';

      expect(await service.launchTarget(), NotificationTarget.weeklySummary);
    });

    test('a normal launch has no target', () async {
      expect(await service.launchTarget(), isNull);
    });
  });

  group('when the plugin is unavailable', () {
    test('init does not throw and nothing is shown or scheduled', () async {
      final broken = FakeGateway()..failing = true;
      final unavailable = await startedService(broken);

      await unavailable.showBadge(
        badge(BadgeTrack.trails, BadgeTier.bronze),
        strings('en'),
      );
      await unavailable.cancelAll();

      expect(broken.shown, isEmpty);
      expect(broken.cancelAllCalls, 0);
      expect(await unavailable.launchTarget(), isNull);
      expect(await unavailable.hasPermission(), isFalse);
    });

    test('an unknown time zone does not fail init', () async {
      final unknown = await startedService(FakeGateway(), zone: 'Mars/Base');

      expect(await unknown.currentLocation(), isNull);
      expect(await unknown.hasPermission(), isTrue);
    });
  });

  group('time zone', () {
    test('is read again each time it is asked for', () async {
      var zone = 'Europe/Lisbon';
      final travelling = await startedService(
        FakeGateway(),
        timezoneName: () async => zone,
      );
      expect((await travelling.currentLocation())!.name, 'Europe/Lisbon');

      zone = 'Asia/Tokyo';

      expect((await travelling.currentLocation())!.name, 'Asia/Tokyo');
      expect(travelling.location.name, 'Asia/Tokyo');
    });

    test('is null when the device cannot tell it', () async {
      final unreadable = await startedService(
        FakeGateway(),
        timezoneName: () async => throw StateError('no zone'),
      );

      expect(await unreadable.currentLocation(), isNull);
    });
  });

  group('permission through permission_handler', () {
    late List<String> calls;

    void answer(WidgetTester tester, {required int check, int? request}) {
      calls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        permissions,
        (call) async {
          calls.add(call.method);
          return switch (call.method) {
            'checkPermissionStatus' => check,
            'requestPermissions' => {17: request ?? check},
            _ => null,
          };
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          permissions,
          null,
        ),
      );
    }

    final real = LocalNotificationsGateway();

    // PermissionStatus: denied 0, granted 1, limited 3, permanentlyDenied 4,
    // provisional 5.
    for (final (name, status, granted) in [
      ('granted', 1, true),
      ('provisional', 5, true),
      ('denied', 0, false),
      ('permanently denied', 4, false),
    ]) {
      testWidgets('reads $name as $granted', (tester) async {
        answer(tester, check: status);

        expect(await real.hasPermission(), granted);
        expect(calls, ['checkPermissionStatus']);
      });
    }

    testWidgets('asks the system and reports the answer', (tester) async {
      answer(tester, check: 0, request: 1);

      expect(await real.requestPermission(), isTrue);
      expect(calls, ['requestPermissions']);
    });

    testWidgets('reports a refusal', (tester) async {
      answer(tester, check: 0, request: 4);

      expect(await real.requestPermission(), isFalse);
    });
  });
}
