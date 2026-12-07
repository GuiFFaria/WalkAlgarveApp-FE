import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/map_size.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.functions.dart';

/// Downloads the trail's map, and says whether it is on the phone.
class OfflineMapSection extends StatelessWidget {
  final Map<String, dynamic> trail;

  const OfflineMapSection({super.key, required this.trail});

  List<LatLng> _path() {
    try {
      return extractPath(trail);
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = trail['id'];
    final path = _path();
    if (kIsWeb || id is! int || path.isEmpty) return const SizedBox.shrink();
    final maps = OfflineMaps.instance;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ListenableBuilder(
        listenable: maps,
        builder: (context, _) {
          final translations = AppLocalizations.of(context)!;
          final theme = Theme.of(context);
          final progress = maps.progress(id);
          if (progress != null) return _downloading(context, id, progress);

          final saved = maps.find(id);
          if (saved != null) {
            return Row(
              children: [
                Icon(Icons.offline_pin, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    translations.offline_map_ready(
                      mapSize(
                        saved.bytes,
                        Localizations.localeOf(context).languageCode,
                      ),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            );
          }

          final failure = maps.failure(id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () => maps.download(
                  trailId: id,
                  names: {
                    for (final key in ['name', 'translations'])
                      key: trail['properties']?[key],
                  },
                  path: path,
                ),
                icon: const Icon(Icons.download),
                label: Text(translations.offline_map_download),
              ),
              const SizedBox(height: 4),
              Text(
                switch (failure) {
                  null => translations.offline_map_hint,
                  DownloadFailure.offline => translations.offline_map_offline,
                  DownloadFailure.storage => translations.offline_map_storage,
                  DownloadFailure.service => translations.offline_map_failed,
                },
                style: theme.textTheme.bodySmall?.copyWith(
                  color: failure == null
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.error,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _downloading(BuildContext context, int id, double progress) {
    final translations = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                translations.offline_map_downloading((progress * 100).floor()),
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: progress),
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () => OfflineMaps.instance.cancel(id),
          child: Text(translations.cancel),
        ),
      ],
    );
  }
}
