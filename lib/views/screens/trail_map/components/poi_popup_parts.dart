import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/data/stores/poi_messages_store.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// An error line that screen readers announce when it appears.
class PoiErrorText extends StatelessWidget {
  const PoiErrorText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ),
    );
  }
}

/// A titled block of the sheet.
class PoiSection extends StatelessWidget {
  const PoiSection(this.title, this.children, {super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }
}

/// Body text, in the muted color of the sheet.
class PoiBodyText extends StatelessWidget {
  const PoiBodyText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// One visitor message, with its author and date.
class PoiMessageBubble extends StatelessWidget {
  const PoiMessageBubble(this.message, {super.key});

  final PoiMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final details = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: AppTheme.corners(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The date moves below a long name.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                message.authorHidden
                    ? AppLocalizations.of(context)!.hidden_author
                    : message.author,
                style: details?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                DateFormat.yMMMd(locale).format(message.createdAt.toLocal()),
                style: details,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(message.text, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
