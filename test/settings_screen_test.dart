import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/context/notifications_provider.dart';
import 'package:walk_algarve_app/views/screens/settings/settings_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/map_imagery.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'notifications_support.dart';

const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

Future<void> openSettings(
  WidgetTester tester,
  LocaleProvider provider, {
  NotificationsProvider? notifications,
}) async {
  if (notifications == null) {
    notifications = notificationsProvider(
      await startedService(FakeGateway()),
      locale: provider,
    );
    addTearDown(notifications.dispose);
  }
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: provider),
        ChangeNotifierProvider.value(value: notifications),
      ],
      child: Consumer<LocaleProvider>(
        builder: (_, locale, __) => MaterialApp(
          theme: AppTheme.light,
          locale: locale.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Answers the plugin's "open the app's settings page" call with [answer].
List<String> fakeSettingsPage(
  WidgetTester tester,
  Future<bool> Function() answer,
) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(permissions, (
    call,
  ) {
    calls.add(call.method);
    return answer();
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      permissions,
      null,
    ),
  );
  return calls;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'ARCGIS_API_KEY=');
    PackageInfo.setMockInitialValues(
      appName: 'Walk Algarve',
      packageName: 'test',
      version: '2.3.4',
      buildNumber: '56',
      buildSignature: '',
    );
  });

  for (final code in ['pt', 'en']) {
    final translations = lookupAppLocalizations(Locale(code));
    LocaleProvider provider() => LocaleProvider()..setLocale(Locale(code));

    group(code, () {
      testWidgets('shows language, permissions and about', (tester) async {
        await openSettings(tester, provider());

        for (final text in [
          translations.settings,
          translations.change_language,
          translations.permissions,
          translations.permission_location,
          translations.permission_notifications,
          translations.about,
          translations.app_version,
          '2.3.4 (56)',
          translations.map_data_credits,
          translations.map_osm_attribution,
        ]) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(find.text(translations.coming_soon), findsNothing);
      });

      for (final (name, label) in [
        ('location', translations.permission_location),
        ('notifications', translations.permission_notifications),
      ]) {
        testWidgets('$name opens the settings page of the app', (tester) async {
          final calls = fakeSettingsPage(tester, () async => true);
          await openSettings(tester, provider());

          await tap(tester, label);

          expect(calls, ['openAppSettings']);
          expect(find.byType(SnackBar), findsNothing);
        });
      }

      for (final (name, answer) in <(String, Future<bool> Function())>[
        ('refuses', () async => false),
        ('fails', () async => throw PlatformException(code: 'unsupported')),
      ]) {
        testWidgets('says so when the platform $name to open settings', (
          tester,
        ) async {
          fakeSettingsPage(tester, answer);
          await openSettings(tester, provider());

          await tap(tester, translations.permission_location);

          expect(find.text(translations.settings_cannot_open), findsOneWidget);
        });
      }

      group('notifications', () {
        late FakeGateway gateway;
        late NotificationsProvider notifications;

        Future<void> open(WidgetTester tester, FakeGateway fake) async {
          gateway = fake;
          SharedPreferences.setMockInitialValues({'user': '{"id": 7}'});
          final locale = provider();
          notifications = notificationsProvider(
            await startedService(gateway),
            locale: locale,
          );
          addTearDown(notifications.dispose);
          await openSettings(tester, locale, notifications: notifications);
        }

        bool isOn(WidgetTester tester, String title) => tester
            .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title))
            .value;

        testWidgets('lists the two choices, off', (tester) async {
          await open(tester, FakeGateway());

          for (final title in [
            translations.notification_badges_title,
            translations.notification_weekly_title,
          ]) {
            expect(find.text(title), findsOneWidget, reason: title);
            expect(isOn(tester, title), isFalse, reason: title);
          }
          expect(find.text(translations.notification_blocked), findsNothing);
          expect(gateway.requests, 0);
        });

        testWidgets('turning one on asks for the permission once', (
          tester,
        ) async {
          await open(tester, FakeGateway(granted: false));

          await tap(tester, translations.notification_badges_title);

          expect(isOn(tester, translations.notification_badges_title), isTrue);
          expect(isOn(tester, translations.notification_weekly_title), isFalse);
          expect(gateway.requests, 1);
          expect(notifications.badgesEnabled, isTrue);
        });

        testWidgets('turning it off again keeps it off', (tester) async {
          await open(tester, FakeGateway());
          await tap(tester, translations.notification_weekly_title);

          await tap(tester, translations.notification_weekly_title);

          expect(isOn(tester, translations.notification_weekly_title), isFalse);
          expect(notifications.weeklyEnabled, isFalse);
        });

        testWidgets('a refusal leaves it off and links to the settings', (
          tester,
        ) async {
          await open(
            tester,
            FakeGateway(granted: false, grantsOnRequest: false),
          );
          final calls = fakeSettingsPage(tester, () async => true);

          await tap(tester, translations.notification_weekly_title);

          expect(isOn(tester, translations.notification_weekly_title), isFalse);
          expect(find.text(translations.notification_blocked), findsOneWidget);

          await tap(tester, translations.notification_open_settings);

          expect(calls, ['openAppSettings']);
        });

        testWidgets('the link goes once the permission is given', (
          tester,
        ) async {
          await open(
            tester,
            FakeGateway(granted: false, grantsOnRequest: false),
          );
          await tap(tester, translations.notification_badges_title);
          expect(find.text(translations.notification_blocked), findsOneWidget);

          gateway.granted = true;
          await notifications.recheckPermission();
          await tester.pumpAndSettle();

          expect(find.text(translations.notification_blocked), findsNothing);
        });
      });

      testWidgets('says so where there is no settings plugin', (tester) async {
        await openSettings(tester, provider());
        tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          permissions.name,
          (_) async => null,
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
            permissions.name,
            null,
          ),
        );

        await tap(tester, translations.permission_notifications);

        expect(find.text(translations.settings_cannot_open), findsOneWidget);
      });
    });
  }

  for (final (from, to, language) in [
    ('pt', 'en', 'English'),
    ('en', 'pt', 'Português'),
  ]) {
    testWidgets('changing the language from $from translates the screen', (
      tester,
    ) async {
      final provider = LocaleProvider()..setLocale(Locale(from));
      await openSettings(tester, provider);

      await tap(tester, lookupAppLocalizations(Locale(from)).change_language);
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, language).last);
      await tester.pumpAndSettle();

      expect(provider.locale, Locale(to));
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.text(lookupAppLocalizations(Locale(to)).permissions),
        findsOneWidget,
      );
    });
  }

  testWidgets('credits the satellite imagery as the trail map does', (
    tester,
  ) async {
    dotenv.testLoad(fileInput: 'ARCGIS_API_KEY=key');
    await openSettings(tester, LocaleProvider()..setLocale(const Locale('en')));

    expect(
      find.text(
        MapImagery.fromEnvironment().attribution(
          lookupAppLocalizations(const Locale('en')),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    dotenv.testLoad(fileInput: 'ARCGIS_API_KEY=key');

    await openSettings(tester, LocaleProvider());
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
