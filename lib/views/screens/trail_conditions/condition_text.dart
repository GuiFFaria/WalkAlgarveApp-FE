import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/info_chip/info_chip_widget.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';

String conditionTagLabel(AppLocalizations t, ConditionTag tag) => switch (tag) {
  ConditionTag.good => t.condition_good,
  ConditionTag.muddy => t.condition_muddy,
  ConditionTag.overgrown => t.condition_overgrown,
  ConditionTag.obstacle => t.condition_obstacle,
  ConditionTag.other => t.condition_other,
};

/// "Today", "yesterday" or the number of days, by the calendar.
String conditionAge(AppLocalizations t, DateTime createdAt) {
  DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final days = day(DateTime.now()).difference(day(createdAt.toLocal())).inDays;
  return t.condition_age(days < 0 ? 0 : days);
}

String conditionOutcomeMessage(AppLocalizations t, ConditionOutcome outcome) =>
    switch (outcome) {
      ConditionOutcome.done => t.condition_answer_sent,
      ConditionOutcome.offline => t.condition_needs_connection,
      ConditionOutcome.signedOut => t.session_expired,
      ConditionOutcome.noRecentWalk => t.condition_no_recent_walk,
      ConditionOutcome.reportFlagged => t.condition_report_flagged,
      ConditionOutcome.ownReport => t.condition_own_report,
      ConditionOutcome.alreadyVoted => t.condition_already_voted,
      ConditionOutcome.alreadyFlagged => t.condition_already_flagged,
      ConditionOutcome.gone => t.condition_gone,
      ConditionOutcome.rateLimited => t.rate_limited,
      ConditionOutcome.failed => t.condition_send_failed,
    };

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
