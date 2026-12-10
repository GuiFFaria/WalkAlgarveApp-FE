import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/utils/api_error_message.dart';
import 'package:walk_algarve_app/data/api/auth_api.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _say(String message) {
    showAppSnackBar(context, message, replace: true);
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context)!;
    final current = _current.text;
    // The API trims the new password, so it is compared and sent trimmed.
    final next = _new.text.trim();
    final confirm = _confirm.text.trim();

    if (current.isEmpty || next.isEmpty || confirm.isEmpty) {
      _say(t.fill_all_fields);
      return;
    }
    if (next != confirm) {
      _say(t.passwords_no_match);
      return;
    }
    if (next == current) {
      _say(t.change_password_same_as_current);
      return;
    }

    if (!await ConnectivityHelper.hasConnection()) {
      if (mounted) _say(t.change_password_offline);
      return;
    }
    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _isLoading = true);

    http.Response? response;
    try {
      response = await changePasswordRequest(
        current,
        next,
        auth.tryRefreshAccessToken,
      );
    } catch (_) {
      // Offline, timed out or refused: the message is the same for all.
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (response == null) {
      _say(t.change_password_failed);
    } else if (response.statusCode == 200) {
      _say(t.change_password_success);
      TextInput.finishAutofillContext();
      Navigator.pop(context);
    } else if (response.statusCode == 401) {
      // Deliberately no sign-out (approved deviation): the renewal can fail on
      // a transient error, and this screen must not end a session over it.
      _say(t.session_expired);
    } else {
      _say(apiErrorMessage(t, response, fallback: t.change_password_failed));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: CustomAppBarWidget(title: t.change_password),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: AutofillGroup(
            // Leaving a form unsent must not offer to save it.
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthTextFieldWidget(
                  controller: _current,
                  autofillHints: const [AutofillHints.password],
                  label: t.current_password_label,
                  obscure: true,
                ),
                const SizedBox(height: 18),
                AuthTextFieldWidget(
                  controller: _new,
                  autofillHints: const [AutofillHints.newPassword],
                  label: t.new_password_label,
                  obscure: true,
                ),
                const SizedBox(height: 18),
                AuthTextFieldWidget(
                  controller: _confirm,
                  autofillHints: const [AutofillHints.newPassword],
                  label: t.confirm_password,
                  obscure: true,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: theme.colorScheme.onPrimary,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(t.change_password),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
