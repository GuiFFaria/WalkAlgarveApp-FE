import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/stop_walk_sheet.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// Opens the sheet and returns where its answers arrive.
Future<List<bool>> openSheet(WidgetTester tester, Locale locale) async {
  final answers = <bool>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answers.add(await confirmStopWalk(context)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return answers;
}

void main() {
  const english = Locale('en');
  final en = lookupAppLocalizations(english);

  final ways = <String, (Future<void> Function(WidgetTester), bool)>{
    'confirming stops the walk': (
      (tester) => tester.tap(find.text(en.finish)),
      true,
    ),
    'going back keeps it going': (
      (tester) => tester.tap(find.text(en.back)),
      false,
    ),
    'tapping outside keeps it going': (
      (tester) => tester.tapAt(const Offset(10, 10)),
      false,
    ),
  };
  ways.forEach((name, way) {
    final (answer, expected) = way;
    testWidgets(name, (tester) async {
      final answers = await openSheet(tester, english);

      await answer(tester);
      await tester.pumpAndSettle();

      expect(answers, [expected]);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  for (final language in ['en', 'pt']) {
    testWidgets('asks for no rating and fits a small screen with large text '
        '($language)', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final translations = lookupAppLocalizations(Locale(language));

      final answers = await openSheet(tester, Locale(language));

      expect(find.text(translations.finish_trail_title), findsOneWidget);
      expect(find.text(translations.finish_trail_body), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(IconButton), findsNothing);
      await tester.ensureVisible(find.text(translations.back));
      await tester.pumpAndSettle();
      await tester.tap(find.text(translations.back));
      await tester.pumpAndSettle();
      expect(answers, [false]);
      expect(tester.takeException(), isNull);
    });
  }
}
