import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:walk_algarve_app/data/api/auth_api.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/utils/api_error_message.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;
  bool _passwordsDiffer = false;
  bool _offline = false;

  Future<bool> _hasInternetConnection() async {
    final hasInternet = await ConnectivityHelper.hasConnection();
    print("🌐 Internet connectivity: $hasInternet");
    return hasInternet;
  }

  Future<void> _registerUser() async {
    final translations = AppLocalizations.of(context)!;
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (username.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      showAppSnackBar(context, translations.fill_all_fields);
      return;
    }

    if (password != confirmPassword) {
      setState(() => _passwordsDiffer = true);
      return;
    }

    final hasInternet = await _hasInternetConnection();
    if (!hasInternet) {
      if (mounted) setState(() => _offline = true);
      return;
    }

    setState(() {
      _offline = false;
      _isLoading = true;
    });

    try {
      final response = await registerRequest(username, email, password);

      print("📦 Response status: ${response.statusCode}");
      print("📦 Response body: ${response.body}");

      if (response.statusCode == 201 || response.statusCode == 200) {
        showAppSnackBar(context, translations.register_success);

        TextInput.finishAutofillContext();
        replaceWithScreen(context, const LoginScreen());
      } else {
        final errorMessage = apiErrorMessage(
          translations,
          response,
          fallback: translations.register_failed,
        );
        showAppSnackBar(context, errorMessage);
      }
    } catch (e) {
      print("❌ Exception during registration: $e");
      showAppSnackBar(context, translations.register_failed);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _clearMismatch(String _) {
    if (_passwordsDiffer) setState(() => _passwordsDiffer = false);
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: AutofillGroup(
          // Leaving a form unsent must not offer to save it.
          onDisposeAction: AutofillContextAction.cancel,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SquareIconButtonWidget(
                    icon: Icons.chevron_left,
                    tooltip: translations.back,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          translations.register,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 16),
                        AuthTextFieldWidget(
                          controller: _usernameController,
                          autofillHints: const [AutofillHints.nickname],
                          label: translations.username_label,
                        ),
                        const SizedBox(height: 16),
                        AuthTextFieldWidget(
                          controller: _emailController,
                          autofillHints: const [
                            AutofillHints.username,
                            AutofillHints.email,
                          ],
                          label: translations.email_label,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 16),
                        AuthTextFieldWidget(
                          controller: _passwordController,
                          autofillHints: const [AutofillHints.newPassword],
                          label: translations.password_label,
                          obscure: true,
                          onChanged: _clearMismatch,
                        ),
                        const SizedBox(height: 16),
                        AuthTextFieldWidget(
                          controller: _confirmPasswordController,
                          autofillHints: const [AutofillHints.newPassword],
                          label: translations.confirm_password,
                          obscure: true,
                          onChanged: _clearMismatch,
                          errorText: _passwordsDiffer
                              ? translations.passwords_no_match
                              : null,
                        ),
                        if (_offline) ...[
                          const SizedBox(height: 20),
                          OfflineBannerWidget(
                            message: translations.register_requires_internet,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _isLoading ? null : _registerUser,
                  child: _isLoading
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: theme.colorScheme.onPrimary,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(translations.register),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
