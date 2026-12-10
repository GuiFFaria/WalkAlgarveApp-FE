import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/achievements/achievements_screen.dart';
import 'package:walk_algarve_app/views/screens/achievements/components/badges_section.dart';
import 'package:walk_algarve_app/views/screens/points_history/points_history_screen.dart';

import 'achievements_support.dart';

const indicator = 48.0;
const height = 500.0;

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': 'token',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
  });

  for (final (name, screen, last) in [
    ('achievements', const AchievementsScreen(), find.byType(BadgesSection)),
    (
      'points history',
      const PointsHistoryScreen(),
      find.text(en.points_footer_note),
    ),
  ]) {
    testWidgets('$name scrolls its last item above the home indicator', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(400, height)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(bottom: indicator);
      addTearDown(tester.view.reset);

      await withApi(api(), () async {
        await pumpScreen(tester, screen);
        await settle(tester);
      });
      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await tester.pumpAndSettle();

      expect(
        tester.getRect(last).bottom,
        lessThanOrEqualTo(height - indicator),
      );
    });
  }
}
