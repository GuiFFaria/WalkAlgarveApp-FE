import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/api_error_message.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';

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
    final url = Uri.parse(
      '${dotenv.env['API_BASE_URL']}/auth/change-password/',
    );
    setState(() => _isLoading = true);

    http.Response? response;
    try {
      response = await sendAuthorized(
        (headers) => http.post(
          url,
          headers: headers,
          body: jsonEncode({'current_password': current, 'new_password': next}),
        ),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextFieldWidget(
                controller: _current,
                label: t.current_password_label,
                obscure: true,
              ),
              const SizedBox(height: 18),
              AuthTextFieldWidget(
                controller: _new,
                label: t.new_password_label,
                obscure: true,
              ),
              const SizedBox(height: 18),
              AuthTextFieldWidget(
                controller: _confirm,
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
    );
  }
}
