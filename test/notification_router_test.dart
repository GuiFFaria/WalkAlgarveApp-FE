import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/notification_router.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/screens/achievements/achievements_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';

import 'achievements_support.dart';
import 'notifications_support.dart';

void main() {
  late FakeGateway gateway;
  late NotificationsService service;
  late AuthProvider auth;
  late NotificationRouter router;
  final navigator = GlobalKey<NavigatorState>();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(false);
    gateway = FakeGateway();
    service = await startedService(gateway);
    auth = AuthProvider();
  });

  Future<void> open(WidgetTester tester, {bool signedIn = true}) async {
    if (signedIn) await auth.setToken('access', refreshToken: 'refresh');
    router = NotificationRouter(
      service: service,
      auth: auth,
      navigatorKey: navigator,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(
            create: (_) =>
                AchievementsProvider(refreshToken: () async => false),
          ),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [router],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Text('home')),
        ),
      ),
    );
    await router.start();
    await tester.pumpAndSettle();
  }

  /// What the splash screen does once it knows who is signed in.
  Future<void> leaveSplash(WidgetTester tester) async {
    navigator.currentState!.pushReplacement(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('tabs'))),
    );
    await tester.pumpAndSettle();
  }

  group('a tap while the app runs', () {
    testWidgets('on a badge opens the achievements', (tester) async {
      await open(tester);
      await leaveSplash(tester);

      gateway.onTap!('badge');
      await tester.pumpAndSettle();

      expect(find.byType(AchievementsScreen), findsOneWidget);
      expect(find.byType(TrailHistoryScreen), findsNothing);
    });

    testWidgets('on the weekly summary opens the trail history', (
      tester,
    ) async {
      await open(tester);
      await leaveSplash(tester);

      gateway.onTap!('weeklySummary');
      await tester.pumpAndSettle();

      expect(find.byType(TrailHistoryScreen), findsOneWidget);
      expect(find.byType(AchievementsScreen), findsNothing);
    });

    testWidgets('with no one signed in does nothing', (tester) async {
      await open(tester, signedIn: false);
      await leaveSplash(tester);

      gateway.onTap!('badge');
      await tester.pumpAndSettle();

      expect(find.byType(AchievementsScreen), findsNothing);
      expect(find.text('tabs'), findsOneWidget);
    });

    testWidgets('back returns to where the user was', (tester) async {
      await open(tester);
      await leaveSplash(tester);
      gateway.onTap!('badge');
      await tester.pumpAndSettle();

      navigator.currentState!.pop();
      await tester.pumpAndSettle();

      expect(find.text('tabs'), findsOneWidget);
    });
  });

  group('a tap that launched the app', () {
    testWidgets('waits for the splash screen, then opens the screen', (
      tester,
    ) async {
      gateway.launch = 'weeklySummary';
      await open(tester);

      expect(find.byType(TrailHistoryScreen), findsNothing);

      await leaveSplash(tester);

      expect(find.byType(TrailHistoryScreen), findsOneWidget);
    });

    testWidgets('is dropped when the splash finds no one signed in', (
      tester,
    ) async {
      gateway.launch = 'badge';
      await open(tester, signedIn: false);

      await leaveSplash(tester);

      expect(find.byType(AchievementsScreen), findsNothing);
      expect(find.text('tabs'), findsOneWidget);
    });

    testWidgets('is not replayed by a later sign-in', (tester) async {
      gateway.launch = 'badge';
      await open(tester, signedIn: false);
      await leaveSplash(tester);

      await auth.setToken('access', refreshToken: 'refresh');
      navigator.currentState!.pushReplacement(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('again'))),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AchievementsScreen), findsNothing);
    });
  });
}
