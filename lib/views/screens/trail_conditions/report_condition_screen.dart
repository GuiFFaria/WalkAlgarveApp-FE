import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/code_point_limit.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/condition_choice_chip.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/condition_text.dart';

/// Opens the form. True once a report was published.
Future<bool> openReportForm(
  BuildContext context,
  Map<String, dynamic> trail,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final t = AppLocalizations.of(context)!;
  final published = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => ReportConditionScreen(trail: trail)),
  );
  if (published != true) return false;
  messenger.showSnackBar(SnackBar(content: Text(t.condition_published)));
  return true;
}

class ReportConditionScreen extends StatefulWidget {
  const ReportConditionScreen({super.key, required this.trail});

  final Map<String, dynamic> trail;

  @override
  State<ReportConditionScreen> createState() => _ReportConditionScreenState();
}

class _ReportConditionScreenState extends State<ReportConditionScreen> {
  final _note = TextEditingController();
  ConditionTag? _tag;
  ConditionOutcome? _refusal;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    setState(() {
      _sending = true;
      _refusal = null;
    });
    final store = ConditionStore(
      refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
    );
    final outcome = await store.publish(
      widget.trail['id'],
      tag: _tag!,
      note: _note.text.trim(),
    );
    if (!mounted) return;
    if (outcome == ConditionOutcome.done) {
      // The map may have closed this screen meanwhile, to show the completion.
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        Navigator.pop(context, true);
      }
      return;
    }
    setState(() {
      _sending = false;
      _refusal = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final refusal = _refusal;

    return Scaffold(
      appBar: CustomAppBarWidget(title: t.condition_report),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              TranslationHelper.getValue(
                widget.trail,
                Localizations.localeOf(context).languageCode,
                'name',
                fallback: t.untitled_trail,
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(t.condition_question, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in ConditionTag.values)
                  ConditionChoiceChip(
                    label: conditionTagLabel(t, tag),
                    selected: _tag == tag,
                    onSelected: (_) => setState(() => _tag = tag),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(t.condition_note, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              minLines: 4,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [codePointLimit(ConditionStore.maxNoteLength)],
              decoration: InputDecoration(hintText: t.condition_note_hint),
            ),
            const SizedBox(height: 10),
            Text(t.condition_visibility, style: theme.textTheme.bodySmall),
            if (refusal != null) ...[
              const SizedBox(height: 12),
              Text(
                conditionOutcomeMessage(t, refusal),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          // Stays above the keyboard.
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(
            onPressed: _tag == null || _sending ? null : _publish,
            child: Text(t.condition_publish),
          ),
        ),
      ),
    );
  }
}
