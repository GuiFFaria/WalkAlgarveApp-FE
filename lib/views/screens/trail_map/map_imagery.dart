import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// The map's background tiles and the credit their provider requires.
class MapImagery {
  final String tileUrl;
  final bool isSatellite;

  const MapImagery._(this.tileUrl, {required this.isSatellite});

  static const openStreetMap = MapImagery._(
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    isSatellite: false,
  );

  /// Esri satellite imagery with `ARCGIS_API_KEY`, OpenStreetMap without it.
  factory MapImagery.fromEnvironment() {
    final key = (dotenv.env['ARCGIS_API_KEY'] ?? '').replaceAll(
      RegExp('[\'"\\s]'),
      '',
    );
    if (key.isEmpty) return openStreetMap;
    // The ArcGIS Location Platform host: it bills and requires the key.
    return MapImagery._(
      'https://ibasemaps-api.arcgis.com/arcgis/rest/services/World_Imagery/'
      'MapServer/tile/{z}/{y}/{x}?token=${Uri.encodeQueryComponent(key)}',
      isSatellite: true,
    );
  }

  String attribution(AppLocalizations translations) {
    if (!isSatellite) return translations.map_osm_attribution;
    // Provider names as the service's `copyrightText` gives them.
    final sources = translations.map_imagery_attribution(
      'Esri, Vantor, Earthstar Geographics, and the GIS User Community',
    );
    return 'Powered by Esri · $sources';
  }
}
