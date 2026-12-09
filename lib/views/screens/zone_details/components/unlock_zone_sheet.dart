import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// Asks before the zone is added to the account.
Future<bool> confirmUnlockZone(BuildContext context, String zoneName) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final translations = AppLocalizations.of(sheetContext)!;
      final text = Theme.of(sheetContext).textTheme;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                translations.unlock_zone_title(zoneName),
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(translations.unlock_zone_body, style: text.bodyMedium),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: Text(translations.unlockZone),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: Text(translations.cancel),
              ),
            ],
          ),
        ),
      );
    },
  );
  return confirmed ?? false;
}
