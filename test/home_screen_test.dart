import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/tab_bar/app_tab_bar_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/favorites/favorites_screen.dart';
import 'package:walk_algarve_app/views/screens/home/home_screen.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/settings/settings_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'connectivity_events.dart';
import 'fake_reviews_api.dart';
import 'notifications_support.dart';

final pt = lookupAppLocalizations(const Locale('pt'));
final en = lookupAppLocalizations(const Locale('en'));

Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

int selectedTab(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

Future<void> openApp(WidgetTester tester, {ThemeData? theme}) async {
  final notificationService = await startedService(FakeGateway());
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ChangeNotifierProvider(
        create: (context) => notificationsProvider(
          notificationService,
          locale: context.read<LocaleProvider>(),
        ),
      ),
    ],
    child: Consumer<LocaleProvider>(
      builder: (_, locale, __) => MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: locale.locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HomeScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// A walk finished offline, still on the phone.
const waitingWalk = '[{"user_id": 7, "trail": 6, "client_uuid": "walk-1"}]';

void main() {
  late void Function(List<String>) connection;

  setUp(() {
    connection = mockConnectivityEvents();
    SharedPreferences.setMockInitialValues({
      'user': '{"username": "hiker", "email": "hiker@example.com"}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['none'],
        );
  });

  testWidgets('opens on Explore with four tabs and no side menu',
      (tester) async {
    await openApp(tester);

    for (final label in [pt.explore, pt.favorites, pt.history, pt.profile]) {
      expect(tab(label), findsOneWidget);
    }
    expect(selectedTab(tester), 0);
    expect(find.text(pt.no_zones_available), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('each tab shows its screen and is highlighted', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7, "username": "hiker", "email": "hiker@example.com"}',
    });
    await openApp(tester);

    await tester.tap(tab(pt.favorites));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 1);
    expect(find.byType(FavoritesScreen), findsOneWidget);
    expect(find.text(pt.favorites_offline_empty), findsOneWidget);

    await tester.tap(tab(pt.history));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 2);
    expect(find.byType(TrailHistoryScreen), findsOneWidget);
    expect(find.text(pt.trail_history_offline_empty), findsOneWidget);
    expect(find.text(pt.favorites_offline_empty), findsNothing);

    await tester.tap(tab(pt.profile));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 3);
    expect(find.text('hiker@example.com'), findsOneWidget);
    expect(find.text(pt.trail_history_offline_empty), findsNothing);
  });

  testWidgets('the language switch translates the tabs', (tester) async {
    await openApp(tester);

    await tester.tap(find.text(' / '));
    await tester.pumpAndSettle();

    expect(tab(en.explore), findsOneWidget);
    expect(tab(pt.explore), findsNothing);
  });

  testWidgets('Settings opens from Profile, above the tab bar',
      (tester) async {
    await openApp(tester);
    await tester.tap(tab(pt.profile));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(pt.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pt.settings));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(AppTabBarWidget), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(selectedTab(tester), 3);
  });

  testWidgets('logging out leaves the tabs and logging in returns to them',
      (tester) async {
    await http.runWithClient(() async {
      await openApp(tester);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_trails_zone_3', '[]');
      await tester.tap(tab(pt.profile));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(pt.logout));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pt.logout));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(AppTabBarWidget), findsNothing);
      expect(prefs.containsKey('cached_trails_zone_3'), isFalse);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'hiker@example.com');
      await tester.enterText(fields.at(1), 'testpass123');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(selectedTab(tester), 0);
    },
        () => MockClient((_) async => http.Response(
              '{"access": "token", "refresh": "refresh", "user": {}}',
              200,
            )));
  });

  testWidgets('no way back to login after registering and logging in',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['wifi'],
        );

    Future<void> submit(List<String> values) async {
      final fields = find.byType(TextField);
      for (var i = 0; i < values.length; i++) {
        await tester.enterText(fields.at(i), values[i]);
      }
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await openApp(tester);
      await tester.tap(tab(pt.profile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(pt.logout));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pt.logout));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(pt.register));
      await tester.tap(find.text(pt.register));
      await tester.pumpAndSettle();
      await submit(
          ['hiker', 'hiker@example.com', 'testpass123', 'testpass123']);
      await submit(['hiker@example.com', 'testpass123']);

      expect(selectedTab(tester), 0);
      expect(find.byType(BackButton), findsNothing);
    },
        () => MockClient((_) async => http.Response(
              '{"access": "token", "refresh": "refresh", "user": {}}',
              200,
            )));
  });

  final moments = <String, Future<void> Function(WidgetTester)>{
    'the app opens': (_) async {},
    'the connection returns': (_) async => connection(['wifi']),
    'the app is resumed': (tester) async {
      tester.binding
          .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding
          .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  };
  moments.forEach((moment, happen) {
    testWidgets('a walk waiting on the phone is sent when $moment',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        'pending_walks': waitingWalk,
      });
      var online = moment == 'the app opens';
      final sent = <String>[];

      await http.runWithClient(() async {
        await openApp(tester);
        online = true;
        await happen(tester);
        await tester.pump();
        // Parts of an HTTP reply complete outside the test's fake clock.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
      }, () => MockClient((request) async {
            if (!request.url.path.endsWith('/history/') ||
                request.method != 'POST') {
              return http.Response('[]', 200);
            }
            if (!online) throw http.ClientException('offline');
            sent.add(request.body);
            return http.Response('{"id": 31, "client_uuid": "walk-1"}', 201);
          }));

      expect(sent, hasLength(1));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pending_walks'), '[]');
    });
  });

  testWidgets('a review waiting on the phone is sent on a new connection',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'pending_reviews':
          '[{"user_id": 7, "trail": 6, "rating": 4, "comment": ""}]',
    });
    var online = false;
    final api = FakeReviewsApi();

    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await openApp(tester);
      await settle();
      online = true;
      connection(['wifi']);
      await settle();
      connection(['wifi']);
      await settle();
    }, () => MockClient((request) async {
          if (!request.url.path.endsWith('/reviews/')) {
            return http.Response('[]', 200);
          }
          if (!online) throw http.ClientException('offline');
          return api.handle(request);
        }));

    expect(api.posted, hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pending_reviews'), '[]');
  });

  testWidgets('opening Profile reads the walk totals again', (tester) async {
    SharedPreferences.setMockInitialValues({'user': '{"id": 7}'});
    var minutes = 10;

    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await openApp(tester);
      await settle();
      minutes = 45;
      await tester.tap(tab(pt.profile));
      await settle();
    }, () => MockClient((request) async {
          if (!request.url.path.endsWith('/history/')) {
            return http.Response('[]', 200);
          }
          return http.Response(
            '[{"completed": true, "duration_actual_min": $minutes}]',
            200,
          );
        }));

    expect(find.text('45 min'), findsOneWidget);
  });

  testWidgets('every tab fits a small screen with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await openApp(tester);

    for (final label in [pt.favorites, pt.history, pt.profile, pt.explore]) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('the tab bar follows the $name theme', (tester) async {
      await openApp(tester, theme: theme);

      Color labelColor(String label) => tester
          .widget<RichText>(find.descendant(
            of: tab(label),
            matching: find.byType(RichText),
          ))
          .text
          .style!
          .color!;

      final surface = tester.widget<Material>(find
          .ancestor(
            of: find.byType(NavigationBar),
            matching: find.byType(Material),
          )
          .first);

      expect(surface.color, theme.colorScheme.surface);
      expect(labelColor(pt.explore), theme.colorScheme.primary);
      expect(labelColor(pt.history), theme.colorScheme.onSurfaceVariant);
    });
  }
}
