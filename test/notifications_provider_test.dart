import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/context/notifications_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

import 'notifications_support.dart';

class Account extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// Wednesday 14 January 2026, so the summary goes out on Monday the 19th and
/// covers the 12th to the 18th.
final wednesday = DateTime.utc(2026, 1, 14, 12);

BadgeStatus gold = BadgeStatus(
  track: BadgeTrack.distance,
  tier: BadgeTier.gold,
  goal: 100,
  progress: 100,
  unlockedAt: DateTime.utc(2026, 1, 14),
);

BadgeStatus bronze = BadgeStatus(
  track: BadgeTrack.trails,
  tier: BadgeTier.bronze,
  goal: 1,
  progress: 1,
  unlockedAt: DateTime.utc(2026, 1, 14),
);

Map<String, Object?> walkAt(String endedAt, double km) => {
  'client_uuid': endedAt,
  'distance_actual_km': km,
  'duration_actual_min': 30,
  'ended_at': endedAt,
};

Future<void> saveHistory(
  List<Map<String, Object?>> walks, {
  Object user = 7,
}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    'cached_walk_history',
    jsonEncode({'user_id': user, 'walks': walks}),
  );
}

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeGateway gateway;
  late NotificationsService service;
  late Account account;
  late LocaleProvider locale;
  late bool foreground;
  late NotificationsProvider provider;

  setUpAll(tz_data.initializeTimeZones);
  setUp(() => dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api'));

  Future<NotificationsProvider> start([
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues({'user': '{"id": 7}', ...saved});
    gateway = FakeGateway();
    service = await startedService(gateway);
    account = Account();
    locale = LocaleProvider()..setLocale(const Locale('en'));
    foreground = false;
    provider = notificationsProvider(
      service,
      locale: locale,
      account: account,
      now: () => wednesday,
      inForeground: () => foreground,
    );
    addTearDown(provider.dispose);
    await settle();
    return provider;
  }

  Shown? summary() => gateway.scheduled[NotificationsService.weeklyId];

  group('choices', () {
    test('both start off and nothing is asked or scheduled', () async {
      await start();

      expect(provider.badgesEnabled, isFalse);
      expect(provider.weeklyEnabled, isFalse);
      expect(provider.blocked, isFalse);
      expect(gateway.requests, 0);
      expect(summary(), isNull);
    });

    test(
      'turning one on asks for the permission and keeps the answer',
      () async {
        await start();
        gateway.granted = false;

        await provider.setBadges(true);

        expect(gateway.requests, 1);
        expect(provider.badgesEnabled, isTrue);
        expect(provider.blocked, isFalse);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('notify_badges_7'), isTrue);
        expect(prefs.getBool('notify_weekly_7'), isNull);
      },
    );

    test('does not ask again when the permission is already given', () async {
      await start();

      await provider.setWeekly(true);
      await provider.setBadges(true);

      expect(gateway.requests, 0);
      expect(provider.weeklyEnabled && provider.badgesEnabled, isTrue);
    });

    test('a refusal keeps the choice off and offers the settings', () async {
      await start();
      gateway
        ..granted = false
        ..grantsOnRequest = false;

      await provider.setBadges(true);

      expect(provider.badgesEnabled, isFalse);
      expect(provider.blocked, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('notify_badges_7'), isNull);
    });

    test('turning one off needs no permission', () async {
      await start({'notify_badges_7': true});
      gateway.granted = false;

      await provider.setBadges(false);

      expect(provider.badgesEnabled, isFalse);
      expect(gateway.requests, 0);
    });

    test('are kept for the account that made them', () async {
      await start({'notify_badges_7': true, 'notify_weekly_8': true});

      expect(provider.badgesEnabled, isTrue);
      expect(provider.weeklyEnabled, isFalse);
    });

    test('do nothing while no one is signed in', () async {
      await start();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
      account.changed();
      await settle();

      await provider.setBadges(true);

      expect(provider.badgesEnabled, isFalse);
      expect(gateway.requests, 0);
    });
  });

  group('permission', () {
    test(
      'taken away in the settings turns the choices off on resume',
      () async {
        await start({'notify_badges_7': true, 'notify_weekly_7': true});
        gateway.granted = false;

        await provider.recheckPermission();

        expect(provider.badgesEnabled, isFalse);
        expect(provider.weeklyEnabled, isFalse);
        expect(provider.blocked, isTrue);
        expect(summary(), isNull);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('notify_badges_7'), isFalse);
      },
    );

    test('given in the settings clears the link on resume', () async {
      await start();
      gateway
        ..granted = false
        ..grantsOnRequest = false;
      await provider.setBadges(true);
      expect(provider.blocked, isTrue);

      gateway.granted = true;
      await provider.recheckPermission();

      expect(provider.blocked, isFalse);
      expect(provider.badgesEnabled, isFalse);
    });

    test('resuming the app checks it', () async {
      await start({'notify_badges_7': true});
      gateway.granted = false;

      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await settle();

      expect(provider.badgesEnabled, isFalse);
      expect(provider.blocked, isTrue);
    });
  });

  group('badge notification', () {
    test('is shown for a badge unlocked while the app is closed', () async {
      await start({'notify_badges_7': true});

      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown, hasLength(1));
      expect(gateway.shown.single.id, NotificationsService.badgeId(gold));
    });

    test('is written in the language of the app', () async {
      await start({'notify_badges_7': true});
      locale.setLocale(const Locale('pt'));

      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown.single.title, 'Medalha desbloqueada');
    });

    test('is never shown twice for the same badge', () async {
      await start({'notify_badges_7': true});

      await provider.badgeUnlocked(gold, 7);
      await provider.badgeUnlocked(gold, 7);
      await provider.badgeUnlocked(bronze, 7);

      expect(gateway.shown.map((n) => n.id), [
        NotificationsService.badgeId(gold),
        NotificationsService.badgeId(bronze),
      ]);
    });

    test('is not repeated after the app restarts', () async {
      await start({'notify_badges_7': true});
      await provider.badgeUnlocked(gold, 7);
      final prefs = await SharedPreferences.getInstance();
      final saved = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
      await start(saved);
      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown, isEmpty);
    });

    test('is left to the celebration while the app is open', () async {
      await start({'notify_badges_7': true});
      foreground = true;

      await provider.badgeUnlocked(gold, 7);
      foreground = false;
      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown, isEmpty);
    });

    test('is not shown when the choice is off', () async {
      await start();

      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown, isEmpty);
    });

    test(
      'turning the choice on does not announce badges known before',
      () async {
        await start();
        await provider.badgeUnlocked(gold, 7);

        await provider.setBadges(true);
        await provider.badgeUnlocked(gold, 7);
        await provider.badgeUnlocked(bronze, 7);

        expect(gateway.shown.map((n) => n.id), [
          NotificationsService.badgeId(bronze),
        ]);
      },
    );

    test('is tried again at a later reading when the system refused', () async {
      await start({'notify_badges_7': true});
      gateway.showFails = true;
      await provider.badgeUnlocked(gold, 7);
      expect(gateway.shown, isEmpty);

      gateway.showFails = false;
      await provider.badgeUnlocked(gold, 7);
      await provider.badgeUnlocked(gold, 7);

      expect(gateway.shown, hasLength(1));
    });

    test('is shown once when two readings report it together', () async {
      await start({'notify_badges_7': true});

      await Future.wait([
        provider.badgeUnlocked(gold, 7),
        provider.badgeUnlocked(gold, 7),
      ]);

      expect(gateway.shown, hasLength(1));
    });

    test(
      'is not lost when the reading comes before the account is set',
      () async {
        SharedPreferences.setMockInitialValues({
          'user': '{"id": 7}',
          'notify_badges_7': true,
        });
        gateway = FakeGateway();
        service = await startedService(gateway);
        provider = notificationsProvider(service, account: Account());
        addTearDown(provider.dispose);

        await provider.badgeUnlocked(gold, 7);

        expect(gateway.shown, hasLength(1));
      },
    );

    test('is not shown for an account that is not the signed-in one', () async {
      await start({'notify_badges_7': true});

      await provider.badgeUnlocked(gold, 8);
      await provider.badgeUnlocked(gold, null);

      expect(gateway.shown, isEmpty);
    });
  });

  group('weekly summary', () {
    final lastWeek = [
      walkAt('2026-01-12T09:00:00Z', 4.5),
      walkAt('2026-01-18T20:00:00Z', 3),
    ];

    test('is scheduled for Monday 09:00 with last week\'s distance', () async {
      await start();
      await saveHistory([...lastWeek, walkAt('2026-01-05T10:00:00Z', 20)]);

      await provider.setWeekly(true);

      expect(summary()!.at, tz.TZDateTime(service.location, 2026, 1, 19, 9));
      expect(summary()!.body, contains('7.5 km'));
    });

    test('is not scheduled when the week has no completed walk', () async {
      await start();
      await saveHistory([walkAt('2026-01-05T10:00:00Z', 20)]);

      await provider.setWeekly(true);

      expect(provider.weeklyEnabled, isTrue);
      expect(summary(), isNull);
    });

    test('is not scheduled when the history was never read', () async {
      await start();

      await provider.setWeekly(true);

      expect(summary(), isNull);
    });

    test('is scheduled at launch for a user who turned it on', () async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        'notify_weekly_7': true,
        'cached_walk_history': jsonEncode({'user_id': 7, 'walks': lastWeek}),
      });
      gateway = FakeGateway();
      service = await startedService(gateway);
      provider = notificationsProvider(
        service,
        locale: LocaleProvider()..setLocale(const Locale('en')),
        account: Account(),
        now: () => wednesday,
      );
      addTearDown(provider.dispose);
      await settle();

      expect(summary()!.body, contains('7.5 km'));
    });

    test('turned on reads the history first when none was saved', () async {
      await start();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'token');

      await http.runWithClient(
        () => provider.setWeekly(true),
        () => MockClient(
          (_) async => http.Response(
            jsonEncode([
              {...walkAt('2026-01-12T09:00:00Z', 4.5), 'completed': true},
              {...walkAt('2026-01-13T09:00:00Z', 1), 'completed': false},
            ]),
            200,
          ),
        ),
      );

      expect(summary()!.body, contains('4.5 km'));
    });

    test('is scheduled in the zone the device is in now', () async {
      var zone = 'Europe/Lisbon';
      await start();
      service = await startedService(gateway, timezoneName: () async => zone);
      provider = notificationsProvider(
        service,
        locale: locale,
        account: account,
        now: () => wednesday,
      );
      addTearDown(provider.dispose);
      await settle();
      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);
      await provider.setWeekly(true);
      expect(summary()!.at!.toUtc(), DateTime.utc(2026, 1, 19, 9));

      zone = 'Asia/Tokyo';
      WalkStore.saves.value++;
      await settle();

      expect(summary()!.at!.toUtc(), DateTime.utc(2026, 1, 19));
    });

    test('is not scheduled when the zone cannot be read', () async {
      await start();
      service = await startedService(
        gateway,
        timezoneName: () async => throw StateError('no zone'),
      );
      provider = notificationsProvider(
        service,
        locale: locale,
        account: account,
        now: () => wednesday,
      );
      addTearDown(provider.dispose);
      await settle();
      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);

      await provider.setWeekly(true);

      expect(summary(), isNull);
    });

    test('follows a walk that is saved', () async {
      await start();
      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);
      await provider.setWeekly(true);
      expect(summary()!.body, contains('4.5 km'));

      await saveHistory(lastWeek);
      WalkStore.saves.value++;
      await settle();

      expect(summary()!.body, contains('7.5 km'));
    });

    test('is written again when the language changes', () async {
      await start();
      await saveHistory(lastWeek);
      await provider.setWeekly(true);

      locale.setLocale(const Locale('pt'));
      await settle();

      expect(summary()!.body, contains('7,5 km'));
    });

    test('is cancelled when turned off', () async {
      await start();
      await saveHistory(lastWeek);
      await provider.setWeekly(true);

      await provider.setWeekly(false);

      expect(summary(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('notify_weekly_7'), isFalse);
    });

    test('is not scheduled by a walk saved while it is off', () async {
      await start();
      await saveHistory(lastWeek);

      WalkStore.saves.value++;
      await settle();

      expect(summary(), isNull);
    });

    test('is scheduled again on resume', () async {
      await start({'notify_weekly_7': true});
      await saveHistory(lastWeek);
      expect(summary(), isNull);

      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await settle();

      expect(summary()!.body, contains('7.5 km'));
    });
  });

  group('sign-out', () {
    test('cancels everything scheduled and clears the choices shown', () async {
      await start({'notify_weekly_7': true, 'notify_badges_7': true});
      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);
      await provider.setWeekly(true);
      expect(summary(), isNotNull);

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
      account.changed();
      await settle();

      expect(summary(), isNull);
      expect(gateway.cancelAllCalls, 1);
      expect(provider.weeklyEnabled, isFalse);
      expect(provider.badgesEnabled, isFalse);
    });

    test('by AuthProvider.logout cancels the summary', () async {
      await start({'notify_weekly_7': true});
      final auth = AuthProvider();
      await auth.setToken('access', refreshToken: 'refresh');
      final signedIn = notificationsProvider(
        service,
        locale: locale,
        account: auth,
        now: () => wednesday,
      );
      addTearDown(signedIn.dispose);
      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);
      await settle();
      WalkStore.saves.value++;
      await settle();
      expect(summary(), isNotNull);

      await auth.logout();
      await settle();

      expect(summary(), isNull);
      expect(signedIn.weeklyEnabled, isFalse);
    });

    test('schedules nothing for walks saved after it', () async {
      await start({'notify_weekly_7': true});
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
      account.changed();
      await settle();

      await saveHistory([walkAt('2026-01-12T09:00:00Z', 4.5)]);
      WalkStore.saves.value++;
      await settle();

      expect(summary(), isNull);
    });

    test('a different account starts from its own choices', () async {
      await start({'notify_weekly_7': true, 'notify_badges_8': true});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user', '{"id": 8}');
      account.changed();
      await settle();

      expect(gateway.cancelAllCalls, 1);
      expect(provider.weeklyEnabled, isFalse);
      expect(provider.badgesEnabled, isTrue);
    });

    test('two changes at once act on the account once', () async {
      await start({'notify_badges_7': true});
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');

      account
        ..changed()
        ..changed();
      await settle();

      expect(gateway.cancelAllCalls, 1);
      expect(provider.badgesEnabled, isFalse);
    });

    test('the same account signing back in gets its choices back', () async {
      await start({'notify_badges_7': true});
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
      account.changed();
      await settle();
      await prefs.setString('user', '{"id": 7}');
      account.changed();
      await settle();

      expect(provider.badgesEnabled, isTrue);
    });
  });
}
