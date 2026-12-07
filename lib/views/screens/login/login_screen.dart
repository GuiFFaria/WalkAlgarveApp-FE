import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/api_error_message.dart';
import 'package:walk_algarve_app/views/screens/home/home_screen.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

import 'package:walk_algarve_app/views/components/auth_text_field/auth_text_field_widget.dart';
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
    String baseUrl = dotenv.env['API_BASE_URL']!;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(translations.fill_all_fields)));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final url = Uri.parse("$baseUrl/auth/login/");
      print("🌍 Sending login request to: $url");

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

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

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(translations.login_success)));

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
          (route) => false,
        );
      } else {
        final errorMessage = apiErrorMessage(
          translations,
          response,
          fallback: translations.login_failed,
        );
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage)));
      }
    } catch (e, stack) {
      print("❌ Exception during login: $e");
      print(stack);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(translations.login_failed)),
      );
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
                Text(translations.login, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 20),
                AuthTextFieldWidget(
                  controller: _emailController,
                  label: translations.email_label,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 18),
                AuthTextFieldWidget(
                  controller: _passwordController,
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
                const SizedBox(height: 28),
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
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: Text(
                        translations.register,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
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
    );
  }
}
