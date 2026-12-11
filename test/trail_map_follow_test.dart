import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_markers.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/trail_map_controls.dart';

import 'trail_map_history_test.dart' show location, trail, walkThen;

FlutterMap map(WidgetTester tester) =>
    tester.widget<FlutterMap>(find.byType(FlutterMap));

LatLng centre(WidgetTester tester) => map(tester).mapController!.camera.center;

int flags(WidgetTester tester) => map(tester).options.interactionOptions.flags;

void main() {
  testWidgets('the map stays centred on the walker', (tester) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      for (final longitude in [-8.4118, -8.4112]) {
        location.success({'latitude': 37.09, 'longitude': longitude});
        await settle();

        expect(centre(tester), LatLng(37.09, longitude));
      }
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('zooming is kept and cannot move the walker off centre', (
    tester,
  ) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      location.success({'latitude': 37.09, 'longitude': -8.4118});
      await settle();
      final controller = map(tester).mapController!;
      controller.move(controller.camera.center, 14);
      location.success({'latitude': 37.09, 'longitude': -8.4112});
      await settle();

      expect(controller.camera.zoom, 14);
      expect(InteractiveFlag.hasPinchZoom(flags(tester)), isTrue);
      expect(InteractiveFlag.hasDoubleTapDragZoom(flags(tester)), isTrue);
      for (final moves in [
        InteractiveFlag.drag,
        InteractiveFlag.flingAnimation,
        InteractiveFlag.pinchMove,
        InteractiveFlag.doubleTapZoom,
        InteractiveFlag.rotate,
        InteractiveFlag.scrollWheelZoom,
      ]) {
        expect(InteractiveFlag.hasFlag(flags(tester), moves), isFalse);
      }
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dragging does not take the walker off centre', (tester) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      location.success({'latitude': 37.09, 'longitude': -8.4118});
      await settle();

      await tester.dragFrom(const Offset(400, 300), const Offset(150, 100));
      await settle();

      expect(centre(tester), const LatLng(37.09, -8.4118));
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a map turned before the first position faces north again', (
    tester,
  ) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      final controller = map(tester).mapController!;
      controller.rotate(90);
      location.success({'latitude': 37.09, 'longitude': -8.4118});
      await settle();

      expect(controller.camera.rotation, 0);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an open point does not cover the walker', (tester) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      // The trail's first point.
      final poi = trail['properties']['pois']['features'].first;
      final [longitude, latitude] = poi['geometry']['coordinates'];
      location.success({'latitude': latitude, 'longitude': longitude});
      await settle();
      await settle();

      final sheetTop = tester.getTopLeft(find.byType(PoiInfoPopup)).dy;
      expect(
        tester.getCenter(find.byType(UserPositionMarker)).dy,
        lessThan(sheetTop),
      );
    });
    await tester.pumpWidget(const SizedBox());
  });

  /// Puts the walker on the trail's first point, which opens it.
  Future<void> openPoint(Future<void> Function() settle) async {
    final poi = trail['properties']['pois']['features'].first;
    final [longitude, latitude] = poi['geometry']['coordinates'];
    location.success({'latitude': latitude, 'longitude': longitude});
    await settle();
    await settle();
  }

  double headerBottom(WidgetTester tester) => tester
      .getRect(
        find.descendant(
          of: find.byType(TrailMapHeader),
          matching: find.byType(SafeArea),
        ),
      )
      .bottom;

  for (final (size, statusBar) in [
    (const Size(375, 667), 20.0),
    (const Size(390, 844), 47.0),
  ]) {
    testWidgets('an open point leaves the walker in sight at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(top: statusBar);
      addTearDown(tester.view.reset);

      await walkThen(tester, askToFinish: false, sendFixes: false, (
        settle,
      ) async {
        await openPoint(settle);

        final walker = tester.getRect(find.byType(UserPositionMarker));
        expect(walker.top, greaterThan(headerBottom(tester)));
        expect(
          walker.bottom,
          lessThan(tester.getTopLeft(find.byType(PoiInfoPopup)).dy),
        );
      });
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('zooming with a point open keeps the walker in place', (
    tester,
  ) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      await openPoint(settle);
      final controller = map(tester).mapController!;
      final zoom = controller.camera.zoom;
      final before = tester.getCenter(find.byType(UserPositionMarker));

      // Two fingers spreading on the map left above the sheet.
      final left = await tester.startGesture(
        const Offset(350, 150),
        pointer: 1,
      );
      final right = await tester.startGesture(
        const Offset(450, 150),
        pointer: 2,
      );
      for (var i = 0; i < 5; i++) {
        await left.moveBy(const Offset(-20, 0));
        await right.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 16));

      expect(controller.camera.zoom, greaterThan(zoom));
      final after = tester.getCenter(find.byType(UserPositionMarker));
      expect((after - before).distance, lessThan(1));
      await left.up();
      await right.up();
      await settle();
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('closing a point puts the walker back in the centre', (
    tester,
  ) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      await openPoint(settle);

      await tester.tap(
        find.descendant(
          of: find.byType(PoiInfoPopup),
          matching: find.byIcon(Icons.close),
        ),
      );
      await settle();
      // The map moves after the frame that closes the point.
      await settle();

      expect(
        tester.getCenter(find.byType(UserPositionMarker)).dy,
        closeTo(tester.getCenter(find.byType(FlutterMap)).dy, 1),
      );
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without a position the map moves freely', (tester) async {
    await walkThen(tester, askToFinish: false, sendFixes: false, (
      settle,
    ) async {
      expect(InteractiveFlag.hasDrag(flags(tester)), isTrue);
      expect(
        InteractiveFlag.hasFlag(flags(tester), InteractiveFlag.doubleTapZoom),
        isFalse,
      );
    });
    await tester.pumpWidget(const SizedBox());
  });
}
