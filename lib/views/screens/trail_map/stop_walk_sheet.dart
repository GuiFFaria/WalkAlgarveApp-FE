import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// Asks whether to end the walk before reaching the end of the trail.
Future<bool> confirmStopWalk(BuildContext context) async {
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
              Text(translations.finish_trail_title, style: text.titleLarge),
              const SizedBox(height: 8),
              Text(translations.finish_trail_body, style: text.bodyMedium),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: Text(translations.finish),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: Text(translations.back),
              ),
            ],
          ),
        ),
      );
    },
  );
  // Closing the sheet any other way keeps the walk going.
  return confirmed ?? false;
}
