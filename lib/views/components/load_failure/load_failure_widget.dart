import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';

/// Fills a screen whose content could not be read.
class LoadFailureWidget extends StatelessWidget {
  const LoadFailureWidget({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.error_outline,
  });

  final String message;
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: EmptyStateWidget(icon: icon, title: message)),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            child: Text(AppLocalizations.of(context)!.retry),
          ),
      ],
    );
  }
}
