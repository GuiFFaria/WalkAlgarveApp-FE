import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/map_size.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

class OfflineMapsScreen extends StatelessWidget {
  const OfflineMapsScreen({super.key});

  String _name(OfflineMap map, String locale, AppLocalizations translations) =>
      TranslationHelper.getValue(
        {'properties': map.names},
        locale,
        'name',
        fallback: translations.untitled_trail,
      );

  Future<void> _delete(
    BuildContext context,
    OfflineMap map,
    String name,
  ) async {
    final translations = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(translations.offline_map_delete_title),
        content: Text(translations.offline_map_delete_body(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(translations.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(translations.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) OfflineMaps.instance.delete(map.trailId);
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.manage_offline_maps),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: OfflineMaps.instance,
          builder: (context, _) {
            final maps = OfflineMaps.instance.all();
            if (maps.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.map_outlined,
                title: translations.offline_maps_empty_title,
                body: translations.offline_maps_empty_body,
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: maps.length,
              itemBuilder: (context, i) {
                final map = maps[i];
                final name = _name(map, locale, translations);
                final date = DateFormat.yMd(locale).format(map.downloadedAt);
                return Card(
                  child: ListTile(
                    title: Text(name),
                    subtitle: Text('${mapSize(map.bytes, locale)} · $date'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: translations.offline_map_delete,
                      onPressed: () => _delete(context, map, name),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
