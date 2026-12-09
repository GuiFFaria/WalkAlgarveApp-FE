import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/context/notifications_provider.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/helpers/local_notifications_gateway.dart';
import 'package:walk_algarve_app/views/helpers/notification_router.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/splash/splash_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  print("🔄 Loading .env file...");
  await dotenv.load(fileName: ".env");
  print("✅ .env loaded successfully!");
  await OfflineMaps.instance.init();
  final notifications = NotificationsService(
    gateway: LocalNotificationsGateway(),
  );
  await notifications.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()), // ✅ novo
        ChangeNotifierProvider(
          // Eager, so the weekly summary is scheduled at launch.
          lazy: false,
          create: (context) {
            final auth = context.read<AuthProvider>();
            return NotificationsProvider(
              service: notifications,
              walks: WalkStore(refreshToken: auth.tryRefreshAccessToken),
              locale: context.read<LocaleProvider>(),
              account: auth,
            );
          },
        ),
        ChangeNotifierProvider(
          // Eager, so a walk saved while no screen shows the points still counts.
          lazy: false,
          create: (context) {
            final auth = context.read<AuthProvider>();
            return AchievementsProvider(
              refreshToken: auth.tryRefreshAccessToken,
              account: auth,
              onBadgeUnlocked: context
                  .read<NotificationsProvider>()
                  .badgeUnlocked,
            );
          },
        ),
      ],
      child: MyApp(notifications: notifications),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.home = const SplashScreen(),
    this.notifications,
  });

  /// Replaced in tests.
  final Widget home;

  /// Opens the screen of a tapped notification. Without it, taps do nothing.
  final NotificationsService? notifications;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final AuthProvider _auth;
  NotificationRouter? _router;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>()..addListener(_onAuthChanged);
    final notifications = widget.notifications;
    if (notifications != null) {
      _router = NotificationRouter(
        service: notifications,
        auth: _auth,
        navigatorKey: _navigator,
      );
      unawaited(_router!.start());
    }
  }

  @override
  void dispose() {
    _router?.dispose();
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!_auth.takeSessionExpired()) return;
    final navigator = _navigator.currentState;
    if (navigator == null) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    final translations = AppLocalizations.of(navigator.context)!;
    _messenger.currentState?.showSnackBar(
      SnackBar(content: Text(translations.session_expired)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localeProvider = Provider.of<LocaleProvider>(context);

    return MaterialApp(
      navigatorKey: _navigator,
      navigatorObservers: [?_router],
      scaffoldMessengerKey: _messenger,
      title: 'Walk Algarve',
      debugShowCheckedModeBanner: false,

      //
      // ✅ Idiomas suportados
      //
      locale: localeProvider.locale,
      supportedLocales: const [Locale('pt'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,

      home: widget.home,
    );
  }
}
