import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_attribution.dart';

import 'trail_map_history_test.dart' show location;
import 'trail_map_redesign_test.dart' hide main;

const withKey = 'ARCGIS_API_KEY=test-key';

Text creditText(WidgetTester tester) => tester.widget<Text>(
  find.descendant(of: find.byType(MapAttribution), matching: find.byType(Text)),
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  testWidgets('the credit is one line until tapped, then shows every name', (
    tester,
  ) async {
    await started(tester, env: withKey, (_) async {
      expect(creditText(tester).maxLines, 1);
      expect(creditText(tester).data, startsWith('Powered by Esri · '));

      await tester.tap(find.byType(MapAttribution));
      await tester.pump();
      expect(creditText(tester).maxLines, isNull);

      await tester.tap(find.byType(MapAttribution));
      await tester.pump();
      expect(creditText(tester).maxLines, 1);
    });
  });

  testWidgets('while walking the credit sits just above the finish button', (
    tester,
  ) async {
    await started(tester, env: withKey, (_) async {
      expect(find.byType(MapAttribution), findsOneWidget);
      final credit = tester.getRect(find.byType(MapAttribution));
      final button = tester.getRect(find.text(en.finish_trail_button));

      expect(credit.bottom, lessThan(button.top));
      expect(button.top - credit.bottom, lessThan(40));
    });
  });

  testWidgets('an open point does not cover the credit', (tester) async {
    await started(tester, env: withKey, (settle) async {
      location.success({'latitude': 37.09, 'longitude': -8.42});
      await settle();
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final sheetTop = tester.getRect(find.byType(PoiInfoPopup)).top;
      final credits = find.byType(MapAttribution).evaluate();
      expect(
        credits.map(
          (e) => tester.getRect(find.byWidget(e.widget)).bottom <= sheetTop,
        ),
        contains(true),
      );
    });
  });

  testWidgets('before the walk the credit stays clear of the start question', (
    tester,
  ) async {
    await atTheStartQuestion(tester, (_) async {
      expect(find.byType(MapAttribution), findsOneWidget);
      expect(
        tester.getRect(find.byType(MapAttribution)).bottom,
        lessThan(tester.getRect(find.byType(BottomSheet)).top),
      );
    });
    await tester.pumpWidget(const SizedBox());
  });
}
