import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// A rating out of five, to be read only.
class StarRatingWidget extends StatelessWidget {
  const StarRatingWidget({super.key, required this.rating, this.size = 18});

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.secondary;

    return Semantics(
      label: AppLocalizations.of(context)!.rating_out_of_five(rating),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star++)
            Icon(
              star <= rating ? Icons.star : Icons.star_border,
              size: size,
              color: color,
            ),
        ],
      ),
    );
  }
}
