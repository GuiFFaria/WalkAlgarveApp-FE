import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/poi_info_popup/poi_info_popup.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/offline_tile_provider.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/tile_grid.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_screen.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_target.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/trail_conditions_screen.dart';
import 'arrival_detector.dart';
import 'map_attribution.dart';
import 'map_imagery.dart';
import 'map_markers.dart';
import 'map_round_button.dart';
import 'map_style.dart';
import 'start_trail_sheet.dart';
import 'stop_walk_sheet.dart';
import 'tile_failures.dart';
import 'tracking_notification_permission.dart';
import 'tracking_settings.dart';
import 'trail_header_card.dart';
import 'trail_map_screen.functions.dart';

class TrailMapScreen extends StatefulWidget {
  final dynamic trail;

  const TrailMapScreen({super.key, required this.trail});

  @override
  State<TrailMapScreen> createState() => _TrailMapScreenState();
}

class _TrailMapScreenState extends State<TrailMapScreen>
    with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  late final OfflineMap? _offline = _findOfflineMap();
  late final OfflineTileProvider? _offlineTiles = _offline == null
      ? null
      : OfflineTileProvider(_offline.directory);
  late MapImagery _imagery = _offline == null
      ? MapImagery.fromEnvironment()
      : MapImagery.dgt;
  final TileFailures _tileFailures = TileFailures();

  int _furthestPoiIndex = 0;
  // Followed by the compass, which has no location stream of its own.
  final _compassTarget = ValueNotifier(const CompassTarget());
  bool _compassOpen = false;
  // Every point reached, as the furthest alone does not tell a missed one.
  final Set<dynamic> _reachedPois = {};
  bool _trailStarted = false;
  late final AuthProvider _auth = context.read<AuthProvider>();

  StreamSubscription<Position>? _positionStream;
  LatLng? _userLocation;
  LatLng? _lastKnownPosition;

  dynamic _activePoi;
  bool _poiPopupVisible = false;
  // Closed by hand: not reopened by itself while the user stays near.
  final Set<dynamic> _dismissedPois = {};

  // Progress tracking
  DateTime? _trailStartedAt;
  double _distanceCoveredKm = 0;
  final Set<int> _visitedPoiIds = {};
  late final WalkStore _walks = WalkStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  late final ArrivalDetector _arrival =
      ArrivalDetector(extractPath(widget.trail));
  bool _walkEnded = false;
  bool _asking = false;
  // A walk completed while the app was away, shown once the user is back.
  Walk? _completedInBackground;
  Timer? _elapsedTimer;
  Duration _elapsed = Duration.zero;

  OfflineMap? _findOfflineMap() {
    final id = widget.trail['id'];
    return id is int ? OfflineMaps.instance.find(id) : null;
  }

  @override
  void initState() {
    super.initState();
    DebugLogger.info("TrailMap", "Inicialização da página");
    WidgetsBinding.instance.addObserver(this);

    try {
      sortPoisByDistanceFromStart(widget.trail);
    } catch (e) {
      DebugLogger.warn("TrailMap", "Erro ao ordenar POIs — ignorado");
      DebugLogger.error("TrailMap", "Sort POIs", e);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _askToStart());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionStream?.cancel();
    _elapsedTimer?.cancel();
    _compassTarget.dispose();
    if (_trailStarted) _auth.releaseExpiry();
    DebugLogger.info("TrailMap", "Location stream cancelado");
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final walk = _completedInBackground;
    if (state == AppLifecycleState.resumed && walk != null) {
      _completedInBackground = null;
      _showCompletion(walk);
    }
  }

  bool get _inBackground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
  }

  Future<void> _askToStart() async {
    if (!mounted) return;
    final start = await confirmStartTrail(context);
    if (!mounted) return;
    if (start) {
      await _startTrail();
    } else if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.pop(context);
    }
  }

  Future<void> _startTrail() async {
    _auth.holdExpiry();
    setState(() {
      _trailStarted = true;
      _trailStartedAt = DateTime.now();
    });

    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_trailStartedAt != null) {
        setState(() => _elapsed = DateTime.now().difference(_trailStartedAt!));
      }
    });

    await _enableLocationTracking();

    if (_userLocation != null) {
      _mapController.move(_userLocation!, 17);
    }
  }

  Future<void> _enableLocationTracking() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      await askToShowTrackingNotification();
      if (!mounted || _walkEnded) return;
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
    if (!mounted || _walkEnded) return;
    final pois = extractPois(widget.trail);
    final settings = trackingSettings(
      platform: defaultTargetPlatform,
      translations: AppLocalizations.of(context)!,
      background: background,
    );

    _positionStream = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (Position pos) {
        final user = LatLng(pos.latitude, pos.longitude);

        if (_lastKnownPosition != null) {
          final meters = Geolocator.distanceBetween(
            _lastKnownPosition!.latitude,
            _lastKnownPosition!.longitude,
            user.latitude,
            user.longitude,
          );
          setState(() => _distanceCoveredKm += meters / 1000);
        }

        setState(() {
          _userLocation = user;
          _lastKnownPosition = user;
        });

        _showNearbyPoi(user, pois);
        _updateCompass(pois);

        // Checked last, so a point at the end counts as visited.
        // A clock that is behind must not end a walk before it started.
        final fixedAt = pos.timestamp.isBefore(_trailStartedAt!)
            ? _trailStartedAt!
            : pos.timestamp;
        if (_arrival.reached(user, fixedAt)) _completeWalk(endedAt: fixedAt);
      },
      onError: (Object error) {
        DebugLogger.error("TrailMap", "Location stream", error);
        // Other errors are transient: the stream keeps delivering after them.
        if (background && error is PermissionDeniedException) {
          _fallBackToForeground();
        }
      },
    );
  }

  void _showNearbyPoi(LatLng user, List<dynamic> pois) {
    final near = pois.where((poi) => isUserNearPoi(user, poi)).toList();
    _dismissedPois.retainAll(near);
    _revealUpTo(near, pois);

    if (near.isNotEmpty) {
      final poiId = near.first['id'];
      if (poiId != null) _visitedPoiIds.add(poiId);
    }

    // A point reached under the compass could be left behind unseen.
    final newlyReached = near.where(_reachedPois.add).toList();
    if (_compassOpen && newlyReached.isNotEmpty) {
      _closeCompass();
      _openPoi(newlyReached.last);
      return;
    }

    // Switching away would lose what the user is doing on the open point.
    if (_poiPopupVisible && near.contains(_activePoi)) return;

    final poi = near.where((p) => !_dismissedPois.contains(p)).firstOrNull;
    if (poi != null) {
      _openPoi(poi);
    } else if (_poiPopupVisible) {
      _hidePoi();
    }
  }

  // The furthest point rather than the next one, so a missed point cannot stall it.
  void _revealUpTo(List<dynamic> near, List<dynamic> pois) {
    if (near.isEmpty) return;
    final reached = pois.indexOf(near.last);
    if (reached > _furthestPoiIndex) {
      setState(() => _furthestPoiIndex = reached);
    }
  }

  void _updateCompass(List<dynamic> pois) {
    // The last point revealed on the map, or the first before any is reached.
    _compassTarget.value = compassTargetFor(
      current: _compassTarget.value,
      position: _userLocation,
      pois: pois,
      firstIndex: _reachedPois.isEmpty ? 0 : _furthestPoiIndex + 1,
      letterOf: poiLetter,
    );
  }

  void _openCompass(List<dynamic> pois) {
    // A second tap during the transition must not open another one.
    if (_walkEnded || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _updateCompass(pois);
    _compassOpen = true;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CompassScreen(target: _compassTarget),
      ),
    ).whenComplete(() => _compassOpen = false);
  }

  void _openConditions() {
    if (_walkEnded || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrailConditionsScreen(trail: widget.trail),
      ),
    );
  }

  void _closeCompass() {
    final map = ModalRoute.of(context);
    Navigator.of(context).popUntil((route) => route == map);
  }

  void _openPoi(dynamic poi) {
    _dismissedPois.remove(poi);
    setState(() {
      _activePoi = poi;
      _poiPopupVisible = true;
    });
  }

  void _hidePoi() {
    setState(() {
      _poiPopupVisible = false;
      _activePoi = null;
    });
  }

  void _dismissPoi() {
    _dismissedPois.add(_activePoi);
    _hidePoi();
  }

  Future<void> _stopWalk() async {
    if (_walkEnded || _asking) return;
    _asking = true;
    final confirmed = await confirmStopWalk(context);
    _asking = false;
    if (!confirmed || !mounted) return;

    final walk = await _endWalk(completed: false);
    if (walk != null && mounted) Navigator.pop(context);
  }

  Future<void> _completeWalk({required DateTime endedAt}) async {
    final walk = await _endWalk(completed: true, endedAt: endedAt);
    if (walk == null || !mounted) return;

    if (_inBackground) {
      _completedInBackground = walk;
      return;
    }
    _showCompletion(walk);
  }

  void _showCompletion(Walk walk) {
    final walks = _walks;
    final map = ModalRoute.of(context);
    // The user may be leaving the map at this very moment.
    if (map == null || !map.isActive) return;

    Navigator.of(context)
      // Closes the stop question or the compass, if either is open.
      ..popUntil((route) => route == map)
      ..pushReplacement(
        MaterialPageRoute(
          builder: (_) => TrailCompletionScreen(
            trail: widget.trail,
            walk: walk,
            walks: walks,
          ),
        ),
      );
  }

  /// Stops tracking and saves the walk. Null if it had already ended.
  Future<Walk?> _endWalk({required bool completed, DateTime? endedAt}) async {
    if (_walkEnded) return null;
    _walkEnded = true;

    final walks = _walks;
    // Taken now, as the map may be gone by the time there is something to say.
    final notice = WalkSaveNotice.of(context);
    final walk = Walk(
      trailId: widget.trail['id'],
      startedAt: _trailStartedAt!,
      endedAt: endedAt ?? DateTime.now(),
      distanceKm: _distanceCoveredKm,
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
  Widget build(BuildContext context) {
    final path = extractPath(widget.trail);
    final pois = extractPois(widget.trail);
    final visiblePois = (_furthestPoiIndex + 2).clamp(0, pois.length);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The map runs under the status bar, and imagery is dark.
      value: _imagery.isSatellite
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: PopScope(
        // Leaving a walk goes through the same question as finishing it early.
        // This also turns the iOS back swipe off while walking.
        canPop: !_trailStarted || _walkEnded,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _stopWalk();
        },
        child: Scaffold(
          body: Stack(
            children: [
              _buildMap(path, pois, visiblePois),
              _buildHeader(),
              _buildBottomControls(pois),
              _buildPoiPopup(pois),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMap(List<LatLng> path, List<dynamic> pois, int visiblePois) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: path.isNotEmpty ? path.first : const LatLng(0, 0),
        initialZoom: 17,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
      ),
      children: [
        TileLayer(
          urlTemplate: _imagery.tileUrl,
          userAgentPackageName: 'com.example.walk_algarve_app',
          tileProvider: _offlineTiles,
          // Closer than the download goes, its tiles are enlarged.
          maxNativeZoom: _offline == null ? 19 : offlineMaxZoom,
          // Lets a tile missed without signal be asked for again.
          evictErrorTileStrategy: _offline == null
              ? EvictErrorTileStrategy.none
              : EvictErrorTileStrategy.notVisibleRespectMargin,
          errorTileCallback: _imagery.hasFallback
              ? (_, error, _) => _onSatelliteTileError(error)
              : null,
        ),
        if (Theme.of(context).brightness == Brightness.dark)
          const IgnorePointer(
            child: ColoredBox(color: Colors.black26, child: SizedBox.expand()),
          ),
        PolylineLayer(
          polylines: [
            Polyline(
              points: path,
              strokeWidth: 5,
              color: routeColor,
              borderStrokeWidth: 2,
              borderColor: routeCasingColor,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            ..._buildPoiMarkers(pois, visiblePois),
            if (_userLocation != null) _buildUserMarker(),
          ],
        ),
      ],
    );
  }

  Future<void> _onSatelliteTileError(Object error) async {
    if (!_tileFailures.add(DateTime.now())) return;
    try {
      // Offline, the other map would fail too and drop the tiles on screen.
      if (!await ConnectivityHelper.hasConnection()) return;
    } catch (e) {
      DebugLogger.error("TrailMap", "Connectivity check", e);
      return;
    }
    if (!mounted || !_imagery.hasFallback) return;
    DebugLogger.warn("TrailMap", "Satellite imagery unavailable");
    setState(() => _imagery = MapImagery.openStreetMap);
  }

  List<Marker> _buildPoiMarkers(List<dynamic> pois, int visiblePois) {
    return List.generate(visiblePois, (i) {
      final poi = pois[i];
      final c = poi['geometry']['coordinates'];
      final point = LatLng(c[1], c[0]);
      final clickable = _userLocation != null && isUserNearPoi(_userLocation!, poi);

      return Marker(
        point: point,
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: clickable ? () => _openPoi(poi) : null,
          child: PoiMarker(
            letter: poiLetter(i),
            reached: i <= _furthestPoiIndex,
          ),
        ),
      );
    });
  }

  Marker _buildUserMarker() {
    return Marker(
      point: _userLocation!,
      width: 36,
      height: 36,
      // Taps go through to a point's marker underneath.
      child: const IgnorePointer(child: UserPositionMarker()),
    );
  }

  Widget _buildPoiPopup(List<dynamic> pois) {
    // Bounds the sheet to what is left below the status bar.
    return Positioned(
      top: MediaQuery.paddingOf(context).top,
      left: 0,
      right: 0,
      bottom: 0,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          // A fraction of the sheet's own height, so hidden is fully off screen.
          offset: _poiPopupVisible ? Offset.zero : const Offset(0, 1),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 500),
            opacity: _poiPopupVisible ? 1 : 0,
            child: _activePoi == null
                ? const SizedBox.shrink()
                : PoiInfoPopup(
                    key: ObjectKey(_activePoi),
                    poi: _activePoi,
                    letter: poiLetter(pois.indexOf(_activePoi)),
                    onClose: _dismissPoi,
                    refreshToken: context
                        .read<AuthProvider>()
                        .tryRefreshAccessToken,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(List<dynamic> pois) {
    final translations = AppLocalizations.of(context)!;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: MapRoundButton(
                icon: Icons.report_outlined,
                tooltip: translations.condition_reports,
                onPressed: _openConditions,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: MapRoundButton(
                tooltip: translations.compass_open,
                onPressed: () => _openCompass(pois),
              ),
            ),
            if (_trailStarted) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: _buildAttribution(),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _stopWalk,
                icon: const Icon(Icons.outlined_flag),
                label: Text(translations.finish_trail_button),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAttribution() {
    return MapAttribution(
      text: _imagery.attribution(AppLocalizations.of(context)!),
    );
  }

  Widget _buildHeader() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SquareIconButtonWidget(
                    icon: Icons.chevron_left,
                    tooltip:
                        MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _trailStarted
                        ? TrailProgressCard(
                            trail: widget.trail,
                            coveredKm: _distanceCoveredKm,
                            elapsed: _elapsed,
                          )
                        : TrailInfoCard(trail: widget.trail),
                  ),
                ],
              ),
              // Walking moves it to the bottom, unless a point covers that.
              if (!_trailStarted || _poiPopupVisible) ...[
                const SizedBox(height: 12),
                _buildAttribution(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
