import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// Asks whether to start walking. Only the start button answers yes.
Future<bool> confirmStartTrail(BuildContext context) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final translations = AppLocalizations.of(sheetContext)!;
      final theme = Theme.of(sheetContext);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                translations.start_trail_title,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                translations.start_trail_body,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: Text(translations.start),
              ),
              const SizedBox(height: 12),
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
  return confirmed ?? false;
}
