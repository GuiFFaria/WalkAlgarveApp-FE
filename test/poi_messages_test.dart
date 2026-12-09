import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'fake_messages_api.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

late FakeMessagesApi api;
late int renewals;
late bool canRenew;

Map<String, dynamic> point(int id) => {
  'id': id,
  'properties': {'name': 'Point $id'},
};

Widget app({int? poiId = 1, String locale = 'en', double textScale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: poiId == null
            ? null
            : PoiInfoPopup(
                key: ValueKey(poiId),
                poi: point(poiId),
                letter: 'A',
                onClose: () {},
                refreshToken: () async {
                  renewals++;
                  return canRenew;
                },
              ),
      ),
    );

/// Opens the Messages tab and waits for the reading, unless it is held.
Future<void> openMessages(
  WidgetTester tester, {
  int poiId = 1,
  String locale = 'en',
  bool held = false,
}) async {
  final t = locale == 'pt' ? pt : en;
  await tester.pumpWidget(app(poiId: poiId, locale: locale));
  await api.run(() async {
    await tester.tap(find.text(t.messages));
    await (held ? flushRequest(tester) : settleRequest(tester));
  });
}

Future<void> tapSend(WidgetTester tester) => api.run(() async {
  await tester.tap(find.byIcon(Icons.send));
  await flushRequest(tester);
});

Future<void> send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tapSend(tester);
}

Future<void> release(WidgetTester tester, Completer<void> held) =>
    api.run(() async {
      held.complete();
      await settleRequest(tester);
    });

String typed(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

bool canSend(WidgetTester tester) =>
    tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.send))
        .onPressed !=
    null;

