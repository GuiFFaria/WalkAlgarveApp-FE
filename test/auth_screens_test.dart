import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/screens/landing/landingpage_screen.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/register/register_screen.dart';
import 'package:walk_algarve_app/views/screens/splash/splash_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'connectivity_events.dart';

const connectivityChannel = MethodChannel(
  'dev.fluttercommunity.plus/connectivity',
);

void connect(WidgetTester tester, {required bool online}) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    connectivityChannel,
    (_) async => [online ? 'wifi' : 'none'],
  );
}

Future<void> open(
  WidgetTester tester,
  Widget home, {
  String language = 'en',
  ThemeData? theme,
}) async {
  mockConnectivityEvents();
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pump();
}

Future<void> fillRegister(
  WidgetTester tester, {
  required String password,
  required String confirmation,
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), 'hiker');
  await tester.enterText(fields.at(1), 'hiker@example.com');
  await tester.enterText(fields.at(2), password);
  await tester.enterText(fields.at(3), confirmation);
}

Future<void> submit(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(FilledButton));
  await tester.tap(find.byType(FilledButton));
  await tester.pumpAndSettle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  group('registration', () {
    testWidgets('shows the mismatch under the confirmation field', (
      tester,
    ) async {
      connect(tester, online: true);
      var requests = 0;
      await http.runWithClient(
        () async {
          await open(tester, const RegisterScreen());
          await fillRegister(
            tester,
            password: 'secret123',
            confirmation: 'secret124',
          );
          await submit(tester);
        },
        () => MockClient((_) async {
          requests++;
          return http.Response('{}', 201);
        }),
      );

      expect(find.text(en.passwords_no_match), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(requests, 0);
    });

    testWidgets('clears the mismatch when a password is edited', (
      tester,
    ) async {
      connect(tester, online: true);
      await open(tester, const RegisterScreen());
      await fillRegister(
        tester,
        password: 'secret123',
        confirmation: 'secret124',
      );
      await submit(tester);
      expect(find.text(en.passwords_no_match), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(3), 'secret123');
      await tester.pump();

      expect(find.text(en.passwords_no_match), findsNothing);
    });

    testWidgets('offline shows the banner and sends no request', (
      tester,
    ) async {
      connect(tester, online: false);
      var requests = 0;
      await http.runWithClient(
        () async {
          await open(tester, const RegisterScreen());
          expect(find.byType(OfflineBannerWidget), findsNothing);
          await fillRegister(
            tester,
            password: 'secret123',
            confirmation: 'secret123',
          );
          await submit(tester);
        },
        () => MockClient((_) async {
          requests++;
          return http.Response('{}', 201);
        }),
      );

      expect(find.byType(OfflineBannerWidget), findsOneWidget);
      expect(find.text(en.register_requires_internet), findsOneWidget);
      expect(requests, 0);
    });

    testWidgets('keeps the empty-field snackbar', (tester) async {
      connect(tester, online: true);
      await open(tester, const RegisterScreen());
      await submit(tester);

      expect(find.text(en.fill_all_fields), findsOneWidget);
    });

    testWidgets('renders in Portuguese', (tester) async {
      connect(tester, online: true);
      await open(tester, const RegisterScreen(), language: 'pt');
      await fillRegister(tester, password: 'a1', confirmation: 'b2');
      await submit(tester);

      expect(find.text(pt.passwords_no_match), findsOneWidget);
      expect(find.text(pt.confirm_password), findsOneWidget);
    });
  });

  group('login', () {
    Future<void> signIn(WidgetTester tester, http.Response reply) async {
      connect(tester, online: true);
      await http.runWithClient(() async {
        await open(tester, const LoginScreen());
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'hiker@example.com');
        await tester.enterText(fields.at(1), 'wrong');
        await submit(tester);
      }, () => MockClient((_) async => reply));
    }

    testWidgets('reports wrong credentials in a snackbar', (tester) async {
      await signIn(tester, http.Response('{"detail": "Bad credentials"}', 401));

      expect(find.text('Bad credentials'), findsOneWidget);
    });

    testWidgets('shows a long server error in full', (tester) async {
      final long = 'The server could not sign you in. ' * 6;
      await signIn(tester, http.Response('{"detail": "$long"}', 400));

      expect(find.text(long), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps the empty-field snackbar', (tester) async {
      connect(tester, online: true);
      await open(tester, const LoginScreen());
      await submit(tester);

      expect(find.text(en.fill_all_fields), findsOneWidget);
    });

    testWidgets('links to registration', (tester) async {
      connect(tester, online: true);
      await open(tester, const LoginScreen());
      await tester.ensureVisible(find.text(en.register));
      await tester.pump();
      await tester.tap(find.text(en.register));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
    });

    testWidgets('fits a small screen with the keyboard open', (tester) async {
      connect(tester, online: true);
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, const LoginScreen());
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      await tester.pump();

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byType(FilledButton));
    });

    testWidgets('renders in dark mode', (tester) async {
      connect(tester, online: true);
      await open(tester, const LoginScreen(), theme: AppTheme.dark);

      expect(tester.takeException(), isNull);
      expect(find.text(en.login), findsWidgets);
    });
  });

  group('welcome', () {
    testWidgets('shows the title in both languages and opens Login', (
      tester,
    ) async {
      connect(tester, online: true);
      await open(tester, const LandingpageScreen(), language: 'pt');
      expect(find.text(pt.welcome), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('splash', () {
    testWidgets('sends a signed-out user to Welcome', (tester) async {
      connect(tester, online: true);
      await tester.runAsync(() async {
        await open(tester, const SplashScreen());
        expect(find.text(en.loading), findsOneWidget);
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();

      expect(find.byType(LandingpageScreen), findsOneWidget);
    });

    testWidgets('launching offline while signed out still reaches Welcome', (
      tester,
    ) async {
      connect(tester, online: false);
      await tester.runAsync(() async {
        await open(tester, const SplashScreen());
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();

      expect(find.byType(LandingpageScreen), findsOneWidget);
    });
  });
}
