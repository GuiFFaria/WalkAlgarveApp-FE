import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/services/offline_maps/offline_tile_provider.dart';
import 'package:walk_algarve_app/services/offline_maps/tile_grid.dart';
import 'package:walk_algarve_app/utils/map_imagery.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_markers.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/map_style.dart';
import 'package:walk_algarve_app/utils/trail_path.dart';

/// The map: imagery, the route, the points shown so far and the user.
///
/// Once there is a position the screen keeps it centred, so only the gestures
/// that zoom around the centre are left.
class TrailMapView extends StatelessWidget {
  const TrailMapView({
    super.key,
    required this.mapController,
    required this.path,
    required this.pois,
    required this.visiblePois,
    required this.furthestPoiIndex,
    required this.userLocation,
    required this.imagery,
    required this.offlineTiles,
    required this.onTileError,
    required this.onPoiTap,
  });

  final MapController mapController;
  final List<LatLng> path;
  final List<dynamic> pois;
  final int visiblePois;
  final int furthestPoiIndex;
  final LatLng? userLocation;
  final MapImagery imagery;
  final OfflineTileProvider? offlineTiles;
  final void Function(Object error) onTileError;
  final void Function(dynamic poi) onPoiTap;

  // Double-tap zoom stays off throughout: it zooms around the tap, and
  // flutter_map leaves a timer behind when it is switched off mid-screen.
  static const _freeGestures =
      InteractiveFlag.all & ~InteractiveFlag.doubleTapZoom;
  static const _followingGestures =
      InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapDragZoom;

  @override
  Widget build(BuildContext context) {
    final offline = offlineTiles != null;
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: path.isNotEmpty ? path.first : const LatLng(0, 0),
        initialZoom: 17,
        interactionOptions: InteractionOptions(
          flags: userLocation == null ? _freeGestures : _followingGestures,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: imagery.tileUrl,
          userAgentPackageName: 'com.example.walk_algarve_app',
          tileProvider: offlineTiles,
          // Closer than the download goes, its tiles are enlarged.
          maxNativeZoom: offline ? offlineMaxZoom : 19,
          // Lets a tile missed without signal be asked for again.
          evictErrorTileStrategy: offline
              ? EvictErrorTileStrategy.notVisibleRespectMargin
              : EvictErrorTileStrategy.none,
          errorTileCallback: imagery.hasFallback
              ? (_, error, _) => onTileError(error)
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
            ..._poiMarkers(),
            if (userLocation != null) _userMarker(userLocation!),
          ],
        ),
      ],
    );
  }

  List<Marker> _poiMarkers() {
    return List.generate(visiblePois, (i) {
      final poi = pois[i];
      final c = poi['geometry']['coordinates'];
      final clickable =
          userLocation != null && isUserNearPoi(userLocation!, poi);

      return Marker(
        point: LatLng(c[1], c[0]),
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: clickable ? () => onPoiTap(poi) : null,
          child: PoiMarker(
            letter: poiLetter(i),
            reached: i <= furthestPoiIndex,
          ),
        ),
      );
    });
  }

  Marker _userMarker(LatLng at) {
    return Marker(
      point: at,
      width: 36,
      height: 36,
      // Taps go through to a point's marker underneath.
      child: const IgnorePointer(child: UserPositionMarker()),
    );
  }
}
