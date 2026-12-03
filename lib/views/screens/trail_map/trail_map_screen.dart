import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/poi_info_popup/poi_info_popup.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'arrival_detector.dart';
import 'stop_walk_sheet.dart';
import 'tracking_notification_permission.dart';
import 'tracking_settings.dart';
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

  int _furthestPoiIndex = 0;
  bool _trailStarted = false;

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

    _showStartPopup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionStream?.cancel();
    _elapsedTimer?.cancel();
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

  void _showStartPopup() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final translations = AppLocalizations.of(context)!;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  translations.start_trail_title,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(translations.start_trail_body, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(translations.back),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _startTrail();
                      },
                      child: Text(translations.start),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Future<void> _startTrail() async {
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
      // Closes the stop question, if it is open.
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

    return PopScope(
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
            _buildHeader(widget.trail),
            if (_trailStarted) _buildFinishButton(),
            _buildPoiPopup(pois),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(List<LatLng> path, List<dynamic> pois, int visiblePois) {
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: path.isNotEmpty ? path.first : const LatLng(0, 0),
          initialZoom: 17,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
        ),
        children: [
          TileLayer(
            urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
            userAgentPackageName: 'com.example.walk_algarve_app',
          ),
          PolylineLayer(
            polylines: [
              Polyline(points: path, strokeWidth: 5, color: const Color(0xFF4A90E2)),
            ],
          ),
          MarkerLayer(
            markers: [
              ..._buildPoiMarkers(pois, visiblePois),
              if (_userLocation != null) _buildUserMarker(),
            ],
          ),
        ],
      ),
    );
  }

  List<Marker> _buildPoiMarkers(List<dynamic> pois, int visiblePois) {
    return List.generate(visiblePois, (i) {
      final poi = pois[i];
      final c = poi['geometry']['coordinates'];
      final point = LatLng(c[1], c[0]);
      final clickable = _userLocation != null && isUserNearPoi(_userLocation!, poi);

      return Marker(
        point: point,
        width: 26,
        height: 26,
        child: GestureDetector(
          onTap: clickable ? () => _openPoi(poi) : null,
          child: _poiMarker(poiLetter(i), clickable),
        ),
      );
    });
  }

  Marker _buildUserMarker() {
    return Marker(
      point: _userLocation!,
      width: 18,
      height: 18,
      // Taps go through to a point's marker underneath.
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: Colors.red,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1.5),
          ),
        ),
      ),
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

  Widget _buildFinishButton() {
    final translations = AppLocalizations.of(context)!;
    return Positioned(
      bottom: 32,
      left: 24,
      right: 24,
      child: ElevatedButton.icon(
        onPressed: _stopWalk,
        icon: const Icon(Icons.flag_rounded),
        label: Text(translations.finish_trail_button),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1BA6A1),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _poiMarker(String text, bool active) {
    return Container(
      decoration: BoxDecoration(
        color: active ? const Color(0xFF4A90E2) : Colors.grey.shade400,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  String _formatElapsed(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _buildHeader(dynamic trail) {
    final totalKm = (trail['properties']['distance_km'] as num?)?.toDouble() ?? 0;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SafeArea(
            bottom: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _trailStarted
                  ? _buildProgressCard(totalKm)
                  : _buildTrailInfo(trail),
            ),
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: SquareIconButtonWidget(
                icon: Icons.chevron_left,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrailInfo(dynamic trail) {
    return Column(
      children: [
        Text(
          trail['properties']['name'],
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            _buildInfoChip(Icons.route, "${trail['properties']['distance_km']} km"),
            _buildInfoChip(Icons.timer, trail['properties']['duration_min'].toString()),
            _buildInfoChip(Icons.refresh, trail['properties']['trail_type']),
            _buildInfoChip(Icons.flag, trail['properties']['difficulty']),
          ],
        ),
      ],
    );
  }

  Widget _buildProgressCard(double totalKm) {
    final progress = totalKm > 0 ? (_distanceCoveredKm / totalKm).clamp(0.0, 1.0) : 0.0;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CURRENT PROGRESS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${_distanceCoveredKm.toStringAsFixed(1)}km',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1BA6A1),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'of ${totalKm.toStringAsFixed(1)}km',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF1BA6A1)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'TIME ELAPSED',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatElapsed(_elapsed),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4A90E2),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF4A90E2)),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
