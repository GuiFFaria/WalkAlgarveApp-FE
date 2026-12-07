import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/main.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';

void main() {
  late AuthProvider auth;

  setUp(() {
    SharedPreferences.setMockInitialValues({'pending_walks': '[]'});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    auth = AuthProvider();
  });

  Future<void> openApp(WidgetTester tester) async {
    await auth.setToken('access', refreshToken: 'refresh');
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ],
        child: const MyApp(home: Scaffold(body: Text('signed in'))),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> renew(WidgetTester tester, int status) async {
    await http.runWithClient(
      auth.tryRefreshAccessToken,
      () => MockClient((_) async => http.Response('{}', status)),
    );
    await tester.pumpAndSettle();
  }

  String message(WidgetTester tester) =>
      (tester.widget<SnackBar>(find.byType(SnackBar)).content as Text).data!;

  testWidgets('a rejected renewal opens login once, with the message', (
    tester,
  ) async {
    await openApp(tester);

    await http.runWithClient(
      () => Future.wait([
        auth.tryRefreshAccessToken(),
        auth.tryRefreshAccessToken(),
      ]),
      () => MockClient((_) async => http.Response('{}', 401)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('signed in'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(message(tester), isNotEmpty);
    expect(auth.isLoggedIn, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('pending_walks'), isTrue);
  });

  testWidgets('a server error keeps the user signed in', (tester) async {
    await openApp(tester);

    await renew(tester, 500);

    expect(find.text('signed in'), findsOneWidget);
    expect(auth.isLoggedIn, isTrue);
  });

  testWidgets('sign-out waits until every hold is released', (tester) async {
    await openApp(tester);
    auth.holdExpiry();
    auth.holdExpiry();

    await renew(tester, 401);
    await auth.releaseExpiry();
    await tester.pumpAndSettle();

    expect(find.text('signed in'), findsOneWidget);
    expect(auth.isLoggedIn, isTrue);

    await auth.releaseExpiry();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('releasing without a rejection keeps the session', (
    tester,
  ) async {
    await openApp(tester);

    auth.holdExpiry();
    await auth.releaseExpiry();
    await tester.pumpAndSettle();

    expect(find.text('signed in'), findsOneWidget);
  });

  testWidgets('signing out by hand shows no expiry message', (tester) async {
    await openApp(tester);

    await auth.logout();
    await renew(tester, 401);

    expect(find.byType(SnackBar), findsNothing);
  });
}
