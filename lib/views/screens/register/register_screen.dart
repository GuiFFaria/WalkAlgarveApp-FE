import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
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
    final confirmPassword = _confirmPasswordController.text;
    final String baseUrl = dotenv.env['API_BASE_URL']!;

    if (username.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(translations.fill_all_fields)));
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
      final url = Uri.parse('$baseUrl/auth/register/');
      print("📡 Attempting registration at: $url");

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'email': email,
          'password': password,
        }),
      );

      print("📦 Response status: ${response.statusCode}");
      print("📦 Response body: ${response.body}");

      if (response.statusCode == 201 || response.statusCode == 200) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(translations.register_success)));

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      } else {
        final data = jsonDecode(response.body);
        String errorMessage =
            data['detail'] ??
            data['message'] ??
            data['error'] ??
            translations.register_failed;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage)));
        print("❌ Registration error: $errorMessage");
      }
    } catch (e) {
      print("❌ Exception during registration: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${translations.register_failed}: $e')),
      );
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
                        label: translations.username_label,
                      ),
                      const SizedBox(height: 16),
                      AuthTextFieldWidget(
                        controller: _emailController,
                        label: translations.email_label,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      AuthTextFieldWidget(
                        controller: _passwordController,
                        label: translations.password_label,
                        obscure: true,
                        onChanged: _clearMismatch,
                      ),
                      const SizedBox(height: 16),
                      AuthTextFieldWidget(
                        controller: _confirmPasswordController,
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
    );
  }
}
