import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/landing/landingpage_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<LocaleProvider> restart() async {
    await Future<void>.delayed(Duration.zero);
    return LocaleProvider.load();
  }

  test('starts in Portuguese when nothing was chosen', () async {
    expect((await LocaleProvider.load()).locale, const Locale('pt'));
  });

  test('ignores a saved language the app does not offer', () async {
    SharedPreferences.setMockInitialValues({'locale': 'fr'});

    expect((await LocaleProvider.load()).locale, const Locale('pt'));
  });

  test('the switched language is still chosen after a restart', () async {
    (await LocaleProvider.load()).toggleLocale();
    expect((await restart()).locale, const Locale('en'));

    (await LocaleProvider.load()).toggleLocale();
    expect((await restart()).locale, const Locale('pt'));
  });

  test('a picked language is still chosen after a restart', () async {
    (await LocaleProvider.load()).setLocale(const Locale('en'));

    expect((await restart()).locale, const Locale('en'));
  });

  test('signing out keeps the language', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    (await LocaleProvider.load()).setLocale(const Locale('en'));
    await Future<void>.delayed(Duration.zero);

    await AuthProvider().logout();

    expect((await LocaleProvider.load()).locale, const Locale('en'));
  });

  Future<void> openWelcome(WidgetTester tester, {ThemeData? theme}) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocaleProvider(),
        child: Consumer<LocaleProvider>(
          builder: (_, provider, _) => MaterialApp(
            theme: theme ?? AppTheme.light,
            locale: provider.locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LandingpageScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the welcome screen can be switched to English', (tester) async {
    await openWelcome(tester);
    expect(find.text(pt.welcome), findsOneWidget);

    await tester.tap(find.byType(LanguageSwitchWidget));
    await tester.pumpAndSettle();

    expect(find.text(en.welcome), findsOneWidget);
    expect((await LocaleProvider.load()).locale, const Locale('en'));
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('the welcome switch has its own surface in $name', (
      tester,
    ) async {
      await openWelcome(tester, theme: theme);

      final surface = tester.widget<Material>(
        find
            .ancestor(
              of: find.byType(LanguageSwitchWidget),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(surface.color, theme.colorScheme.surface);
    });
  }

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(667, 375), 1.5),
    (const Size(667, 375), 2.0),
  ]) {
    testWidgets('Login stays in reach at $size, text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await openWelcome(tester);
      // The logo takes no height until its asset is decoded.
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/images/logo_dark.png'),
          tester.element(find.byType(LandingpageScreen)),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
      expect(find.byType(LanguageSwitchWidget).hitTestable(), findsOneWidget);
    });
  }
}
