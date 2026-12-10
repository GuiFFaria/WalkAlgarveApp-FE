import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'fake_messages_api.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

late FakeMessagesApi api;

// Decoded like an API response, so lists and maps have the same types.
final full = jsonDecode('''
{"id": 1, "properties": {
  "name": "Base name",
  "translations": [
    {"language": "en", "name": "Lagoon", "description": "A quiet lagoon.",
     "fauna": "Flamingos.", "flora": "Reeds.", "geology": "Sandstone."},
    {"language": "pt", "name": "Lagoa", "description": "Uma lagoa calma.",
     "fauna": "Flamingos cor-de-rosa.", "flora": "Caniços.", "geology": "Arenito."}
  ]
}}
''');

/// What the API sends before it has fauna, flora and geology.
const bare = {
  'properties': {'name': 'Cliff'},
};

Future<void> pumpSheet(
  WidgetTester tester, {
  dynamic poi,
  String locale = 'en',
  ThemeData? theme,
  Size size = const Size(390, 844),
  double textScale = 1,
  VoidCallback? onClose,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: PoiInfoPopup(
            poi: poi ?? full,
            letter: 'B',
            onClose: onClose ?? () {},
            refreshToken: () async => false,
          ),
        ),
      ),
    ),
  );
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).first);
  await tester.pumpAndSettle();
  await api.run(() async {
    await tester.tap(find.text(label).first);
    await settleRequest(tester);
  });
}

Future<void> send(WidgetTester tester, String message) async {
  await tester.enterText(find.byType(TextField), message);
  await api.run(() async {
    await tester.tap(find.byIcon(Icons.send));
    await flushRequest(tester);
  });
}

/// Whether the whole of [text] shows within the area that scrolls it.
void expectInView(WidgetTester tester, String text) {
  final shown = tester.getRect(find.text(text));
  final area = tester.getRect(
    find.ancestor(of: find.text(text), matching: find.byType(Scrollable)).first,
  );
  expect(shown.top, greaterThanOrEqualTo(area.top), reason: text);
  expect(shown.bottom, lessThanOrEqualTo(area.bottom), reason: text);
}

List<String> tabsOf(AppLocalizations t) => [
  t.about,
  t.fauna,
  t.flora,
  t.geology,
  t.messages,
];

bool isSelected(WidgetTester tester, String label) => tester
    .widgetList<Semantics>(
      find.ancestor(
        of: find.text(label).first,
        matching: find.byType(Semantics),
      ),
    )
    .any((s) => s.properties.selected ?? false);

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

Color colorOf(WidgetTester tester, String text) => tester
    .widget<RichText>(
      find.descendant(
        of: find.text(text).first,
        matching: find.byType(RichText),
      ),
    )
    .text
    .style!
    .color!;

