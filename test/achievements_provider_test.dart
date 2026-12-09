import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/achievements_store.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

import 'achievements_support.dart';

final _created = <AchievementsProvider>[];

/// Providers are disposed after each test: they listen to a static notifier.
AchievementsProvider provider({
  Listenable? account,
  Future<void> Function(BadgeStatus badge, Object? userId)? onBadgeUnlocked,
}) {
  final created = AchievementsProvider(
    refreshToken: () async => false,
    account: account,
    onBadgeUnlocked: onBadgeUnlocked,
  );
  _created.add(created);
  return created;
}

void main() {
  tearDown(() {
    for (final p in _created) {
      p.dispose();
    }
    _created.clear();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': 'token',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
  });

  test('the first reading of an account celebrates nothing', () async {
    final p = provider();
    await withApi(api(), p.refresh);

    expect(p.result!.data!.balance, 145);
    expect(p.pending, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(AchievementsStore.seenBadges(prefs, 7), {
      'distance:bronze',
      'trails:bronze',
    });
  });

  test('a badge unlocked after the first reading is celebrated', () async {
    final p = provider();
    await withApi(api(), p.refresh);
    await withApi(
      api(
        achievements: withUnlocked(
          fixture('achievements_response'),
          'trails',
          'silver',
        ),
      ),
      p.refresh,
    );

    expect(p.pending.map((b) => b.key), ['trails:silver']);
  });

  group('notifying a badge', () {
    final unlocked = api(
      achievements: withUnlocked(
        fixture('achievements_response'),
        'trails',
        'silver',
      ),
    );

    test('reports each fresh badge with the account', () async {
      final told = <(String, Object?)>[];
      final p = provider(
        onBadgeUnlocked: (badge, userId) async => told.add((badge.key, userId)),
      );
      await withApi(api(), p.refresh);
      await withApi(unlocked, p.refresh);

      expect(told, [('trails:silver', 7)]);
    });

    test('reports nothing for the badges a first reading finds', () async {
      final told = <String>[];
      final p = provider(
        onBadgeUnlocked: (badge, _) async => told.add(badge.key),
      );
      await withApi(api(), p.refresh);

      expect(told, isEmpty);
    });

    test('reports nothing for a badge already seen', () async {
      final told = <String>[];
      final p = provider(
        onBadgeUnlocked: (badge, _) async => told.add(badge.key),
      );
      await withApi(api(), p.refresh);
      await withApi(unlocked, p.refresh);
      await p.acknowledge(p.pending.single, 7);
      told.clear();
      await withApi(unlocked, p.refresh);

      expect(told, isEmpty);
    });
  });

  test('a badge is queued once however often it is read', () async {
    final p = provider();
    final unlocked = api(
      achievements: withUnlocked(
        fixture('achievements_response'),
        'trails',
        'silver',
      ),
    );
    await withApi(api(), p.refresh);
    await withApi(unlocked, p.refresh);
    await withApi(unlocked, p.refresh);

    expect(p.pending, hasLength(1));
  });

  test('an acknowledged badge is never celebrated again', () async {
    final p = provider();
    final unlocked = api(
      achievements: withUnlocked(
        fixture('achievements_response'),
        'trails',
        'silver',
      ),
    );
    await withApi(api(), p.refresh);
    await withApi(unlocked, p.refresh);
    await p.acknowledge(p.pending.single, 7);
    await withApi(unlocked, p.refresh);

    expect(p.pending, isEmpty);
    final again = provider();
    await withApi(unlocked, again.refresh);
    expect(again.pending, isEmpty);
  });

  test('a badge not acknowledged is celebrated after a restart', () async {
    final first = provider();
    final unlocked = api(
      achievements: withUnlocked(
        fixture('achievements_response'),
        'trails',
        'silver',
      ),
    );
    await withApi(api(), first.refresh);
    await withApi(unlocked, first.refresh);

    final restarted = provider();
    await withApi(unlocked, restarted.refresh);

    expect(restarted.pending.map((b) => b.key), ['trails:silver']);
  });

  test(
    'a failed reading keeps what was shown and celebrates nothing',
    () async {
      final p = provider();
      await withApi(api(), p.refresh);
      await withApi(api(status: 500), p.refresh);

      expect(p.result!.status, AchievementsStatus.failed);
      expect(p.result!.data!.balance, 145);
      expect(p.pending, isEmpty);
    },
  );

  test('offline readings do not celebrate from the saved copy', () async {
    final p = provider();
    await withApi(api(), p.refresh);
    connect(false);
    await p.refresh();

    expect(p.result!.status, AchievementsStatus.offline);
    expect(p.pending, isEmpty);
  });

  test('another account gets its own first reading', () async {
    final p = provider();
    await withApi(api(), p.refresh);
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 8}',
      'auth_token': 'token',
    });
    await withApi(
      api(
        achievements: withUnlocked(
          fixture('achievements_response'),
          'trails',
          'silver',
        ),
      ),
      p.refresh,
    );

    expect(p.pending, isEmpty);
  });

  test('signing out drops what was shown', () async {
    final account = ValueNotifier<int>(0);
    final p = provider(account: account);
    await withApi(api(), p.refresh);
    SharedPreferences.setMockInitialValues({});

    account.value++;
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(p.result, isNull);
  });

  test(
    'signing in reads the badges, so a first unlock is celebrated',
    () async {
      SharedPreferences.setMockInitialValues({});
      final account = ValueNotifier<int>(0);
      final p = provider(account: account);
      final requests = <Object>[];

      await withApi(api(requests: requests.cast()), () async {
        SharedPreferences.setMockInitialValues({
          'user': '{"id": 7}',
          'auth_token': 'token',
        });
        account.value++;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      final prefs = await SharedPreferences.getInstance();
      expect(AchievementsStore.seenBadges(prefs, 7), {
        'distance:bronze',
        'trails:bronze',
      });
      expect(p.pending, isEmpty);

      await withApi(
        api(
          achievements: withUnlocked(
            fixture('achievements_response'),
            'trails',
            'silver',
          ),
        ),
        p.refresh,
      );
      expect(p.pending.map((b) => b.key), ['trails:silver']);
    },
  );

  group('acknowledge', () {
    Future<AchievementsProvider> withPending(ValueNotifier<int> account) async {
      final p = provider(account: account);
      await withApi(api(), p.refresh);
      await withApi(
        api(
          achievements: withUnlocked(
            fixture('achievements_response'),
            'trails',
            'silver',
          ),
        ),
        p.refresh,
      );
      return p;
    }

    test('writes nothing for another account after a sign-out', () async {
      final account = ValueNotifier<int>(0);
      final p = await withPending(account);
      final badge = p.pending.single;
      SharedPreferences.setMockInitialValues({});
      account.value++;
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await p.acknowledge(badge, 7);

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().where((k) => k.startsWith('seen_badges')),
        isEmpty,
      );
    });

    test('writes nothing for the next account after a switch', () async {
      final account = ValueNotifier<int>(0);
      final p = await withPending(account);
      final badge = p.pending.single;
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 8}',
        'auth_token': 'token',
      });
      account.value++;
      await withApi(
        api(),
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      final prefs = await SharedPreferences.getInstance();
      final seenBefore = AchievementsStore.seenBadges(prefs, 8);

      await p.acknowledge(badge, 7);

      expect(AchievementsStore.seenBadges(prefs, 8), seenBefore);
      expect(prefs.containsKey('seen_badges_null'), isFalse);
    });

    test('never writes for no account', () async {
      final p = await withPending(ValueNotifier<int>(0));

      await p.acknowledge(p.pending.single, null);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('seen_badges_null'), isFalse);
      expect(p.pending, hasLength(1));
    });

    test('a reading racing it does not celebrate the badge again', () async {
      final p = await withPending(ValueNotifier<int>(0));
      final unlocked = api(
        achievements: withUnlocked(
          fixture('achievements_response'),
          'trails',
          'silver',
        ),
      );

      await withApi(unlocked, () async {
        final ack = p.acknowledge(p.pending.single, 7);
        final read = p.refresh();
        await Future.wait([ack, read]);
      });

      expect(p.pending, isEmpty);
    });
  });

  test('a walk the API confirmed makes it read again', () async {
    final p = provider();
    final requests = <Object>[];
    await withApi(api(requests: requests.cast()), () async {
      WalkStore.saves.value++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    expect(requests, isNotEmpty);
    expect(p.result?.data?.balance, 145);
  });

  test('is not read after it is disposed of', () async {
    final p = AchievementsProvider(refreshToken: () async => false);
    p.dispose();
    final requests = <Object>[];
    await withApi(api(requests: requests.cast()), () async {
      WalkStore.saves.value++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    expect(requests, isEmpty);
  });
}
