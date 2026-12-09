import 'dart:async';
import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/services/location_access.dart';
import 'package:walk_algarve_app/models/compass_target.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/arrival_detector.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/tracking_notification_permission.dart';
import 'package:walk_algarve_app/utils/trail_path.dart';

typedef WalkSaveNoticeSource = WalkSaveNotice Function();

/// The state of a walk in progress: position, distance, time, the points
/// reached and shown, and saving the walk when it ends.
///
/// Knows nothing of routes or dialogs; the screen reacts to what it reports.
class WalkSessionController extends ChangeNotifier {
  WalkSessionController({
    required this.trail,
    required this.walks,
    required this.holdExpiry,
    required this.releaseExpiry,
    required this.settingsFor,
    required this.noticeFor,
    required this.onCompleted,
    required this.closeCompass,
    ArrivalDetector? arrival,
    Future<bool> Function()? ensurePermission,
    Future<void> Function()? askNotification,
    Stream<Position> Function(LocationSettings)? positions,
    bool Function()? inBackground,
  }) : pois = extractPois(trail),
       _arrival = arrival ?? ArrivalDetector(extractPath(trail)),
       _ensurePermission = ensurePermission ?? ensureLocationPermission,
       _askNotification = askNotification ?? askToShowTrackingNotification,
       _positions =
           positions ??
           ((settings) =>
               Geolocator.getPositionStream(locationSettings: settings)),
       _inBackground = inBackground ?? appInBackground;

  final dynamic trail;
  final WalkStore walks;
  final List<dynamic> pois;
  final void Function() holdExpiry;
  final void Function() releaseExpiry;

  /// Location settings for tracking in the background or only in the open app.
  final LocationSettings Function({required bool background}) settingsFor;

  /// Taken as a walk ends, while the context to tell the user with still exists.
  final WalkSaveNoticeSource noticeFor;

  /// A walk reached its end with the app open.
  final void Function(Walk walk) onCompleted;

  /// Leaves the compass, which a newly reached point makes pointless.
  final VoidCallback closeCompass;

  final ArrivalDetector _arrival;
  final Future<bool> Function() _ensurePermission;
  final Future<void> Function() _askNotification;
  final Stream<Position> Function(LocationSettings) _positions;
  final bool Function() _inBackground;

  StreamSubscription<Position>? _positionStream;
  Timer? _elapsedTimer;
  bool _disposed = false;

  /// Set by the screen while the compass is on top of the map.
  bool _compassOpen = false;
  bool get compassOpen => _compassOpen;

  void compassOpened() => _compassOpen = true;
  void compassClosed() => _compassOpen = false;

  bool _started = false;
  bool get started => _started;
  bool _walkEnded = false;
  bool get walkEnded => _walkEnded;
  DateTime? _startedAt;
  DateTime? get startedAt => _startedAt;
  Duration _elapsed = Duration.zero;
  Duration get elapsed => _elapsed;
  double _distanceKm = 0;
  double get distanceKm => _distanceKm;
  LatLng? _userLocation;
  LatLng? get userLocation => _userLocation;
  LatLng? _lastKnownPosition;

  int _furthestPoiIndex = 0;
  int get furthestPoiIndex => _furthestPoiIndex;
  // Every point reached, as the furthest alone does not tell a missed one.
  final Set<dynamic> _reachedPois = {};
  final Set<int> _visitedPoiIds = {};
  Set<int> get visitedPoiIds => UnmodifiableSetView(_visitedPoiIds);

  dynamic _activePoi;
  dynamic get activePoi => _activePoi;
  bool _poiPopupVisible = false;
  bool get poiPopupVisible => _poiPopupVisible;
  // Closed by hand: not reopened by itself while the user stays near.
  final Set<dynamic> _dismissedPois = {};

  // Followed by the compass, which has no location stream of its own.
  final compassTarget = ValueNotifier(const CompassTarget());

  // A walk completed while the app was away, shown once the user is back.
  Walk? _completedInBackground;

  /// The walk finished while the app was away, handed over once.
  Walk? takeCompletedInBackground() {
    final walk = _completedInBackground;
    _completedInBackground = null;
    return walk;
  }

