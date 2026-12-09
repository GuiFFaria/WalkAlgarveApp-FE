import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/data/stores/condition_store.dart';
import 'package:walk_algarve_app/utils/condition_text.dart';
import 'package:walk_algarve_app/views/components/info_chip/info_chip_widget.dart';

class ConditionTagChip extends StatelessWidget {
  const ConditionTagChip(this.tag, {super.key});

  final ConditionTag tag;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final good = tag == ConditionTag.good;

    return InfoChipWidget(
      label: conditionTagLabel(AppLocalizations.of(context)!, tag),
      background: good ? colors.tertiaryContainer : colors.secondaryContainer,
      foreground: good
          ? colors.onTertiaryContainer
          : colors.onSecondaryContainer,
    );
  }
}
