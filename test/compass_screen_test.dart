import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/compass/components/compass_dial.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_screen.dart';
import 'package:walk_algarve_app/models/compass_target.dart';
import 'package:walk_algarve_app/views/screens/compass/helpers/heading_source.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

class FakeHeadingSource implements HeadingSource {
  final controller = StreamController<double?>.broadcast();

  @override
  Stream<double?> headings() => controller.stream;
}

const here = LatLng(37.09, -8.41);

// About 890 m due west of [here].
final cliffs = CompassPoint.tryFrom(
  letter: 'B',
  poi: {
    'id': 12,
    'geometry': {
      'coordinates': [-8.42, 37.09],
    },
    'properties': {
      'name': 'Cliffs',
      'translations': <dynamic>[
        {'language': 'pt', 'name': 'Falésias'},
      ],
    },
  },
)!;

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  late FakeHeadingSource source;
  late ValueNotifier<CompassTarget> target;

  setUp(() {
    source = FakeHeadingSource();
    target = ValueNotifier(CompassTarget(position: here, next: cliffs));
  });

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    ThemeData? theme,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CompassScreen(target: target, headingSource: source),
    ),
  );

  Future<void> turn(WidgetTester tester, double? degrees) async {
    source.controller.add(degrees);
    await tester.pump();
    await tester.pump();
  }

  Future<void> lifecycle(
    WidgetTester tester,
    List<AppLifecycleState> states,
  ) async {
    for (final state in states) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
  }

  CompassDial dial(WidgetTester tester) =>
      tester.widget(find.byType(CompassDial));

  testWidgets('shows the heading, next point and coordinates', (tester) async {
    await open(tester);
    await turn(tester, 250);

    expect(find.text(en.compass_title), findsOneWidget);
    expect(find.text('250°'), findsOneWidget);
    expect(find.text('West-southwest (WSW)'), findsOneWidget);
    expect(find.text(en.compass_next_point), findsOneWidget);
    expect(find.text('Cliffs'), findsOneWidget);
    expect(find.text('888 m'), findsOneWidget);
    expect(find.text(en.compass_straight_line), findsOneWidget);
    expect(find.text('37.0900° N · 8.4100° W'), findsOneWidget);
    expect(dial(tester).heading, 250);
    expect(dial(tester).bearing, closeTo(270, 0.1));
    expect(dial(tester).letter, 'B');
    expect(dial(tester).cardinals, ['N', 'E', 'S', 'W']);
  });

  testWidgets('is shown in Portuguese', (tester) async {
    await open(tester, locale: const Locale('pt'));
    await turn(tester, 250);

    expect(find.text(pt.compass_title), findsOneWidget);
    expect(find.text('Oeste-sudoeste (OSO)'), findsOneWidget);
    expect(find.text('Falésias'), findsOneWidget);
    expect(find.text(pt.compass_next_point), findsOneWidget);
    expect(find.text(pt.compass_straight_line), findsOneWidget);
    expect(find.text('37,0900° N · 8,4100° O'), findsOneWidget);
    expect(dial(tester).cardinals, ['N', 'E', 'S', 'O']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows the heading across north', (tester) async {
    await open(tester);
    await turn(tester, 359.6);
    expect(find.text('0°'), findsOneWidget);
    expect(find.text('North (N)'), findsOneWidget);

    await turn(tester, -90);
    expect(find.text('270°'), findsOneWidget);
    expect(find.text('West (W)'), findsOneWidget);
  });

  testWidgets('follows the position and the next point', (tester) async {
    await open(tester);
    await turn(tester, 0);

    target.value = CompassTarget(
      position: const LatLng(37.09, -8.419),
      next: cliffs,
    );
    await tester.pump();

    expect(find.text('89 m'), findsOneWidget);
    expect(find.text('37.0900° N · 8.4190° W'), findsOneWidget);
  });

  testWidgets('hides the point row when no points are left', (tester) async {
    target.value = const CompassTarget(position: here);
    await open(tester);
    await turn(tester, 10);

    expect(find.text(en.compass_next_point), findsNothing);
    expect(find.text(en.compass_your_coordinates), findsOneWidget);
    expect(dial(tester).bearing, isNull);
  });

  testWidgets('without a position names the point but no distance', (
    tester,
  ) async {
    target.value = CompassTarget(next: cliffs);
    await open(tester);
    await turn(tester, 10);

    expect(find.text('Cliffs'), findsOneWidget);
    expect(find.text(en.compass_straight_line), findsNothing);
    expect(find.text(en.compass_no_location), findsOneWidget);
    expect(dial(tester).bearing, isNull);
  });

  for (final (way, fail) in <(String, void Function(FakeHeadingSource))>[
    ('a null heading', (source) => source.controller.add(null)),
    ('an error', (source) => source.controller.addError('no sensor')),
    ('silence', (_) {}),
  ]) {
    testWidgets('says there is no compass after $way', (tester) async {
      await open(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      fail(source);
      await tester.pump(CompassScreen.sensorTimeout);
      await tester.pump();

      expect(find.text(en.compass_unavailable), findsOneWidget);
      expect(find.byType(CompassDial), findsNothing);
      expect(find.text('888 m'), findsOneWidget);
      expect(find.text('37.0900° N · 8.4100° W'), findsOneWidget);
    });
  }

  testWidgets('a late heading replaces the message', (tester) async {
    await open(tester);
    await tester.pump(CompassScreen.sensorTimeout);
    await turn(tester, 90);

    expect(find.text(en.compass_unavailable), findsNothing);
    expect(find.text('90°'), findsOneWidget);
  });

  testWidgets('stops listening once closed', (tester) async {
    await open(tester);
    expect(source.controller.hasListener, isTrue);

    await tester.pumpWidget(const SizedBox());

    expect(source.controller.hasListener, isFalse);
  });

  testWidgets('describes the dial to screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await turn(tester, 250);

    expect(
      find.bySemanticsLabel(
        '${en.compass_dial_label(250, 'West-southwest')} '
        '${en.compass_dial_point_label('B', 270)}',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the message about a missing compass is a live region', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await tester.pump(CompassScreen.sensorTimeout);
    await tester.pump();

    expect(
      tester.getSemantics(find.text(en.compass_unavailable)),
      isSemantics(isLiveRegion: true),
    );

    target.value = const CompassTarget();
    await tester.pump();
    expect(
      tester.getSemantics(find.text(en.compass_needs_location)),
      isSemantics(isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('the dial is read aloud in steps of five degrees', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);

    String spoken(int degrees, String name) =>
        '${en.compass_dial_label(degrees, name)} '
        '${en.compass_dial_point_label('B', 270)}';

    await turn(tester, 252);
    expect(
      find.bySemanticsLabel(spoken(250, 'West-southwest')),
      findsOneWidget,
    );
    await turn(tester, 253);
    expect(
      find.bySemanticsLabel(spoken(255, 'West-southwest')),
      findsOneWidget,
    );
    await turn(tester, 359);
    expect(find.bySemanticsLabel(spoken(0, 'North')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the heading text is not read twice', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await turn(tester, 252);

    expect(find.bySemanticsLabel('252°'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('West-southwest \\(WSW\\)')),
      findsNothing,
    );
    expect(find.text('252°'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a long Portuguese name at twice the text size fits', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    target.value = CompassTarget(
      position: here,
      next: CompassPoint.tryFrom(
        letter: 'C',
        poi: {
          'geometry': {
            'coordinates': [-8.5, 37.2],
          },
          'properties': {
            'name': 'Miradouro da Senhora da Rocha e Gruta do Algar Seco',
          },
        },
      ),
    );
    await open(tester, locale: const Locale('pt'));
    await turn(tester, 250);
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(
      find.text('Miradouro da Senhora da Rocha e Gruta do Algar Seco'),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Gruta do Algar Seco'), findsOneWidget);
    expect(find.textContaining('km'), findsOneWidget);
  });

  testWidgets('the unavailable message at twice the text size fits', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    target.value = const CompassTarget();
    await open(tester, locale: const Locale('pt'));
    await tester.pump(CompassScreen.sensorTimeout);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text(pt.compass_needs_location), findsOneWidget);
  });

  testWidgets('a narrow phone with large text does not overflow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await open(tester, locale: const Locale('pt'), theme: AppTheme.dark);
    await turn(tester, 250);

    expect(tester.takeException(), isNull);
  });

  for (final (locale, translations) in [('en', en), ('pt', pt)]) {
    testWidgets('with neither heading nor location asks for it ($locale)', (
      tester,
    ) async {
      target.value = CompassTarget(next: cliffs);
      await open(tester, locale: Locale(locale));
      await tester.pump(CompassScreen.sensorTimeout);
      await tester.pump();

      expect(find.text(translations.compass_needs_location), findsOneWidget);
      expect(find.text(translations.compass_unavailable), findsNothing);

      target.value = CompassTarget(position: here, next: cliffs);
      await tester.pump();

      expect(find.text(translations.compass_needs_location), findsNothing);
      expect(find.text(translations.compass_unavailable), findsOneWidget);
    });
  }

  for (final away in [AppLifecycleState.hidden, AppLifecycleState.paused]) {
    testWidgets('stops reading while ${away.name} and restarts', (
      tester,
    ) async {
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await open(tester);
      await turn(tester, 90);

      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        if (away == AppLifecycleState.paused) away,
      ]);
      expect(source.controller.hasListener, isFalse);

      await lifecycle(tester, [
        if (away == AppLifecycleState.paused) AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      expect(source.controller.hasListener, isTrue);
      await turn(tester, 180);
      expect(find.text('180°'), findsOneWidget);
    });
  }

  testWidgets('keeps the last heading on return until a new one comes', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await open(tester);
    await turn(tester, 90);
    await lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);

    expect(find.text('90°'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await turn(tester, 100);
    expect(find.text('100°'), findsOneWidget);
  });

  testWidgets('readings that stop leave no stale heading', (tester) async {
    await open(tester);
    await turn(tester, 90);

    await tester.pump(CompassScreen.staleAfter);
    await tester.pump();

    expect(find.text(en.compass_unavailable), findsOneWidget);
    expect(find.byType(CompassDial), findsNothing);

    await turn(tester, 95);
    expect(find.text('95°'), findsOneWidget);
    expect(find.text(en.compass_unavailable), findsNothing);
  });

  testWidgets('every reading keeps the watchdog waiting', (tester) async {
    await open(tester);
    for (var i = 0; i < 3; i++) {
      await turn(tester, 90.0 + i);
      await tester.pump(CompassScreen.staleAfter - const Duration(seconds: 1));
    }

    expect(find.text('92°'), findsOneWidget);
    expect(find.text(en.compass_unavailable), findsNothing);
  });

  testWidgets('keeps reading while only inactive', (tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await open(tester);

    await lifecycle(tester, [AppLifecycleState.inactive]);

    expect(source.controller.hasListener, isTrue);
  });

  testWidgets('the sensor timeout starts again on return', (tester) async {
    await open(tester);
    await lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]);
    await tester.pump(CompassScreen.sensorTimeout);
    await lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);

    expect(find.text(en.compass_unavailable), findsNothing);
    await tester.pump(CompassScreen.sensorTimeout);
    await tester.pump();
    expect(find.text(en.compass_unavailable), findsOneWidget);
  });

  testWidgets('holds portrait while open and then lets go', (tester) async {
    final orientations = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        orientations.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await open(tester);
    expect(orientations, [
      ['DeviceOrientation.portraitUp'],
    ]);

    await tester.pumpWidget(const SizedBox());
    expect(orientations.last, isEmpty);
  });

  group('the device heading', () {
    void mockSensor(WidgetTester tester, List<Object?> sent) {
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('hemanthraj/flutter_compass'),
        MockStreamHandler.inline(
          onListen: (_, sink) {
            for (final heading in sent) {
              sink.success(
                heading == null ? null : <double>[heading as double, 0, -1],
              );
            }
          },
        ),
      );
    }

    Future<List<double?>> read(WidgetTester tester, List<Object?> sent) async {
      mockSensor(tester, sent);
      final read = <double?>[];
      final subscription = const DeviceHeadingSource().headings().listen(
        read.add,
      );
      await tester.pump();
      unawaited(subscription.cancel());
      await tester.pump();
      return read;
    }

    testWidgets('ignores readings of exactly zero', (tester) async {
      expect(await read(tester, [0.0, 0.01, 0.0, 359.9]), [0.01, 359.9]);
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('a sensor stuck on zero is no compass', (tester) async {
      mockSensor(tester, [0.0, 0.0]);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CompassScreen(target: target),
        ),
      );
      await tester.pump(CompassScreen.sensorTimeout);
      await tester.pump();

      expect(find.text(en.compass_unavailable), findsOneWidget);
      expect(find.byType(CompassDial), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('drops the value iOS sends without a location', (tester) async {
      expect(await read(tester, [-1.0, 120.0]), [120.0]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('keeps negative degrees on Android', (tester) async {
      expect(await read(tester, [-1.0, null]), [-1.0, null]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
