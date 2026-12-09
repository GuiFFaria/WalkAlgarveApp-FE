import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';

/// The trails the user has completed, one stamp each, in the order earned.
class PassportSection extends StatelessWidget {
  const PassportSection({super.key, required this.stamps});

  final List<PassportStamp> stamps;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (stamps.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.approval, color: theme.colorScheme.outline, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.passport_empty, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      t.passport_empty_body,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [for (final stamp in stamps) _StampTile(stamp: stamp)],
    );
  }
}

class _StampTile extends StatelessWidget {
  const _StampTile({required this.stamp});

  final PassportStamp stamp;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: const Icon(Icons.approval),
        ),
        title: Text(stamp.name(locale)),
        subtitle: Text(
          t.passport_stamp_on(
            DateFormat.yMMMd(locale).format(stamp.completedAt.toLocal()),
          ),
        ),
      ),
    );
  }
}
