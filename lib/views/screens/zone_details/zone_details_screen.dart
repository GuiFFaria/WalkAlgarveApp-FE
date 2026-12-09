import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/photo_placeholder/photo_placeholder_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/components/zone_tags/zone_tags_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/helpers/app_routes.dart';
import 'package:walk_algarve_app/views/helpers/zone_helper.dart';
import 'package:walk_algarve_app/views/helpers/zone_unlock.dart';
import 'package:walk_algarve_app/views/screens/trails_list/trails_list_screen.dart';
import 'package:walk_algarve_app/views/screens/zone_details/unlock_zone_sheet.dart';

class ZoneDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> zone;

  /// Called once the zone is unlocked, even if this screen was closed meanwhile.
  final VoidCallback? onUnlocked;

  const ZoneDetailsScreen({super.key, required this.zone, this.onUnlocked});

  @override
  State<ZoneDetailsScreen> createState() => _ZoneDetailsScreenState();
}

class _ZoneDetailsScreenState extends State<ZoneDetailsScreen> {
  bool _confirming = false;
  bool _unlocking = false;
  bool _justUnlocked = false;

  /// Why the last attempt did not unlock the zone.
  UnlockOutcome? _problem;

  Map<String, dynamic> get zone =>
      _justUnlocked ? {...widget.zone, 'user_have': true} : widget.zone;

  Future<void> _confirmUnlock() async {
    if (_confirming || _unlocking) return;
    _confirming = true;
    final locale = context.read<LocaleProvider>().locale.languageCode;
    final confirmed = await confirmUnlockZone(
      context,
      ZoneHelper.name(zone, locale),
    );
    _confirming = false;
    if (confirmed && mounted) await _unlock();
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    final auth = context.read<AuthProvider>();
    final onUnlocked = widget.onUnlocked;
    setState(() {
      _unlocking = true;
      _problem = null;
    });

    final outcome = await unlockZone(
      widget.zone['id'],
      refreshToken: auth.tryRefreshAccessToken,
    );

    final unlocked = outcome == UnlockOutcome.unlocked;
    if (unlocked) onUnlocked?.call();
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      _justUnlocked = unlocked;
      _problem = unlocked ? null : outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = context.watch<LocaleProvider>().locale.languageCode;
    final theme = Theme.of(context);

    return Scaffold(
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  // Shrinks when a tall bottom bar leaves little room.
                  height: math.min(320, constraints.maxHeight * 0.6),
                  child: _buildPhoto(context),
                ),
                // Only the text scrolls, so it never runs under the status bar.
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ZoneHelper.name(zone, locale),
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 14),
                        ZoneTagsWidget(zone: zone),
                        const SizedBox(height: 22),
                        Text(
                          translations.aboutZone,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          ZoneHelper.description(
                            zone,
                            locale,
                            fallback: translations.no_description,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: SquareIconButtonWidget(
                icon: Icons.chevron_left,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: _buildAction(context),
        ),
      ),
    );
  }

  Widget _buildPhoto(BuildContext context) {
    final photo = ZoneHelper.photo(zone);
    final placeholder = PhotoPlaceholderWidget(
      icon: ZoneHelper.isUnlocked(zone)
          ? Icons.image_outlined
          : Icons.lock_outline,
      caption: AppLocalizations.of(context)!.zone_photo,
    );
    if (photo.isEmpty) return placeholder;

    return Image.network(
      photo,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const CenteredSpinner(),
      errorBuilder: (_, __, ___) => placeholder,
    );
  }

  Widget _buildAction(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;

    if (ZoneHelper.isUnlocked(zone)) {
      return FilledButton(
        onPressed: () => pushScreen(context, TrailsListScreen(zone: zone)),
        child: Text(translations.viewTrails),
      );
    }

    if (_problem == UnlockOutcome.sessionExpired) {
      return _buildProblem(context, translations.session_expired);
    }

    final failed = _problem == UnlockOutcome.failed;
    final button = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: colors.secondary,
        foregroundColor: colors.onSecondary,
      ),
      onPressed: _unlocking
          ? null
          : failed
              ? _unlock
              : _confirmUnlock,
      icon: _unlocking
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(failed ? Icons.refresh : Icons.lock_outline),
      label: Text(failed ? translations.retry : translations.unlockZone),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed) ...[
          _buildProblem(context, translations.unlock_zone_failed),
          const SizedBox(height: 10),
        ],
        button,
      ],
    );
  }

  Widget _buildProblem(BuildContext context, String message) {
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.error,
        ),
      ),
    );
  }
}
