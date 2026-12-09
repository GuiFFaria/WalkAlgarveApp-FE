import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/context/notifications_provider.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/views/screens/profile/language_sheet.dart';
import 'package:walk_algarve_app/views/screens/trail_map/map_imagery.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  /// The web and some desktops have no settings page to open.
  Future<void> _openAppSettings() async {
    var opened = false;
    try {
      opened = await openAppSettings();
    } catch (e) {
      DebugLogger.error("Settings", "Open app settings", e);
    }
    if (opened || !mounted) return;
    showAppSnackBar(
      context,
      AppLocalizations.of(context)!.settings_cannot_open,
    );
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final isPortuguese = Localizations.localeOf(context).languageCode == 'pt';
    final notifications = context.watch<NotificationsProvider>();

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.settings),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _SettingsCard(
              children: [
                _SettingsTile(
                  icon: Icons.language,
                  title: translations.change_language,
                  subtitle: isPortuguese
                      ? translations.language_portuguese
                      : translations.language_english,
                  trailing: Icons.chevron_right,
                  onTap: () => showLanguageSheet(context),
                ),
              ],
            ),
            _SectionTitle(translations.notifications_section),
            _SettingsCard(
              children: [
                _SettingsSwitchTile(
                  icon: Icons.emoji_events_outlined,
                  title: translations.notification_badges_title,
                  subtitle: translations.notification_badges_subtitle,
                  value: notifications.badgesEnabled,
                  onChanged: notifications.setBadges,
                ),
                _SettingsSwitchTile(
                  icon: Icons.event_note_outlined,
                  title: translations.notification_weekly_title,
                  subtitle: translations.notification_weekly_subtitle,
                  value: notifications.weeklyEnabled,
                  onChanged: notifications.setWeekly,
                ),
                if (notifications.blocked)
                  _SettingsTile(
                    icon: Icons.notifications_off_outlined,
                    title: translations.notification_blocked,
                    subtitle: translations.notification_open_settings,
                    trailing: Icons.open_in_new,
                    onTap: _openAppSettings,
                  ),
              ],
            ),
            _SectionTitle(translations.permissions),
            _SettingsCard(
              children: [
                _SettingsTile(
                  icon: Icons.location_on_outlined,
                  title: translations.permission_location,
                  trailing: Icons.open_in_new,
                  onTap: _openAppSettings,
                ),
                _SettingsTile(
                  icon: Icons.notifications_outlined,
                  title: translations.permission_notifications,
                  trailing: Icons.open_in_new,
                  onTap: _openAppSettings,
                ),
              ],
            ),
            _SectionTitle(translations.about),
            _SettingsCard(
              children: [
                FutureBuilder<PackageInfo>(
                  future: _info,
                  builder: (_, snapshot) {
                    final info = snapshot.data;
                    return _SettingsTile(
                      icon: Icons.info_outline,
                      title: translations.app_version,
                      subtitle: info == null
                          ? "–"
                          : info.buildNumber.isEmpty
                          ? info.version
                          : "${info.version} (${info.buildNumber})",
                    );
                  },
                ),
                _SettingsTile(
                  icon: Icons.map_outlined,
                  title: translations.map_data_credits,
                  subtitle: [
                    MapImagery.fromEnvironment().attribution(translations),
                    if (OfflineMaps.instance.all().isNotEmpty)
                      MapImagery.dgt.attribution(translations),
                  ].join('\n'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;

  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: ListTile.divideTiles(
          context: context,
          tiles: children,
        ).toList(),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final IconData? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.bodyLarge),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: theme.textTheme.bodySmall),
      trailing: trailing == null ? null : Icon(trailing),
      onTap: onTap,
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SwitchListTile(
      secondary: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.bodyLarge),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      value: value,
      onChanged: onChanged,
    );
  }
}
