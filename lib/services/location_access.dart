import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

/// Whether the app may read the position, asking the user if it hasn't been
/// decided yet.
Future<bool> ensureLocationPermission() async {
  if (!await Geolocator.isLocationServiceEnabled()) return false;

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  return permission != LocationPermission.denied &&
      permission != LocationPermission.deniedForever;
}

bool appInBackground() {
  final state = WidgetsBinding.instance.lifecycleState;
  return state == AppLifecycleState.paused ||
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.detached;
}
