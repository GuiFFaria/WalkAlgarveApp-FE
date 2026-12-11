import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// The welcome screen shown to a signed-out user.
class LandingpageScreen extends StatelessWidget {
  const LandingpageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppTheme.brandDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/paisagem.jpg', fit: BoxFit.cover),
          // Darkens the lower half so the logo and title stay readable.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.4, 0.8],
                colors: [
                  AppTheme.brandDark.withValues(alpha: 0),
                  AppTheme.brandDark.withValues(alpha: 0.9),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 44),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.topRight,
                    // The flags' separator takes the theme's text colour, which
                    // needs the theme's surface behind it, not the photo.
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      shape: const StadiumBorder(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: LanguageSwitchWidget(),
                      ),
                    ),
                  ),
                  // Scrolls on a short screen or with large text, starting at
                  // the button.
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SingleChildScrollView(
                        reverse: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/images/logo_dark.png',
                              width: 220,
                              semanticLabel: 'Walk Algarve',
                            ),
                            const SizedBox(height: 24),
                            Text(
                              translations.welcome,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.brandDark,
                                ),
                                onPressed: () {
                                  replaceWithScreen(
                                    context,
                                    const LoginScreen(),
                                  );
                                },
                                child: Text(translations.login),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