  Future<void> start() async {
    holdExpiry();
    _started = true;
    _startedAt = DateTime.now();
    notifyListeners();

    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsed = DateTime.now().difference(startedAt!);
      notifyListeners();
    });

    await _enableLocationTracking();
  }

  Future<void> _enableLocationTracking() async {
    try {
      if (!await _ensurePermission()) return;

      await _askNotification();
      if (_disposed || walkEnded) return;
      _listenToPositions(background: true);
    } catch (e) {
      DebugLogger.error("TrailMap", "Erro no tracking", e);
    }
  }

  /// Background tracking may be refused or revoked; keep tracking while the
  /// app is open, without bothering the user.
  Future<void> _fallBackToForeground() async {
    final refused = _positionStream;
    if (refused == null) return;
    _positionStream = null;
    // The plugin reuses its stream until it is cancelled, so wait for that.
    await refused.cancel();
    _listenToPositions(background: false);
  }

  void _listenToPositions({required bool background}) {
    if (_disposed || walkEnded) return;

    _positionStream = _positions(settingsFor(background: background)).listen(
      _onPosition,
      onError: (Object error) {
        DebugLogger.error("TrailMap", "Location stream", error);
        // Other errors are transient: the stream keeps delivering after them.
        if (background && error is PermissionDeniedException) {
          _fallBackToForeground();
        }
      },
    );
  }

  void _onPosition(Position pos) {
    final user = LatLng(pos.latitude, pos.longitude);

    final last = _lastKnownPosition;
    if (last != null) {
      final meters = Geolocator.distanceBetween(
        last.latitude,
        last.longitude,
        user.latitude,
        user.longitude,
      );
      _distanceKm += meters / 1000;
    }
    _userLocation = user;
    _lastKnownPosition = user;
    notifyListeners();

    _showNearbyPoi(user);
    updateCompass();

    // Checked last, so a point at the end counts as visited.
    // A clock that is behind must not end a walk before it started.
    final fixedAt = pos.timestamp.isBefore(startedAt!)
        ? startedAt!
        : pos.timestamp;
    if (_arrival.reached(user, fixedAt)) _completeWalk(endedAt: fixedAt);
  }

  void _showNearbyPoi(LatLng user) {
    final near = pois.where((poi) => isUserNearPoi(user, poi)).toList();
    _dismissedPois.retainAll(near);
    _revealUpTo(near);

    if (near.isNotEmpty) {
      final poiId = near.first['id'];
      if (poiId != null) _visitedPoiIds.add(poiId);
    }

    // A point reached under the compass could be left behind unseen.
    final newlyReached = near.where(_reachedPois.add).toList();
    if (compassOpen && newlyReached.isNotEmpty) {
      closeCompass();
      openPoi(newlyReached.last);
      return;
    }

    // Switching away would lose what the user is doing on the open point.
    if (poiPopupVisible && near.contains(activePoi)) return;

    final poi = near.where((p) => !_dismissedPois.contains(p)).firstOrNull;
    if (poi != null) {
      openPoi(poi);
    } else if (poiPopupVisible) {
      hidePoi();
    }
  }

  // The furthest point rather than the next one, so a missed point cannot stall it.
  void _revealUpTo(List<dynamic> near) {
    if (near.isEmpty) return;
    final reached = pois.indexOf(near.last);
    if (reached > furthestPoiIndex) {
      _furthestPoiIndex = reached;
      notifyListeners();
    }
  }

  void updateCompass() {
    // The last point revealed on the map, or the first before any is reached.
    compassTarget.value = compassTargetFor(
      current: compassTarget.value,
      position: userLocation,
      pois: pois,
      firstIndex: _reachedPois.isEmpty ? 0 : furthestPoiIndex + 1,
      letterOf: poiLetter,
    );
  }

  void openPoi(dynamic poi) {
    _dismissedPois.remove(poi);
    _activePoi = poi;
    _poiPopupVisible = true;
    notifyListeners();
  }

  void hidePoi() {
    _poiPopupVisible = false;
    _activePoi = null;
    notifyListeners();
  }

  void dismissPoi() {
    _dismissedPois.add(activePoi);
    hidePoi();
  }

  Future<void> _completeWalk({required DateTime endedAt}) async {
    final walk = await endWalk(completed: true, endedAt: endedAt);
    if (walk == null || _disposed) return;

    if (_inBackground()) {
      _completedInBackground = walk;
      return;
    }
    onCompleted(walk);
  }

  /// Stops tracking and saves the walk. Null if it had already ended.
  Future<Walk?> endWalk({required bool completed, DateTime? endedAt}) async {
    if (walkEnded) return null;
    _walkEnded = true;

    // Taken now, as the map may be gone by the time there is something to say.
    final notice = noticeFor();
    final walk = Walk(
      trailId: trail['id'],
      startedAt: startedAt!,
      endedAt: endedAt ?? DateTime.now(),
      distanceKm: distanceKm,
      visitedPoiIds: {..._visitedPoiIds},
      completed: completed,
    );

    await _positionStream?.cancel();
    _elapsedTimer?.cancel();

    final stored = await walks.add(walk);
    // Not awaited, so a slow connection doesn't hold the user on the map.
    unawaited(notice.send(walks, walk, stored: stored));
    return walk;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _positionStream?.cancel();
    _elapsedTimer?.cancel();
    compassTarget.dispose();
    if (started) releaseExpiry();
    DebugLogger.info("TrailMap", "Location stream cancelado");
    super.dispose();
  }
}
