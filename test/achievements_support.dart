import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

const _channel = MethodChannel('dev.fluttercommunity.plus/connectivity');

void connect(bool online) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        _channel,
        (_) async => [online ? 'wifi' : 'none'],
      );
}

/// The reply of the API, recorded in test/fixtures.
Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

/// A copy of the achievements reply with [track]'s [tier] unlocked.
Map<String, dynamic> withUnlocked(
  Map<String, dynamic> reply,
  String track,
  String tier,
) {
  final copy = jsonDecode(jsonEncode(reply)) as Map<String, dynamic>;
  for (final badge in copy['badges'] as List) {
    if (badge['track'] == track && badge['tier'] == tier) {
      badge['unlocked_at'] = '2026-04-01T12:00:00Z';
    }
  }
  return copy;
}

typedef Handler = Future<http.Response> Function(http.Request request);

/// Answers the achievements with [achievements] and the points ledger with the
/// page its `before` cursor asks for.
Handler api({
  Map<String, dynamic>? achievements,
  Map<int?, Map<String, dynamic>>? pages,
  int status = 200,
  List<http.Request>? requests,
}) => (request) async {
  requests?.add(request);
  if (status != 200) return http.Response('{"detail":"no"}', status);
  if (request.url.path.endsWith('/user/achievements/')) {
    return http.Response(
      jsonEncode(achievements ?? fixture('achievements_response')),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
  final before = int.tryParse(request.url.queryParameters['before'] ?? '');
  final page = (pages ?? {null: fixture('points_response')})[before];
  return http.Response(
    jsonEncode(page ?? {'results': [], 'next_before': null}),
    200,
  );
};

Future<T> withApi<T>(Handler handler, Future<T> Function() body) =>
    http.runWithClient(body, () => MockClient(handler));

/// Pumps [screen] with the providers the app gives it.
Future<AchievementsProvider> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Locale locale = const Locale('en'),
}) async {
  final auth = AuthProvider();
  final provider = AchievementsProvider(
    refreshToken: auth.tryRefreshAccessToken,
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: provider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  return provider;
}

/// Lets a reply that completes outside the test's fake clock arrive.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}
