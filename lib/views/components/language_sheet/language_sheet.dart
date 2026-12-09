import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';

Future<void> showLanguageSheet(BuildContext context) {
  final provider = context.read<LocaleProvider>();

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final translations = AppLocalizations.of(sheetContext)!;
      final theme = Theme.of(sheetContext);
      final current = Localizations.localeOf(sheetContext).languageCode;

      Widget option(String label, String code) => ListTile(
            title: Text(label),
            selected: current == code,
            trailing: current == code
                ? Icon(Icons.check, color: theme.colorScheme.primary)
                : null,
            onTap: () {
              Navigator.pop(sheetContext);
              provider.setLocale(Locale(code));
            },
          );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  translations.change_language,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              option(translations.language_portuguese, 'pt'),
              option(translations.language_english, 'en'),
            ],
          ),
        ),
      );
    },
  );
}
