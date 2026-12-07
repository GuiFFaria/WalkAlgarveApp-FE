import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/screens/landing/landingpage_screen.dart';
import 'package:walk_algarve_app/views/screens/home/home_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.lookup = InternetAddress.lookup});

  /// Replaced in tests, which run without internet.
  final Future<List<InternetAddress>> Function(String host) lookup;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.loadToken();

    bool isOnline = true;
    try {
      final result = await widget.lookup('example.com');
      if (result.isEmpty || result[0].rawAddress.isEmpty) {
        isOnline = false;
      }
    } catch (_) {
      isOnline = false;
    }

    await Future.delayed(const Duration(milliseconds: 800));

    // An expired session has already sent the user to login.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;

    if (authProvider.isLoggedIn) {
      print("User is logged in, navigating to HomeScreen");
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      if (!isOnline) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.no_connection_login),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LandingpageScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppTheme.brandDark,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo_dark.png',
              width: 220,
              semanticLabel: 'Walk Algarve',
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              translations.loading,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
