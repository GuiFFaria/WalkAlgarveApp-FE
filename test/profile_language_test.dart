import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

Future<void> openPicker(
  WidgetTester tester,
  LocaleProvider provider,
  Future<void> Function() act,
) async {
  await http.runWithClient(() async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider.value(value: provider),
        ],
        child: Consumer<LocaleProvider>(
          builder: (_, locale, __) => MaterialApp(
            theme: AppTheme.light,
            locale: locale.locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ProfileScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final option = find.text(
      lookupAppLocalizations(provider.locale).change_language,
    );
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
    await act();
    await tester.pumpAndSettle();
  }, () => MockClient((_) async => http.Response('[]', 200)));
}

bool ticked(WidgetTester tester, String language) => find
    .descendant(
      of: find.widgetWithText(ListTile, language),
      matching: find.byIcon(Icons.check),
    )
    .evaluate()
    .isNotEmpty;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'token',
      'user': '{"id": 7, "username": "hiker", "email": "h@example.com"}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  for (final (code, current, other) in [
    ('pt', 'Português', 'English'),
    ('en', 'English', 'Português'),
  ]) {
    testWidgets('only the current language is ticked ($code)', (tester) async {
      await openPicker(tester, LocaleProvider()..setLocale(Locale(code)), () async {
        expect(ticked(tester, current), isTrue);
        expect(ticked(tester, other), isFalse);
      });
    });
  }

  testWidgets('choosing the other language translates the profile', (
    tester,
  ) async {
    final provider = LocaleProvider();

    await openPicker(tester, provider, () async {
      await tester.tap(find.text('English'));
    });

    expect(provider.locale, const Locale('en'));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text(en.change_language), findsOneWidget);
    expect(find.text(pt.change_language), findsNothing);
  });

  testWidgets('dismissing the picker keeps the language', (tester) async {
    final provider = LocaleProvider();
    var changes = 0;
    provider.addListener(() => changes++);

    await openPicker(tester, provider, () async {
      await tester.tapAt(const Offset(10, 10));
    });

    expect(find.byType(BottomSheet), findsNothing);
    expect(changes, 0);
    expect(find.text(pt.change_language), findsOneWidget);
  });

  testWidgets('the picker fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await openPicker(tester, LocaleProvider(), () async {
      expect(tester.takeException(), isNull);
    });
  });
}