void main() {
  setUp(() {
    signIn();
    api = FakeMessagesApi();
  });

  testWidgets('the header shows the letter, name and a close button', (
    tester,
  ) async {
    var closed = 0;
    await pumpSheet(tester, onClose: () => closed++);

    expect(find.text('B'), findsOneWidget);
    expect(find.text('Lagoon'), findsOneWidget);
    await tester.tap(find.byTooltip(en.close));
    expect(closed, 1);
  });

  testWidgets('the sheet opens on About', (tester) async {
    await pumpSheet(tester);

    expect(find.text('A quiet lagoon.'), findsOneWidget);
    expect(isSelected(tester, en.about), isTrue);
    expect(isSelected(tester, en.fauna), isFalse);
    expect(find.byType(TextField), findsNothing);
  });

  for (final (locale, t, name, contents) in [
    (
      'en',
      en,
      'Lagoon',
      ['A quiet lagoon.', 'Flamingos.', 'Reeds.', 'Sandstone.'],
    ),
    (
      'pt',
      pt,
      'Lagoa',
      ['Uma lagoa calma.', 'Flamingos cor-de-rosa.', 'Caniços.', 'Arenito.'],
    ),
  ]) {
    testWidgets('each tab can be selected and is translated to $locale', (
      tester,
    ) async {
      await pumpSheet(tester, locale: locale);
      expect(find.text(name), findsOneWidget);

      final tabs = tabsOf(t);
      for (final i in [3, 1, 2, 0]) {
        await openTab(tester, tabs[i]);

        expect(find.text(contents[i]), findsOneWidget);
        expect(isSelected(tester, tabs[i]), isTrue);
        for (final other in contents.where((c) => c != contents[i])) {
          expect(find.text(other), findsNothing);
        }
      }

      await openTab(tester, t.messages);
      expect(find.text(t.user_messages), findsOneWidget);
      expect(find.text(t.leave_message), findsOneWidget);
      expect(find.byTooltip(t.send_message), findsOneWidget);
    });
  }

  testWidgets('untranslated fields fall back to the base values', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      poi: jsonDecode(
        '{"properties": {"name": "Base", "fauna": "Owls.", "translations": []}}',
      ),
    );

    expect(find.text('Base'), findsOneWidget);
    await openTab(tester, en.fauna);
    expect(find.text('Owls.'), findsOneWidget);
  });

  testWidgets('missing content shows an empty state on each tab', (
    tester,
  ) async {
    await pumpSheet(tester, poi: bare);

    expect(find.text(en.no_description), findsOneWidget);
    for (final tab in [en.fauna, en.flora, en.geology]) {
      await openTab(tester, tab);
      expect(find.text(en.no_info), findsOneWidget);
    }
  });

  testWidgets('blank content counts as missing', (tester) async {
    await pumpSheet(
      tester,
      poi: const {
        'properties': {'name': '', 'description': '  '},
      },
    );

    expect(find.text(en.poi_default_name), findsOneWidget);
    expect(find.text(en.no_description), findsOneWidget);
  });

  testWidgets('sent messages stay while changing tabs', (tester) async {
    await pumpSheet(tester);
    await openTab(tester, en.messages);

    await send(tester, '  Saw a heron  ');
    await send(tester, '   ');

    expect(find.text('Saw a heron'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '   ',
    );

    await openTab(tester, en.about);
    await openTab(tester, en.messages);
    expect(find.text('Saw a heron'), findsOneWidget);
  });

  testWidgets('a newly sent message is scrolled into view', (tester) async {
    await pumpSheet(tester);
    await openTab(tester, en.messages);

    for (var i = 1; i <= 12; i++) {
      await send(tester, 'Message $i');
      await tester.pumpAndSettle();
      expectInView(tester, 'Message $i');
    }
  });

  testWidgets('a long description scrolls', (tester) async {
    final long = List.filled(200, 'Long text about the place.').join(' ');
    await pumpSheet(
      tester,
      poi: {
        'properties': {'name': 'Cliff', 'description': '$long The end.'},
      },
    );

    final scrollable = tester.state<ScrollableState>(
      find
          .ancestor(
            of: find.textContaining('The end.'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    await tester.drag(find.byWidget(scrollable.widget), const Offset(0, -200));
    await tester.pump();
    expect(scrollable.position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sheet is 470 tall on a tall phone', (tester) async {
    await pumpSheet(tester);

    expect(tester.getSize(find.byType(PoiInfoPopup)).height, 470);
  });

  group('on a narrow phone', () {
    setUpAll(() async {
      // The test font is much wider than the app's.
      final loader = FontLoader(AppTheme.fontFamily);
      for (final weight in ['Regular', 'Bold', 'ExtraBold']) {
        final bytes = File(
          'assets/fonts/PlusJakartaSans-$weight.ttf',
        ).readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });

    for (final (locale, t) in [('en', en), ('pt', pt)]) {
      testWidgets('the $locale tabs share one row', (tester) async {
        await pumpSheet(tester, locale: locale, size: const Size(320, 568));

        final tops = tabsOf(t).map((l) => tester.getTopLeft(find.text(l)).dy);
        expect(tops.toSet(), hasLength(1));
        expect(tester.takeException(), isNull);
      });

      for (final scale in [1.5, 2.0, 3.0]) {
        testWidgets('the $locale tabs stay on screen at text scale $scale', (
          tester,
        ) async {
          await pumpSheet(
            tester,
            locale: locale,
            size: const Size(320, 568),
            textScale: scale,
          );

          for (final label in tabsOf(t)) {
            final rect = tester.getRect(find.text(label).first);
            expect(rect.left, greaterThanOrEqualTo(0), reason: label);
            expect(rect.right, lessThanOrEqualTo(320), reason: label);
          }
          for (final label in tabsOf(t)) {
            await openTab(tester, label);
            expect(isSelected(tester, label), isTrue, reason: label);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  for (final (name, size, keyboard, scale) in [
    ('a tall phone', const Size(390, 844), 336.0, 1.0),
    ('a small phone with large text', const Size(320, 568), 260.0, 2.0),
    ('a phone on its side', const Size(844, 390), 210.0, 1.0),
  ]) {
    testWidgets('the message input stays above the keyboard on $name', (
      tester,
    ) async {
      await pumpSheet(tester, size: size, textScale: scale);
      await openTab(tester, en.messages);
      await send(tester, 'First');

      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();

      final visibleBottom = size.height - keyboard;
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(visibleBottom),
      );
      expect(
        tester.getRect(find.byIcon(Icons.send)).bottom,
        lessThanOrEqualTo(visibleBottom),
      );
      for (final message in ['Second', 'Third', 'Fourth', 'Fifth', 'Sixth']) {
        await send(tester, message);
        await tester.pumpAndSettle();
        expectInView(tester, message);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('the sheet is readable in $name mode', (tester) async {
      await pumpSheet(tester, theme: theme);
      final colors = theme.colorScheme;
      final surface = tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(PoiInfoPopup),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;

      expect(surface, colors.surface);
      for (final text in ['Lagoon', 'A quiet lagoon.', en.about, en.fauna]) {
        expect(
          contrast(surface, colorOf(tester, text)),
          greaterThanOrEqualTo(4.5),
          reason: text,
        );
      }
      expect(
        contrast(colors.primary, colorOf(tester, 'B')),
        greaterThanOrEqualTo(4.5),
      );

      await openTab(tester, en.messages);
      await send(tester, 'Hello');
      expect(
        contrast(colors.surfaceContainerHighest, colorOf(tester, 'Hello')),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('dragging a header too tall to fit scrolls it', (tester) async {
    var closed = false;
    await pumpSheet(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      onClose: () => closed = true,
    );
    await openTab(tester, en.messages);
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();

    final tab = find.text(en.messages).first;
    final header = Scrollable.of(tester.element(tab)).position;
    expect(header.maxScrollExtent, greaterThan(0));
    header.jumpTo(header.maxScrollExtent);
    await tester.pumpAndSettle();

    await tester.drag(tab, const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(header.pixels, lessThan(header.maxScrollExtent));
    expect(closed, isFalse);
  });
}
