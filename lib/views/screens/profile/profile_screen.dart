import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/profile_changes.dart';
import 'package:walk_algarve_app/views/helpers/profile_picture_store.dart';
import 'package:walk_algarve_app/views/helpers/profile_stats.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/achievements/achievements_screen.dart';
import 'package:walk_algarve_app/views/screens/change_password/change_password_screen.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/offline_maps/offline_maps_screen.dart';
import 'package:walk_algarve_app/views/screens/settings/settings_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';

import 'language_sheet.dart';
import 'unsaved_walk_card.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.visible = true});

  /// False while another tab is shown; the totals are read again on return.
  final bool visible;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? username;
  String? email;

  Object? _pictureUser;
  String? _pictureUrl;

  /// The photo just uploaded, shown while its cached copy loads.
  File? _pictureFile;
  bool _pictureFailed = false;
  int _pictureAttempt = 0;
  bool _picking = false;
  Object? _uploadingFor;

  late final WalkStore _walks = WalkStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  late final AuthProvider _auth = context.read<AuthProvider>();
  late final ProfileStats _stats = ProfileStats(
    ensureFreshToken: _auth.ensureFreshToken,
    refreshToken: _auth.tryRefreshAccessToken,
  );
  late final ProfilePictureStore _pictures = ProfilePictureStore(
    refreshToken: _auth.tryRefreshAccessToken,
  );
  Object? _statsUser;
  WalkTotals? _totals;
  int? _completed;
  int? _favorites;
  int? _zones;
  List<RefusedWalk> _refused = const [];

  @override
  void initState() {
    super.initState();
    loadUserData();
    WalkStore.changes.addListener(_showWalks);
    profileChanges.addListener(_statsChanged);
    _auth.addListener(_accountChanged);
    _loadWalks();
    _loadStats();
    _loadPicture();
  }

  @override
  void dispose() {
    WalkStore.changes.removeListener(_showWalks);
    profileChanges.removeListener(_statsChanged);
    _auth.removeListener(_accountChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) {
      _loadWalks();
      _loadStats();
      _retryPicture();
      _loadPicture();
    }
  }

  int _statsRead = 0;

  /// A hidden tab reads again when it is shown.
  void _statsChanged() {
    if (widget.visible) _loadStats();
  }

  /// Drops what was shown for the previous account at once.
  Future<void> _accountChanged() async {
    final userId = signedInUserId(await SharedPreferences.getInstance());
    if (!mounted || userId == _statsUser) return;
    _statsRead++;
    setState(() {
      _statsUser = userId;
      _favorites = _zones = null;
    });
    if (widget.visible) _loadStats();
    _loadPicture();
    await _loadWalks();
  }

  Future<void> _loadStats() async {
    // Only the latest reading counts, whatever order the replies come in.
    final reading = ++_statsRead;
    bool current() => mounted && reading == _statsRead;
    final userId = signedInUserId(await SharedPreferences.getInstance());
    if (!current()) return;
    if (userId != _statsUser) {
      setState(() {
        _statsUser = userId;
        _favorites = _zones = null;
      });
    }

    // Each count is shown as it arrives; one failing leaves the other alone.
    Future<void> load(
      Future<int?> Function() read,
      void Function(int?) show,
    ) async {
      int? count;
      try {
        count = await read();
      } catch (_) {}
      final stillSignedIn =
          signedInUserId(await SharedPreferences.getInstance()) == userId;
      if (!current() || !stillSignedIn) return;
      setState(() => show(count));
    }

    await Future.wait([
      load(() => _stats.favorites(isCurrent: current), (c) => _favorites = c),
      load(() => _stats.zones(isCurrent: current), (c) => _zones = c),
    ]);
  }

  /// Shows the saved totals at once, then those from the latest history.
  Future<void> _loadWalks() async {
    await _showWalks();
    await _walks.refreshHistory();
    await _showWalks();
  }

  Future<void> _showWalks() async {
    final totals = await _walks.totals();
    final completed = await _walks.completedCount();
    final refused = await _walks.refused();
    if (!mounted) return;
    setState(() {
      _totals = totals;
      _completed = completed;
      _refused = refused;
    });
  }

  Future<void> _discardWalk(String clientUuid) async {
    if (!await confirmDiscardWalk(context) || !mounted) return;
    // A message still offering to retry the walk would report it as saved.
    ScaffoldMessenger.of(context).clearSnackBars();
    await _walks.discard(clientUuid);
  }

  Future<void> loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString("user");

    if (userJson != null) {
      final user = jsonDecode(userJson);
      setState(() {
        username = user["username"] ?? "User";
        email = user["email"] ?? "No email available";
      });
    }
  }

  /// An image that failed to load is only tried again by a new widget.
  void _retryPicture() {
    final url = _pictureUrl;
    if (!_pictureFailed || url == null) return;
    _pictureFailed = false;
    CachedNetworkImageProvider(url).evict();
    _pictureAttempt++;
  }

  /// Shows the saved picture at once, then the latest one.
  Future<void> _loadPicture() async {
    await _showPicture();
    await _pictures.refresh();
    await _showPicture();
  }

  /// Shows the signed-in account's picture, with [uploaded] standing in for it.
  Future<void> _showPicture({File? uploaded}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final userId = signedInUserId(prefs);
    final url = ProfilePictureStore.cached(prefs);
    setState(() {
      if (uploaded != null) {
        _pictureFile = uploaded;
      } else if (userId != _pictureUser || url != _pictureUrl) {
        _pictureFile = null;
      }
      _pictureUser = userId;
      _pictureUrl = url;
    });
  }

  Future<void> pickImage() async {
    if (_picking || (_uploadingFor != null && _uploadingFor == _pictureUser)) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return;

    final XFile? picked;
    _picking = true;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
      );
    } on PlatformException {
      _showUploadProblem(PictureUpload.failed);
      return;
    } finally {
      _picking = false;
    }
    if (picked == null || !mounted || signedInUserId(prefs) != userId) return;

    setState(() => _uploadingFor = userId);
    final outcome = await _pictures.upload(userId, picked.path);
    if (!mounted) return;
    if (_uploadingFor == userId) setState(() => _uploadingFor = null);
    // The reply belongs to an account that is no longer signed in.
    if (signedInUserId(prefs) != userId) return;

    if (outcome == PictureUpload.uploaded) {
      await _showPicture(uploaded: File(picked.path));
    } else {
      _showUploadProblem(outcome);
    }
  }

  void _showUploadProblem(PictureUpload outcome) {
    if (!mounted) return;
    final translations = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          PictureUpload.unsupported => translations.profile_picture_unsupported,
          PictureUpload.offline => translations.profile_picture_offline,
          PictureUpload.sessionExpired => translations.session_expired,
          _ => translations.profile_picture_upload_failed,
        }),
      ),
    );
  }

  Widget _picture() {
    final file = _pictureFile;
    final Widget fallback = file != null
        ? Image.file(file, fit: BoxFit.cover)
        : Image.asset(
            "assets/images/profile_placeholder.jpg",
            fit: BoxFit.cover,
          );
    final url = _pictureUrl;

    return ClipOval(
      child: SizedBox.square(
        dimension: 120,
        child: url == null
            ? fallback
            : CachedNetworkImage(
                // Never carries one account's image over to another.
                key: ValueKey((_pictureUser, _pictureAttempt)),
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) {
                  _pictureFailed = true;
                  return fallback;
                },
              ),
      ),
    );
  }

  Future<void> logout() async {
    await context.read<AuthProvider>().logout();

    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  static String _count(int? count) => count == null ? "–" : "$count";

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final totals = _totals;

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.profile),

      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 30),

            Stack(
              children: [
                CircleAvatar(
                  radius: 60,
                  backgroundColor: Colors.grey.shade300,
                  child: _picture(),
                ),

                if (_uploadingFor != null && _uploadingFor == _pictureUser)
                  const Positioned.fill(child: CircularProgressIndicator()),

                Positioned(
                  bottom: 0,
                  right: 4,
                  child: GestureDetector(
                    onTap: pickImage,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.teal,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),

            Text(
              username ?? translations.loading,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 5),

            Text(
              email ?? "",
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
            ),

            const SizedBox(height: 30),

            for (final walk in _refused)
              UnsavedWalkCard(
                key: ValueKey(walk.clientUuid),
                walk: walk,
                onRetry: () =>
                    WalkSaveNotice.of(context).retry(_walks, walk.clientUuid),
                onDiscard: () => _discardWalk(walk.clientUuid),
              ),

            _StatsCard(
              stats: [
                (translations.favorites, _count(_favorites)),
                (translations.completed, _count(_completed)),
                (translations.zones, _count(_zones)),
              ],
            ),

            const SizedBox(height: 12),

            _StatsCard(
              stats: [
                (
                  translations.total_distance,
                  totals == null
                      ? "–"
                      : WalkFormat.distance(totals.distanceKm, locale),
                ),
                (
                  translations.total_time,
                  totals == null ? "–" : WalkFormat.duration(totals.duration),
                ),
              ],
            ),

            const SizedBox(height: 30),

            _ProfileOption(
              icon: Icons.language,
              label: translations.change_language,
              onTap: () => showLanguageSheet(context),
            ),
            _ProfileOption(
              icon: Icons.lock,
              label: translations.change_password,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
              ),
            ),
            _ProfileOption(
              icon: Icons.download,
              label: translations.manage_offline_maps,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OfflineMapsScreen()),
              ),
            ),
            _ProfileOption(
              icon: Icons.history,
              label: translations.trail_history_option,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TrailHistoryScreen()),
              ),
            ),
            _ProfileOption(
              icon: Icons.emoji_events,
              label: translations.achievements_title,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AchievementsScreen()),
              ),
            ),
            _ProfileOption(
              icon: Icons.settings,
              label: translations.settings,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),

            const SizedBox(height: 40),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ElevatedButton.icon(
                onPressed: logout,
                icon: const Icon(Icons.logout),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  minimumSize: const Size(double.infinity, 50),
                ),
                label: Text(
                  translations.logout,
                  style: const TextStyle(fontSize: 18, color: Colors.white),
                ),
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final List<(String, String)> stats;

  const _StatsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, value) in stats)
                Expanded(
                  child: _ProfileStat(label: label, value: value),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ProfileOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(label, style: const TextStyle(fontSize: 16)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