void main() {
  setUp(() {
    signIn();
    api = FakeMessagesApi();
    renewals = 0;
    canRenew = false;
  });

  for (final (locale, t) in [('en', en), ('pt', pt)]) {
    testWidgets('messages show newest first with author and date in $locale', (
      tester,
    ) async {
      api.messages[1] = [
        message(2, 'Cegonhas à vista', createdAt: '2026-05-18T12:00:00Z'),
        message(1, 'Older', author: 'Rui'),
      ];
      api.messages[2] = [message(3, 'Elsewhere')];

      await openMessages(tester, locale: locale);

      expect(api.requests.single.url.path, '/api/pois/1/messages/');
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Rui'), findsOneWidget);
      expect(
        find.text(DateFormat.yMMMd(locale).format(DateTime(2026, 5, 18))),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Cegonhas à vista')).dy,
        lessThan(tester.getTopLeft(find.text('Older')).dy),
      );
      expect(find.text('Elsewhere'), findsNothing);
      expect(find.text(t.poi_messages_empty), findsNothing);
    });

    testWidgets('a point without messages says so in $locale', (tester) async {
      await openMessages(tester, locale: locale);

      expect(find.text(t.poi_messages_empty), findsOneWidget);
    });

    for (final (name, breakIt, text) in [
      (
        'offline',
        () => connect(false),
        (AppLocalizations t) => t.poi_messages_offline,
      ),
      (
        'unreachable',
        () => api.getError = http.ClientException('down'),
        (AppLocalizations t) => t.poi_messages_offline,
      ),
      (
        'slow',
        () => api.getError = TimeoutException('slow'),
        (AppLocalizations t) => t.poi_messages_offline,
      ),
      (
        'failing',
        () => api.getStatus = 500,
        (AppLocalizations t) => t.poi_messages_error,
      ),
    ]) {
      testWidgets('reading while $name can be retried in $locale', (
        tester,
      ) async {
        api.messages[1] = [message(1, 'Hello')];
        breakIt();
        await openMessages(tester, locale: locale);

        expect(find.text(text(t)), findsOneWidget);
        expect(find.text(t.poi_messages_empty), findsNothing);

        connect(true);
        api.getError = api.getStatus = null;
        await api.run(() async {
          await tester.tap(find.text(t.retry));
          await settleRequest(tester);
        });

        expect(find.text('Hello'), findsOneWidget);
        expect(find.text(text(t)), findsNothing);
      });
    }

    for (final (name, breakIt, text) in [
      (
        'offline',
        () => connect(false),
        (AppLocalizations t) => t.poi_message_send_offline,
      ),
      (
        'unreachable',
        () => api.postError = http.ClientException('down'),
        (AppLocalizations t) => t.poi_message_send_offline,
      ),
      (
        'slow',
        () => api.postError = TimeoutException('slow'),
        (AppLocalizations t) => t.poi_message_send_failed,
      ),
      (
        'refused',
        () => api.postStatus = 400,
        (AppLocalizations t) => t.poi_message_send_failed,
      ),
      (
        'signed out',
        () => api.postStatus = 401,
        (AppLocalizations t) => t.session_expired,
      ),
      (
        'forbidden',
        () => api.postStatus = 403,
        (AppLocalizations t) => t.session_expired,
      ),
    ]) {
      testWidgets('sending while $name keeps the text in $locale', (
        tester,
      ) async {
        await openMessages(tester, locale: locale);
        breakIt();

        await send(tester, 'Saw a heron');
        await tester.pumpAndSettle();

        expect(find.text(text(t)), findsOneWidget);
        expect(typed(tester), 'Saw a heron');
        expect(canSend(tester), isTrue);

        connect(true);
        api.postError = api.postStatus = null;
        await tapSend(tester);
        await tester.pumpAndSettle();

        expect(find.text(text(t)), findsNothing);
        expect(typed(tester), isEmpty);
        expect(find.text('Saw a heron'), findsOneWidget);
      });
    }
  }

  for (final (locale, name) in [('en', 'Hiker'), ('pt', 'Caminhante')]) {
    testWidgets('a hidden author is named in $locale', (tester) async {
      api.messages[1] = [
        {...message(1, 'Olá', author: 'Hidden'), 'author_hidden': true},
      ];

      await openMessages(tester, locale: locale);

      expect(find.text(name), findsOneWidget);
      expect(find.text('Hidden'), findsNothing);
    });
  }

  testWidgets('a spinner shows while reading', (tester) async {
    final held = api.holdGet[1] = Completer<void>();
    await openMessages(tester, held: true);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(en.poi_messages_empty), findsNothing);

    await release(tester, held);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('messages are only read once the tab is opened', (tester) async {
    await tester.pumpWidget(app());

    expect(api.requests, isEmpty);
  });

  testWidgets('a sent message is signed, shown first and still there after '
      'reopening', (tester) async {
    api.messages[1] = [message(1, 'Older')];
    await openMessages(tester);

    await send(tester, '  Olá, vi uma garça  ');
    await tester.pumpAndSettle();

    final post = api.posts.single;
    expect(post.url.path, '/api/pois/1/messages/');
    expect(post.headers['Authorization'], 'Bearer access');
    expect(jsonDecode(post.body), {'text': 'Olá, vi uma garça'});
    expect(typed(tester), isEmpty);
    expect(
      tester.getTopLeft(find.text('Olá, vi uma garça')).dy,
      lessThan(tester.getTopLeft(find.text('Older')).dy),
    );

    await tester.pumpWidget(app(poiId: null));
    await openMessages(tester);

    expect(find.text('Olá, vi uma garça'), findsOneWidget);
  });

  testWidgets('a blank message is not sent', (tester) async {
    await openMessages(tester);

    await send(tester, '  \n ');

    expect(api.posts, isEmpty);
  });

  testWidgets('tapping send again posts the message once', (tester) async {
    await openMessages(tester);
    final held = api.holdPost = Completer<void>();

    await send(tester, 'Once');
    expect(canSend(tester), isFalse);
    await tapSend(tester);
    await release(tester, held);

    expect(api.posts, hasLength(1));
    expect(find.text('Once'), findsOneWidget);
    expect(canSend(tester), isTrue);
  });

  testWidgets('two taps before a rebuild post the message once', (
    tester,
  ) async {
    await openMessages(tester);
    await tester.enterText(find.byType(TextField), 'Once');

    await api.run(() async {
      await tester.tap(find.byIcon(Icons.send));
      await tester.tap(find.byIcon(Icons.send));
      await settleRequest(tester);
    });

    expect(api.posts, hasLength(1));
  });

  testWidgets('text typed while sending is kept', (tester) async {
    await openMessages(tester);
    final held = api.holdPost = Completer<void>();

    await send(tester, 'First');
    await tester.enterText(find.byType(TextField), 'Second');
    await release(tester, held);

    expect(typed(tester), 'Second');
    expect(find.text('First'), findsOneWidget);
  });

  testWidgets('a message sent while reading is shown once', (tester) async {
    api.messages[1] = [message(1, 'Older')];
    final held = api.holdGet[1] = Completer<void>();
    await openMessages(tester, held: true);

    await send(tester, 'Quick');
    await release(tester, held);

    expect(find.text('Quick'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
  });

  testWidgets('an expired token is renewed and the message sent', (
    tester,
  ) async {
    await openMessages(tester);
    canRenew = true;
    api.unauthorized = 1;

    await send(tester, 'Renewed');
    await tester.pumpAndSettle();

    expect(renewals, 1);
    expect(find.text('Renewed'), findsOneWidget);
    expect(find.text(en.session_expired), findsNothing);
  });

  testWidgets('reading with an expired session says so, without a retry', (
    tester,
  ) async {
    api.getStatus = 401;

    await openMessages(tester);

    expect(renewals, 1);
    expect(find.text(en.session_expired), findsOneWidget);
    expect(find.text(en.retry), findsNothing);
  });

  testWidgets('an expired session is said once after reading and sending', (
    tester,
  ) async {
    api.unauthorized = 2;
    await openMessages(tester);

    api.unauthorized = 1;
    await send(tester, 'Kept');
    await tester.pumpAndSettle();

    expect(find.text(en.session_expired), findsOneWidget);
    expect(typed(tester), 'Kept');
  });

  testWidgets('another point never shows a late reading of the first', (
    tester,
  ) async {
    api.messages[1] = [message(1, 'About the first')];
    api.messages[2] = [message(2, 'About the second')];
    final held = api.holdGet[1] = Completer<void>();
    await openMessages(tester, held: true);

    await openMessages(tester, poiId: 2);
    await release(tester, held);

    expect(find.text('About the second'), findsOneWidget);
    expect(find.text('About the first'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final status in [null, 500]) {
    testWidgets('a reply ($status) after the point changed is ignored', (
      tester,
    ) async {
      await openMessages(tester);
      final held = api.holdPost = Completer<void>();
      api.postStatus = status;
      await send(tester, 'For the first');

      await openMessages(tester, poiId: 2);
      await release(tester, held);

      expect(find.text('For the first'), findsNothing);
      expect(find.text(en.poi_message_send_failed), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('closing the sheet during requests throws nothing', (
    tester,
  ) async {
    final reading = api.holdGet[1] = Completer<void>();
    final sending = api.holdPost = Completer<void>();
    await openMessages(tester, held: true);
    await send(tester, 'Bye');

    await tester.pumpWidget(app(poiId: null));
    await release(tester, reading);
    await release(tester, sending);

    expect(tester.takeException(), isNull);
  });

  testWidgets('a message is limited to 500 code points', (tester) async {
    await openMessages(tester);

    // Two code points that look like one character.
    await tester.enterText(find.byType(TextField), 'é' * 300);

    expect(typed(tester).runes, hasLength(500));
  });

  testWidgets('a long message and author name fit a narrow phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    final author = 'A' * 150;
    api.messages[1] = [message(1, 'x' * 500, author: author)];

    await tester.pumpWidget(app(textScale: 2));
    await api.run(() async {
      await tester.ensureVisible(find.text(en.messages));
      await tester.tap(find.text(en.messages));
      await settleRequest(tester);
    });

    expect(tester.getRect(find.text(author)).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });
}
