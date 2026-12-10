import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:walk_algarve_app/data/api/zones_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/services/authorized_request.dart';
import 'package:walk_algarve_app/data/stores/profile_changes.dart';
import 'package:walk_algarve_app/data/stores/profile_stats.dart';
import 'package:walk_algarve_app/utils/zone_helper.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/screen_header/screen_header_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/components/zone_card/zone_card_widget.dart';
import 'package:walk_algarve_app/views/screens/zones_list/components/municipality_filter_sheet.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';

class ZonesListScreen extends StatefulWidget {
  const ZonesListScreen({super.key});

  @override
  State<ZonesListScreen> createState() => _ZonesListScreenState();
}

class _ZonesListScreenState extends State<ZonesListScreen> {
  List<Map<String, dynamic>> allZones = [];

  List<int> userZones = [];
  List<String> municipios = [];

  bool isLoading = true;
  bool isOffline = false;

  String? selectedMunicipio;

  late final AuthProvider _auth;

  /// Only the latest reading counts, whatever order the replies come in.
  int _reading = 0;

  List<Map<String, dynamic>> get visibleZones => selectedMunicipio == null
      ? allZones
      : allZones
          .where((z) => ZoneHelper.municipality(z) == selectedMunicipio)
          .toList();

  @override
  void initState() {
    super.initState();
    // Read here, while the screen is certainly still open.
    _auth = context.read<AuthProvider>();
    loadZones();
  }

  /// 🌐 Fluxo geral de carregamento
  Future<void> loadZones() async {
    final reading = ++_reading;
    if (isLoading) await _showSavedZones(reading);

    final hasInternet = await ConnectivityHelper.hasConnection();

    if (hasInternet) {
      await fetchZonesFromApi(reading);
    } else {
      await loadZonesFromCache(reading);
    }

    if (mounted && reading == _reading) setState(() => isLoading = false);
  }

