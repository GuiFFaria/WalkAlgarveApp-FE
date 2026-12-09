import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/condition_text.dart';

/// One trail's reports, as shown by a screen.
class ConditionsController extends ChangeNotifier {
  ConditionsController(this.trail, this.store);

  final Map<String, dynamic> trail;
  final ConditionStore store;

  ConditionsResult? result;
  bool busy = false;
  bool _disposed = false;

  Future<void> load() async {
    final loaded = await store.load(trail['id']);
    final reports = loaded.reports;
    // A shorter list than the limit is the whole one.
    if (loaded.status == ConditionsStatus.loaded &&
        reports!.length < ConditionStore.listLimit) {
      TrailHelper.setActiveCondition(trail, reports);
    }
    result = loaded;
    _notify();
  }

  Future<void> vote(
    BuildContext context,
    ConditionReport report, {
    required bool stillThere,
  }) => _act(context, () => store.vote(report.id, stillThere: stillThere));

  Future<void> flag(BuildContext context, ConditionReport report) async {
    final t = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t.condition_flag),
        content: Text(t.condition_flag_confirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t.condition_flag_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _act(context, () => store.flag(report.id));
  }

  Future<void> _act(
    BuildContext context,
    Future<ConditionOutcome> Function() send,
  ) async {
    if (busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final t = AppLocalizations.of(context)!;
    busy = true;
    _notify();
    final outcome = await send();
    // A second "resolved" or third flag removes a report, so the list is read
    // again rather than patched.
    if (outcome != ConditionOutcome.offline) await load();
    busy = false;
    _notify();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(conditionOutcomeMessage(t, outcome))),
      );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
