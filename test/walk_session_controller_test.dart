import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/arrival_detector.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/walk_session_controller.dart';

const _lat = 37.09;
// Roughly 88 m apart, so each is out of the others' reach.
const _start = -8.4100;
const _a = -8.4110;
const _b = -8.4120;
const _away = -8.4105;

Map<String, dynamic> _trail() => {
  'id': 1,
  'geometry': {
    'coordinates': [
      for (var i = 0; i <= 10; i++) [_start - i * 0.0003, _lat],
    ],
  },
  'properties': {
    'pois': {
      'features': [
        for (final (i, longitude) in [_a, _b].indexed)
          {
            'id': 11 + i,
            'geometry': {
              'coordinates': [longitude, _lat],
            },
          },
      ],
    },
  },
};

Position _fix(double longitude, {DateTime? at}) => Position(
  latitude: _lat,
  longitude: longitude,
  timestamp: at ?? DateTime.now(),
  accuracy: 1,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// An arrival detector that answers as told.
class _Arrival extends ArrivalDetector {
  _Arrival() : super(const <LatLng>[]);
  bool arrived = false;

  @override
  bool reached(LatLng position, DateTime at) => arrived;
}

class _Harness {
  _Harness(this.notice, this.tester, {this.permitted = true}) {
    controller = WalkSessionController(
      trail: trail,
      walks: WalkStore(refreshToken: () async => true),
      arrival: arrival,
      holdExpiry: () => holds++,
      releaseExpiry: () => releases++,
      settingsFor: ({required background}) {
        settings.add(background);
        return const LocationSettings();
      },
      noticeFor: () => notice,
      onCompleted: completed.add,
      closeCompass: () => compassClosed++,
      ensurePermission: () async => permitted,
      askNotification: () async {},
      positions: (_) => (positions = StreamController<Position>()).stream,
      inBackground: () => background,
    );
  }

  final WalkSaveNotice notice;
  final WidgetTester tester;
  final bool permitted;
  bool background = false;
  final trail = _trail();
  final arrival = _Arrival();
  late final WalkSessionController controller;
  late StreamController<Position> positions;
  final settings = <bool>[];
  final completed = <Walk>[];
  var holds = 0;
  var releases = 0;
  var compassClosed = 0;

  Future<void> saved() async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> fix(double longitude) async {
    positions.add(_fix(longitude));
    await tester.pump();
  }
}

void main() {
  late WalkSaveNotice notice;

  Future<_Harness> harness(
    WidgetTester tester, {
    bool permitted = true,
    bool started = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              notice = WalkSaveNotice.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final h = _Harness(notice, tester, permitted: permitted);
    addTearDown(h.controller.dispose);
    if (started) await h.controller.start();
    return h;
  }

  testWidgets('holds the session from the start and releases it at the end', (
    tester,
  ) async {
    final h = await harness(tester);
    expect(h.holds, 1);
    expect(h.releases, 0);

    h.controller.dispose();
    expect(h.releases, 1);
  });

  testWidgets('does not release a session that never started', (tester) async {
    final h = await harness(tester, started: false);
    h.controller.dispose();

    expect(h.holds, 0);
    expect(h.releases, 0);
  });

  testWidgets('does not track without location permission', (tester) async {
    final h = await harness(tester, permitted: false);

    expect(h.settings, isEmpty);
    expect(h.controller.started, isTrue);
  });

  testWidgets('counts the distance between fixes', (tester) async {
    final h = await harness(tester);
    await h.fix(_start);
    expect(h.controller.distanceKm, 0);

    await h.fix(_start - 0.0003);
    expect(h.controller.distanceKm, closeTo(0.027, 0.003));
    expect(h.controller.userLocation, LatLng(_lat, _start - 0.0003));
  });

  testWidgets('updates its listeners every second while walking', (
    tester,
  ) async {
    final h = await harness(tester);
    var ticks = 0;
    h.controller.addListener(() => ticks++);
    await tester.pump(const Duration(seconds: 3));

    expect(ticks, 3);
  });

  testWidgets('reaching a point reveals it, opens it and marks it visited', (
    tester,
  ) async {
    final h = await harness(tester);
    await h.fix(_a);

    final c = h.controller;
    expect(c.furthestPoiIndex, 0);
    expect(c.activePoi, same(c.pois[0]));
    expect(c.poiPopupVisible, isTrue);
    expect(c.visitedPoiIds, {11});

    await h.fix(_b);
    expect(c.furthestPoiIndex, 1);
    expect(c.activePoi, same(c.pois[1]));
    expect(c.visitedPoiIds, {11, 12});
  });

  testWidgets('a missed point does not stall the reveal', (tester) async {
    final h = await harness(tester);
    await h.fix(_b);

    expect(h.controller.furthestPoiIndex, 1);
  });

  testWidgets('a point closed by hand stays closed while near it', (
    tester,
  ) async {
    final h = await harness(tester);
    await h.fix(_a);
    h.controller.dismissPoi();
    expect(h.controller.poiPopupVisible, isFalse);

    await h.fix(_a);
    expect(h.controller.poiPopupVisible, isFalse);

    // Leaving and coming back opens it again.
    await h.fix(_away + 0.01);
    await h.fix(_a);
    expect(h.controller.poiPopupVisible, isTrue);
  });

  testWidgets('walking away hides the open point', (tester) async {
    final h = await harness(tester);
    await h.fix(_a);
    await h.fix(_away + 0.01);

    expect(h.controller.poiPopupVisible, isFalse);
    expect(h.controller.activePoi, isNull);
  });

  testWidgets('a point reached under the compass closes it and opens the '
      'point', (tester) async {
    final h = await harness(tester);
    h.controller.compassOpened();
    await h.fix(_a);

    expect(h.compassClosed, 1);
    expect(h.controller.activePoi, same(h.controller.pois[0]));

    // The same point, already reached, no longer closes it.
    await h.fix(_a);
    expect(h.compassClosed, 1);
  });

  testWidgets('the compass points at the first point, then at the next '
      'one after the furthest', (tester) async {
    final h = await harness(tester);
    await h.fix(_start);
    expect(h.controller.compassTarget.value.next?.letter, 'A');

    await h.fix(_a);
    expect(h.controller.compassTarget.value.next?.letter, 'B');
  });

  testWidgets('ends the walk once, saving what was walked', (tester) async {
    final h = await harness(tester);
    await h.fix(_a);

    final walk = await tester.runAsync(
      () => h.controller.endWalk(completed: false),
    );
    expect(walk!.completed, isFalse);
    expect(walk.trailId, 1);
    expect(walk.visitedPoiIds, [11]);
    expect(h.controller.walkEnded, isTrue);

    expect(
      await tester.runAsync(() => h.controller.endWalk(completed: false)),
      isNull,
    );
  });

  testWidgets('a completed walk is reported when the app is open', (
    tester,
  ) async {
    final h = await harness(tester);
    h.arrival.arrived = true;
    await h.fix(_a);
    await h.saved();

    expect(h.completed, hasLength(1));
    expect(h.completed.single.completed, isTrue);
    expect(h.controller.takeCompletedInBackground(), isNull);
  });

  testWidgets('a walk completed in the background waits to be taken once', (
    tester,
  ) async {
    final h = await harness(tester);
    h.background = true;
    h.arrival.arrived = true;
    await h.fix(_a);
    await h.saved();

    expect(h.completed, isEmpty);
    final walk = h.controller.takeCompletedInBackground();
    expect(walk?.completed, isTrue);
    expect(h.controller.takeCompletedInBackground(), isNull);
  });

  testWidgets('a clock behind the start cannot end the walk before it began', (
    tester,
  ) async {
    final h = await harness(tester);
    h.arrival.arrived = true;
    h.positions.add(_fix(_a, at: DateTime(2000)));
    await h.saved();

    final walk = h.completed.single;
    expect(walk.endedAt, walk.startedAt);
  });

  testWidgets('a refused background stream falls back to the foreground', (
    tester,
  ) async {
    final h = await harness(tester);
    expect(h.settings, [true]);

    h.positions.addError(const PermissionDeniedException('refused'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(h.settings, [true, false]);

    // Any other error keeps the stream as it is.
    h.positions.addError(Exception('transient'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(h.settings, [true, false]);
  });

  testWidgets('nothing is tracked after the walk ended', (tester) async {
    final h = await harness(tester);
    await tester.runAsync(() => h.controller.endWalk(completed: false));
    final before = h.settings.length;

    h.positions.addError(const PermissionDeniedException('refused'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(h.settings.length, before);
  });

  testWidgets('releases the session exactly once', (tester) async {
    final h = await harness(tester);
    h.controller.dispose();
    h.controller.dispose();

    expect(h.releases, 1);
  });

  testWidgets('a refusal on the foreground stream does not fall back again', (
    tester,
  ) async {
    final h = await harness(tester);
    h.positions.addError(const PermissionDeniedException('refused'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(h.settings, [true, false]);

    h.positions.addError(const PermissionDeniedException('refused'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(h.settings, [true, false]);
  });

  testWidgets('a walk finishing after dispose is not reported', (tester) async {
    final h = await harness(tester);
    h.arrival.arrived = true;
    h.positions.add(_fix(_a));
    await tester.pump();
    h.controller.dispose();
    await h.saved();

    expect(h.completed, isEmpty);
  });
}