  /// Shows what was saved while the reply is awaited. Without the saved owned
  /// zones every zone would look locked, so nothing is shown then.
  Future<void> _showSavedZones(int reading) async {
    // An unreadable copy must not keep the zones from being asked for.
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = _savedZones(prefs);
      if (saved == null || saved.isEmpty) return;
      if (ProfileStats.cachedZones(prefs) == null) return;
      if (!mounted || reading != _reading) return;
      setState(() {
        allZones = saved;
        restoreUserZones(prefs);
        mergeZonesWithOwnership();
        isLoading = false;
      });
    } catch (e) {
      // The error's own text can quote what was saved.
      DebugLogger.error('ZonesList', 'Saved zones not read: ${e.runtimeType}');
    }
  }

  List<Map<String, dynamic>>? _savedZones(SharedPreferences prefs) {
    final cached = prefs.getString('cached_zones');
    return cached == null ? null : _zonesFrom(jsonDecode(cached) as List);
  }

  List<Map<String, dynamic>> _zonesFrom(List<dynamic> zones) => zones
      .map<Map<String, dynamic>>((z) => Map<String, dynamic>.from(z))
      .toList();

  /// 🌍 API: Obtém todas as zonas + zonas do utilizador
  Future<void> fetchZonesFromApi(int reading) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = signedInUserId(prefs);
      final unlockMark = ProfileStats.unlockMark;

      /// Request ZONES
      final zonesResponse = await fetchZones();

      /// Request USER ZONES
      // If it can't be renewed, the request fails and the saved zones are kept.
      await _auth.ensureFreshToken();
      final userZonesResponse = await fetchUserZones();
      if (reading != _reading) return;

      // Held back until both are in: the list on screen never sees one
      // without the other.
      List<Map<String, dynamic>>? fetched;

      /// ---------------- ZONES ----------------
      if (zonesResponse.statusCode == 200) {
        final decoded = jsonDecode(zonesResponse.body);
        fetched = _zonesFrom(
            decoded is List ? decoded : decoded["zones"] ?? const []);
        await prefs.setString('cached_zones', jsonEncode(fetched));
      }

      /// ---------------- USER ZONES ----------------
      List<Object?>? owned;
      if (userZonesResponse.statusCode == 200) {
        owned = jsonDecode(userZonesResponse.body)["zones_owned"] ?? const [];
        await ProfileStats.saveZones(
          ProfileStats.withUnlocksSince(unlockMark, userId, owned!),
          userId,
        );
        profileChanges.value++;
      }

      if (fetched == null) {
        await loadZonesFromCache(reading);
        return;
      }
      if (reading != _reading) return;

      allZones = fetched;
      // Read last, so that a zone unlocked meanwhile is among them.
      if (owned == null) {
        restoreUserZones(prefs);
      } else {
        userZones = List<int>.from(
            ProfileStats.withUnlocksSince(unlockMark, userId, owned));
      }
      mergeZonesWithOwnership();
      isOffline = false;
    } catch (e) {
      await loadZonesFromCache(reading);
    }
  }

  /// 💾 Carrega valores armazenados localmente
  Future<void> loadZonesFromCache(int reading) async {
    final prefs = await SharedPreferences.getInstance();
    if (reading != _reading) return;

    allZones = _savedZones(prefs) ?? allZones;
    restoreUserZones(prefs);

    mergeZonesWithOwnership();
    isOffline = true;
  }

  void restoreUserZones(SharedPreferences prefs) {
    final saved = ProfileStats.cachedZones(prefs);
    if (saved != null) userZones = List<int>.from(saved);
  }

  /// 🔄 Marca zonas que o user possui
  void mergeZonesWithOwnership() {
    allZones = allZones.map((zone) {
      return {
        ...zone,
        "user_have": userZones.contains(zone["id"]),
      };
    }).toList();

    municipios = allZones
        .map(ZoneHelper.municipality)
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    // A refresh keeps the filter, unless its municipality is gone.
    if (!municipios.contains(selectedMunicipio)) selectedMunicipio = null;
  }

  void markUnlocked(int zoneId) {
    if (!mounted) return;
    setState(() {
      userZones = [...userZones, zoneId];
      mergeZonesWithOwnership();
    });
  }

  void openMunicipalityFilter() {
    showMunicipalityFilterSheet(
      context,
      municipalities: municipios,
      selected: selectedMunicipio,
      onSelected: (municipality) =>
          setState(() => selectedMunicipio = municipality),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No visible bar; it keeps the status bar readable in both themes.
      appBar: AppBar(toolbarHeight: 0),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return ScreenHeaderWidget(
      overline: translations.welcome,
      title: translations.zones,
      actions: [
        const LanguageSwitchWidget(),
        SquareIconButtonWidget(
          icon: Icons.filter_list,
          tooltip: translations.select_municipality,
          onPressed: openMunicipalityFilter,
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    if (isLoading) {
      return const ListSkeletonWidget.cards();
    }

    final zones = visibleZones;
    final banner = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: OfflineBannerWidget(message: translations.offline_zones),
    );

    if (zones.isEmpty) {
      return Column(
        children: [
          if (isOffline)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: banner,
            ),
          Expanded(
            child: EmptyStateWidget(
              icon: Icons.terrain_outlined,
              title: translations.no_zones_available,
            ),
          ),
        ],
      );
    }

    final owned = zones.where(ZoneHelper.isUnlocked).toList();
    final others = zones.where((z) => !ZoneHelper.isUnlocked(z)).toList();

    List<Widget> group(String title, List<Map<String, dynamic>> members) => [
          if (members.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final zone in members)
              ZoneCardWidget(
                zone,
                key: ValueKey(zone["id"]),
                onUnlocked: () => markUnlocked(zone["id"]),
              ),
          ],
        ];

    return RefreshIndicator(
      onRefresh: loadZones,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        children: [
          if (isOffline) banner,
          ...group(translations.your_zones, owned),
          ...group(translations.other_zones, others),
        ],
      ),
    );
  }
}
