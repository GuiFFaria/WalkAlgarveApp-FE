import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:walk_algarve_app/data/api/auth_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/utils/api_error_message.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/views/screens/home/home_screen.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
import 'package:walk_algarve_app/views/components/min_touch_area/min_touch_area_widget.dart';
import 'package:walk_algarve_app/views/screens/register/register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;

  Future<void> _loginUser() async {
    print("🔐 [Login] Login button pressed");
    final translations = AppLocalizations.of(context)!;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showAppSnackBar(context, translations.fill_all_fields);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await loginRequest(email, password);

      print("📡 Response status: ${response.statusCode}");
      print("📦 Response body: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final accessToken = data['access'];
        final refreshToken = data['refresh'];
        final user = data['user'];

        print("✅ Access token: ${accessToken != null ? 'OK' : 'null'}");
        print("🔄 Refresh token: ${refreshToken != null ? 'OK' : 'null'}");
        print("👤 User: $user");

        if (accessToken == null || accessToken.isEmpty) {
          throw Exception("Access token not found in response!");
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user', jsonEncode(user));
        // Without the new refresh token, an earlier account's would be kept.
        await Provider.of<AuthProvider>(
          context,
          listen: false,
        ).setToken(accessToken, refreshToken: refreshToken ?? '');

        showAppSnackBar(context, translations.login_success);

        TextInput.finishAutofillContext();
        pushScreenAndClear(context, const HomeScreen());
      } else {
        final errorMessage = apiErrorMessage(
          translations,
          response,
          fallback: translations.login_failed,
        );
        showAppSnackBar(context, errorMessage);
      }
    } catch (e, stack) {
      print("❌ Exception during login: $e");
      print(stack);
      showAppSnackBar(context, translations.login_failed);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final onDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: AutofillGroup(
              // Leaving a form unsent must not offer to save it.
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    onDark
                        ? 'assets/images/logo_dark.png'
                        : 'assets/images/logo_light.png',
                    width: 180,
                    semanticLabel: 'Walk Algarve',
                  ),
                  const SizedBox(height: 40),
                  Text(
                    translations.login,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 20),
                  AuthTextFieldWidget(
                    controller: _emailController,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    label: translations.email_label,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 18),
                  AuthTextFieldWidget(
                    controller: _passwordController,
                    autofillHints: const [AutofillHints.password],
                    label: translations.password_label,
                    obscure: true,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isLoading ? null : _loginUser,
                    child: _isLoading
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: theme.colorScheme.onPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(translations.login),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        translations.account,
                        style: theme.textTheme.bodyMedium,
                      ),
                      InkWell(
                        onTap: () {
                          // Closing Register's form would drop the keyboard
                          // from under a field still focused here.
                          FocusManager.instance.primaryFocus?.unfocus();
                          pushScreen(context, const RegisterScreen());
                        },
                        child: MinTouchArea(
                          child: Text(
                            translations.register,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
