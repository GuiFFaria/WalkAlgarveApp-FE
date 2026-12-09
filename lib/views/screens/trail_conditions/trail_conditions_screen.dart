import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/data/stores/condition_store.dart';
import 'package:walk_algarve_app/views/components/condition_card/condition_card_widget.dart';
import 'package:walk_algarve_app/views/components/condition_card/conditions_controller.dart';
import 'package:walk_algarve_app/views/screens/report_condition/report_condition_screen.dart';

/// All the active reports of one trail.
class TrailConditionsScreen extends StatefulWidget {
  const TrailConditionsScreen({super.key, required this.trail});

  final Map<String, dynamic> trail;

  @override
  State<TrailConditionsScreen> createState() => _TrailConditionsScreenState();
}

class _TrailConditionsScreenState extends State<TrailConditionsScreen> {
  late final ConditionsController _controller = ConditionsController(
    widget.trail,
    ConditionStore(
      refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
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

  void _retry() {
    setState(() => _controller.result = null);
    _controller.load();
  }

  Future<void> _report() async {
    if (await openReportForm(context, widget.trail) && mounted) {
      await _controller.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBarWidget(title: t.condition_reports),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _body(context),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton(
            onPressed: _report,
            child: Text(t.condition_report),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final result = _controller.result;
    if (result == null) {
      return const CenteredSpinner();
    }

    final reports = result.reports;
    final offline = result.status == ConditionsStatus.offline;
    if (reports == null ||
        (reports.isEmpty && result.status != ConditionsStatus.loaded)) {
      return LoadFailureWidget(
        message: offline ? t.condition_offline : t.condition_load_failed,
        onRetry: _retry,
        icon: offline ? Icons.wifi_off : Icons.error_outline,
      );
    }
    if (reports.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.hiking,
        title: t.condition_none,
        body: t.condition_none_body,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            result.status == ConditionsStatus.loaded
                ? t.condition_last_days
                : offline
                ? t.condition_offline
                : t.condition_load_failed,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        for (final report in reports)
          ConditionCard(report: report, controller: _controller),
      ],
    );
  }
}
