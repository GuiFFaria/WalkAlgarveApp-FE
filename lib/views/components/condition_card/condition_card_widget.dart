import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/data/stores/condition_store.dart';
import 'package:walk_algarve_app/views/components/condition_choice_chip/condition_choice_chip_widget.dart';
import 'package:walk_algarve_app/utils/condition_text.dart';
import 'package:walk_algarve_app/views/components/condition_tag_chip/condition_tag_chip_widget.dart';
import 'package:walk_algarve_app/views/components/condition_card/conditions_controller.dart';

class ConditionCard extends StatelessWidget {
  const ConditionCard({
    super.key,
    required this.report,
    required this.controller,
    this.summary = false,
  });

  final ConditionReport report;
  final ConditionsController controller;

  /// As on the trail's details: confirmations instead of the author, no flag.
  final bool summary;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final age = conditionAge(t, report.createdAt);
    final String meta;
    if (summary) {
      meta = [
        age,
        if (report.stillThereCount > 0)
          t.condition_confirmations(report.stillThereCount),
      ].join(' · ');
    } else {
      final author = report.isOwn
          ? t.condition_yours
          : report.authorHidden
          ? t.hidden_author
          : report.author;
      meta = '$author · $age';
    }
    // Saved reports can only be read.
    final canAct =
        !report.isOwn &&
        controller.result?.status == ConditionsStatus.loaded &&
        !controller.busy;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConditionTagChip(report.tag),
            if (report.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(report.note, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 4),
            Text(meta, style: theme.textTheme.bodySmall),
            if (!report.isOwn) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _answer(
                    context,
                    t.condition_still_there,
                    stillThere: true,
                    chosen: report.myVote == 'still_there',
                    enabled: canAct && report.myVote == null,
                  ),
                  _answer(
                    context,
                    t.condition_resolved,
                    stillThere: false,
                    chosen: report.myVote == 'resolved',
                    enabled: canAct && report.myVote == null,
                  ),
                ],
              ),
              if (!summary)
                TextButton(
                  onPressed: canAct && !report.flagged
                      ? () => controller.flag(context, report)
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    padding: EdgeInsets.zero,
                    textStyle: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(
                    report.flagged ? t.condition_flagged : t.condition_flag,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _answer(
    BuildContext context,
    String label, {
    required bool stillThere,
    required bool chosen,
    required bool enabled,
  }) => ConditionChoiceChip(
    label: label,
    selected: chosen,
    // A chosen answer keeps its look, and tapping it does nothing.
    onSelected: enabled || chosen
        ? (_) {
            if (enabled) {
              controller.vote(context, report, stillThere: stillThere);
            }
          }
        : null,
  );
}
