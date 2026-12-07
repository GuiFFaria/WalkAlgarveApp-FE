import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// Where the top of the phone points, in degrees clockwise from north. Null
/// when the phone cannot tell.
abstract interface class HeadingSource {
  Stream<double?> headings();
}

class DeviceHeadingSource implements HeadingSource {
  const DeviceHeadingSource();

  @override
  Stream<double?> headings() {
    final events = FlutterCompass.events;
    if (events == null) return Stream.value(null);
    final onIos = defaultTargetPlatform == TargetPlatform.iOS;
    // Not readings, on purpose: without a magnetometer Android computes a
    // heading from zeros and reports exactly 0.0, which a real sensor virtually
    // never does; iOS reports -1 while it lacks a location for true north.
    return events
        .map((event) => event.heading)
        .where((heading) => heading != 0 && !(onIos && heading == -1));
  }
}
