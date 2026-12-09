import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/map_imagery.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_controls.dart';

final en = lookupAppLocalizations(const Locale('en'));

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Stack(children: [child])),
);

void main() {
  testWidgets('bottom controls offer finish only once the walk started', (
    tester,
  ) async {
    var finished = 0;
    Widget controls(bool started) => app(
      TrailMapBottomControls(
        started: started,
        imagery: MapImagery.openStreetMap,
        onConditions: () {},
        onCompass: () {},
        onFinish: () => finished++,
      ),
    );

    await tester.pumpWidget(controls(false));
    expect(find.text(en.finish_trail_button), findsNothing);

    await tester.pumpWidget(controls(true));
    await tester.tap(find.text(en.finish_trail_button));
    expect(finished, 1);
  });

  testWidgets('bottom controls report conditions and compass taps', (
    tester,
  ) async {
    final taps = <String>[];
    await tester.pumpWidget(
      app(
        TrailMapBottomControls(
          started: false,
          imagery: MapImagery.openStreetMap,
          onConditions: () => taps.add('conditions'),
          onCompass: () => taps.add('compass'),
          onFinish: () {},
        ),
      ),
    );

    await tester.tap(find.byTooltip(en.condition_reports));
    await tester.tap(find.byTooltip(en.compass_open));
    expect(taps, ['conditions', 'compass']);
  });
}
