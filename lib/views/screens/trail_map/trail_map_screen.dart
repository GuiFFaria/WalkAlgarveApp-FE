import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/services/offline_maps/offline_tile_provider.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/trail_conditions_screen.dart';
import 'package:walk_algarve_app/utils/map_imagery.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_popup_slot.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/start_trail_sheet.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/stop_walk_sheet.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/tile_failures.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/tracking_settings.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/trail_map_controls.dart';
import 'package:walk_algarve_app/utils/trail_path.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/trail_map_view.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/walk_session_controller.dart';

class TrailMapScreen extends StatefulWidget {
  final dynamic trail;

  const TrailMapScreen({super.key, required this.trail});

  @override
  State<TrailMapScreen> createState() => _TrailMapScreenState();
}

class _TrailMapScreenState extends State<TrailMapScreen>
    with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  late final StreamSubscription<MapEvent> _mapEvents;
  final GlobalKey _headerKey = GlobalKey();
  bool _followScheduled = false;
  late final OfflineMap? _offline = _findOfflineMap();
  late final OfflineTileProvider? _offlineTiles = _offline == null
      ? null
      : OfflineTileProvider(_offline.directory);
  late MapImagery _imagery = _offline == null
      ? MapImagery.fromEnvironment()
      : MapImagery.dgt;
  final TileFailures _tileFailures = TileFailures();

  late final AuthProvider _auth = context.read<AuthProvider>();
  late final WalkStore _walks = WalkStore(
    refreshToken: _auth.tryRefreshAccessToken,
  );
  late final WalkSessionController _session;
  // Built once the points are sorted, as it reads them in that order.
  WalkSessionController _createSession() => WalkSessionController(
    trail: widget.trail,
    walks: _walks,
    holdExpiry: _auth.holdExpiry,
    releaseExpiry: _auth.releaseExpiry,
    settingsFor: ({required background}) => trackingSettings(
      platform: defaultTargetPlatform,
      translations: AppLocalizations.of(context)!,
      background: background,
    ),
    noticeFor: () => WalkSaveNotice.of(context),
    onCompleted: _showCompletion,
    closeCompass: _closeCompass,
  );
  bool _asking = false;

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

    _session = _createSession()..addListener(_followAfterLayout);
    // Zooming with a point open would carry the walker away, as it sits off
    // the centre that the zoom holds still.
    _mapEvents = _mapController.mapEventStream.listen((event) {
      if (event.source != MapEventSource.mapController) _followWalker();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _askToStart());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mapEvents.cancel();
    _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final walk = _session.takeCompletedInBackground();
    if (walk != null) _showCompletion(walk);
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

  Future<void> _startTrail() => _session.start();

  /// Waits for the frame that shows the change, as the header's height does.
  void _followAfterLayout() {
    // Once per frame: none are drawn while the app is in the background.
    if (_followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followScheduled = false;
      _followWalker();
    });
  }

  void _followWalker() {
    final user = _session.userLocation;
    if (!mounted || user == null) return;
    final camera = _mapController.camera;
    // Rotating is off from here on, so a turned map could not be put back.
    if (camera.rotation != 0) _mapController.rotate(0);
    _mapController.move(user, camera.zoom, offset: Offset(0, _walkerOffset()));
  }

  /// How far below the screen's centre the walker is drawn. With a point open,
  /// that is midway between the header and the point's sheet.
  double _walkerOffset() {
    final header = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (!_session.poiPopupVisible || header == null) return 0;
    final sheet = PoiInfoPopup.heightFor(context);
    return (header.size.height - sheet) / 2;
  }

  bool get _isCurrent => ModalRoute.of(context)?.isCurrent ?? false;

  void _openCompass() {
    // A second tap during the transition must not open another one.
    if (_session.walkEnded || !_isCurrent) return;
    _session.updateCompass();
    _session.compassOpened();
    pushScreen(
      context,
      CompassScreen(target: _session.compassTarget),
    ).whenComplete(_session.compassClosed);
  }

  void _openConditions() {
    if (_session.walkEnded || !_isCurrent) return;
    pushScreen(context, TrailConditionsScreen(trail: widget.trail));
  }

  void _closeCompass() {
    final map = ModalRoute.of(context);
    Navigator.of(context).popUntil((route) => route == map);
  }

  Future<void> _stopWalk() async {
    if (_session.walkEnded || _asking) return;
    _asking = true;
    final confirmed = await confirmStopWalk(context);
    _asking = false;
    if (!confirmed || !mounted) return;

    final walk = await _session.endWalk(completed: false);
    if (walk != null && mounted) Navigator.pop(context);
  }

  void _showCompletion(Walk walk) {
    if (!mounted) return;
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
            walks: _walks,
          ),
        ),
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

  @override
  Widget build(BuildContext context) {
    final path = extractPath(widget.trail);

    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final pois = _session.pois;
        final visiblePois = (_session.furthestPoiIndex + 2).clamp(
          0,
          pois.length,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          // The map runs under the status bar, and imagery is dark.
          value: _imagery.isSatellite
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: PopScope(
            // Leaving a walk goes through the same question as finishing it
            // early. This also turns the iOS back swipe off while walking.
            canPop: !_session.started || _session.walkEnded,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _stopWalk();
            },
            child: Scaffold(
              body: Stack(
                children: [
                  TrailMapView(
                    mapController: _mapController,
                    path: path,
                    pois: pois,
                    visiblePois: visiblePois,
                    furthestPoiIndex: _session.furthestPoiIndex,
                    userLocation: _session.userLocation,
                    imagery: _imagery,
                    offlineTiles: _offlineTiles,
                    onTileError: _onSatelliteTileError,
                    onPoiTap: _session.openPoi,
                  ),
                  TrailMapHeader(
                    key: _headerKey,
                    trail: widget.trail,
                    started: _session.started,
                    coveredKm: _session.distanceKm,
                    elapsed: _session.elapsed,
                    imagery: _imagery,
                    popupVisible: _session.poiPopupVisible,
                  ),
                  TrailMapBottomControls(
                    started: _session.started,
                    imagery: _imagery,
                    onConditions: _openConditions,
                    onCompass: _openCompass,
                    onFinish: _stopWalk,
                  ),
                  PoiPopupSlot(
                    poi: _session.activePoi,
                    visible: _session.poiPopupVisible,
                    letter: poiLetter(pois.indexOf(_session.activePoi)),
                    onClose: _session.dismissPoi,
                    refreshToken: _auth.tryRefreshAccessToken,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
