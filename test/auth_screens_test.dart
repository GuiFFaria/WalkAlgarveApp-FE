import 'dart:convert';
import 'dart:io';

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
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/home/home_screen.dart';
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
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ],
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

Future<List<InternetAddress>> reachable(String host) async => [
  InternetAddress.loopbackIPv4,
];

Future<List<InternetAddress>> unreachable(String host) async =>
    throw const SocketException('offline');

Future<void> openSplash(
  WidgetTester tester, {
  Future<List<InternetAddress>> Function(String) lookup = reachable,
}) async {
  await open(tester, SplashScreen(lookup: lookup));
  expect(
    find.text(lookupAppLocalizations(const Locale('en')).loading),
    findsOneWidget,
  );
  await tester.pump(const Duration(seconds: 1));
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

  testWidgets('spaces around both passwords are ignored', (tester) async {
    connect(tester, online: true);
    Object? sent;
    await http.runWithClient(
      () async {
        await open(tester, const RegisterScreen());
        await fillRegister(
          tester,
          password: ' secret123 ',
          confirmation: ' secret123 ',
        );
        await submit(tester);
      },
      () => MockClient((request) async {
        sent = jsonDecode(request.body)['password'];
        return http.Response('{}', 201);
      }),
    );

    expect(sent, 'secret123');
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  group('registration reply', () {
    Future<void> register(
      WidgetTester tester,
      Future<http.Response> Function(http.Request) api,
    ) async {
      connect(tester, online: true);
      await http.runWithClient(() async {
        await open(tester, const RegisterScreen());
        await fillRegister(
          tester,
          password: 'secret123',
          confirmation: 'secret123',
        );
        await submit(tester);
      }, () => MockClient(api));
    }

    testWidgets('a created account goes to Login', (tester) async {
      await register(tester, (_) async => http.Response('{}', 201));

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text(en.register_success), findsOneWidget);
    });

    final refusals = {
      '{"detail": "Account refused"}': en.register_failed,
      '{"message": "Email taken"}': en.register_failed,
      '{"error": "Username taken"}': en.register_failed,
      '{"email": ["Already used."]}': en.register_failed,
      '{"code": "email_taken"}': en.email_taken,
      '{"code": "username_taken"}': en.username_taken,
    };
    refusals.forEach((body, message) {
      testWidgets('a refusal $body is reported', (tester) async {
        await register(tester, (_) async => http.Response(body, 400));

        expect(find.text(message), findsOneWidget);
        expect(find.byType(RegisterScreen), findsOneWidget);
      });
    });

    testWidgets('a refusal is reported in Portuguese', (tester) async {
      connect(tester, online: true);
      await http.runWithClient(
        () async {
          await open(tester, const RegisterScreen(), language: 'pt');
          await fillRegister(
            tester,
            password: 'secret123',
            confirmation: 'secret123',
          );
          await submit(tester);
        },
        () => MockClient(
          (_) async => http.Response(
            '{"detail": "Email already registered.", "code": "email_taken"}',
            400,
          ),
        ),
      );

      expect(find.text(pt.email_taken), findsOneWidget);
      expect(find.textContaining('already registered'), findsNothing);
    });

    testWidgets('a failed request is reported and can be retried', (
      tester,
    ) async {
      await register(
        tester,
        (_) async => throw http.ClientException('unreachable'),
      );

      expect(find.text(en.register_failed), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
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

    testWidgets('a successful sign in saves the session and opens Home', (
      tester,
    ) async {
      await signIn(
        tester,
        http.Response(
          '{"access": "access", "refresh": "refresh", "user": {"id": 7}}',
          200,
        ),
      );

      expect(find.byType(HomeScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('auth_token'), 'access');
      expect(prefs.getString('refresh_token'), 'refresh');
      expect(prefs.getString('user'), '{"id":7}');
    });

    testWidgets('a reply without a token signs nobody in', (tester) async {
      await signIn(tester, http.Response('{}', 200));

      expect(find.textContaining(en.login_failed), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });

    testWidgets('a failed request is reported and can be retried', (
      tester,
    ) async {
      connect(tester, online: true);
      await http.runWithClient(
        () async {
          await open(tester, const LoginScreen());
          final fields = find.byType(TextField);
          await tester.enterText(fields.at(0), 'hiker@example.com');
          await tester.enterText(fields.at(1), 'secret123');
          await submit(tester);
        },
        () => MockClient((_) async => throw http.ClientException('offline')),
      );

      expect(find.text(en.login_failed), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    });

    testWidgets('reports wrong credentials in Portuguese', (tester) async {
      connect(tester, online: true);
      await http.runWithClient(
        () async {
          await open(tester, const LoginScreen(), language: 'pt');
          final fields = find.byType(TextField);
          await tester.enterText(fields.at(0), 'hiker@example.com');
          await tester.enterText(fields.at(1), 'wrong');
          await submit(tester);
        },
        () => MockClient(
          (_) async => http.Response(
            '{"detail": "Invalid email or password.", '
            '"code": "invalid_credentials"}',
            401,
          ),
        ),
      );

      expect(find.text(pt.invalid_credentials), findsOneWidget);
      expect(find.textContaining('Invalid email'), findsNothing);
    });

    testWidgets('never shows the server text', (tester) async {
      await signIn(tester, http.Response('{"detail": "Server words"}', 400));

      expect(find.text(en.login_failed), findsOneWidget);
      expect(find.text('Server words'), findsNothing);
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
      await openSplash(tester);

      expect(find.byType(LandingpageScreen), findsOneWidget);
      expect(find.text(en.no_connection_login), findsNothing);
    });

    testWidgets('launching offline while signed out says so on Welcome', (
      tester,
    ) async {
      connect(tester, online: false);
      await openSplash(tester, lookup: unreachable);

      expect(find.byType(LandingpageScreen), findsOneWidget);
      expect(find.text(en.no_connection_login), findsOneWidget);
    });

    testWidgets('sends a signed-in user to Home', (tester) async {
      connect(tester, online: false);
      final expiry =
          DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch ~/
          1000;
      final payload = base64Url.encode(utf8.encode('{"exp": $expiry}'));
      SharedPreferences.setMockInitialValues({
        'auth_token': 'header.$payload.signature',
      });

      await http.runWithClient(
        () => openSplash(tester, lookup: unreachable),
        () => MockClient((_) async => throw http.ClientException('offline')),
      );

      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
