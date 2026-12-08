import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/condition_card.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/conditions_controller.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/report_condition_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/trail_conditions_screen.dart';

/// The latest report, on the trail's details.
class ConditionsSection extends StatefulWidget {
  const ConditionsSection({super.key, required this.trail});

  final Map<String, dynamic> trail;

  @override
  State<ConditionsSection> createState() => _ConditionsSectionState();
}

class _ConditionsSectionState extends State<ConditionsSection> {
  late final ConditionsController _controller = ConditionsController(
    widget.trail,
    ConditionStore(
      // Read only when needed, to renew an expired token.
      refreshToken: () => context.read<AuthProvider>().tryRefreshAccessToken(),
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openList() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrailConditionsScreen(trail: widget.trail),
      ),
    );
    if (mounted) await _controller.load();
  }

  Future<void> _report() async {
    if (await openReportForm(context, widget.trail) && mounted) {
      await _controller.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final result = _controller.result;
        final reports = result?.reports ?? const <ConditionReport>[];
        final notice = switch (result?.status) {
          ConditionsStatus.offline => t.condition_offline,
          ConditionsStatus.failed => t.condition_load_failed,
          ConditionsStatus.loaded when reports.isEmpty => t.condition_none,
          _ => null,
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.condition_title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            if (notice != null) ...[
              Text(notice, style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
            ],
            if (reports.isNotEmpty) ...[
              ConditionCard(
                report: reports.first,
                controller: _controller,
                summary: true,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _openList,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text('${t.condition_see_all(reports.length)}  ›'),
                ),
              ),
            ],
            OutlinedButton(onPressed: _report, child: Text(t.condition_report)),
            const SizedBox(height: 14),
          ],
        );
      },
    );
  }
}
