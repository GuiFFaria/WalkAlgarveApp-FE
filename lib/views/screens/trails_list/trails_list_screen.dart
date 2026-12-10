import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:walk_algarve_app/data/api/trails_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/data/stores/favorites_store.dart';
import 'package:walk_algarve_app/data/stores/trail_cache.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/utils/zone_helper.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/screen_header/screen_header_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/trail_card/trail_card_widget.dart';
import 'package:walk_algarve_app/views/screens/trails_list/helpers/trail_filter.dart';
import 'package:walk_algarve_app/views/screens/trails_list/components/trail_filter_chips.dart';
import 'package:walk_algarve_app/views/screens/trails_list/components/trail_filter_sheet.dart';

class TrailsListScreen extends StatefulWidget {
  final Map<String, dynamic> zone;

  const TrailsListScreen({super.key, required this.zone});

  @override
  State<TrailsListScreen> createState() => _TrailsListScreenState();
}

class _TrailsListScreenState extends State<TrailsListScreen> {
  List<Map<String, dynamic>> trails = [];
  bool isLoading = true;
  bool isOffline = false;

  // Never applied to [trails] itself, which is what gets cached.
  TrailFilter filter = const TrailFilter();
  final _search = TextEditingController();

  late final AuthProvider _auth;
  late final FavoritesStore _favorites;

  /// Only the latest reading counts, whatever order the replies come in.
  int _reading = 0;

  /// Hearts tapped since the latest reading began, which its reply may not
  /// know of.
  final _tapped = <Object?, bool>{};

  int get zoneId => widget.zone["id"];
  String get cacheKey => TrailCache.key(zoneId);

  @override
  void initState() {
    super.initState();
    // Built here, while the screen is certainly still open.
    _auth = context.read<AuthProvider>();
    _favorites = FavoritesStore(refreshToken: _auth.tryRefreshAccessToken);
    loadTrails();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _matching(TrailFilter filter, String locale) =>
      filterTrails(trails, filter, query: _search.text, locale: locale);

  Future<void> openFilters(String locale) async {
    FocusScope.of(context).unfocus();
    final chosen = await showTrailFilterSheet(
      context,
      filter: filter,
      trails: trails,
      locale: locale,
      count: (draft) => _matching(draft, locale).length,
    );
    if (chosen != null && mounted) setState(() => filter = chosen);
  }

  void clearSearchAndFilters() {
    setState(() {
      _search.clear();
      filter = TrailFilter(sort: filter.sort);
    });
  }

  /// 🌐 Carrega trilhos (API se online, cache se offline)
  Future<void> loadTrails() async {
    final reading = ++_reading;
    _tapped.clear();
    // The saved list stays on screen while the reply is awaited.
    if (isLoading) await _showSavedTrails(reading);
    final hasInternet = await ConnectivityHelper.hasConnection();

    if (hasInternet) {
      // The API shows an expired token no favorites, without an error.
      final signedIn = await _auth.ensureFreshToken();
      // First, so the list already includes the changes made offline.
      if (signedIn) await _favorites.sync();
      await fetchTrailsFromApi(reading, keepSavedFavorites: !signedIn);
    } else {
      await loadTrailsFromCache(reading);
    }

    if (mounted && reading == _reading) setState(() => isLoading = false);
  }

  /// 🛰️ Busca trilhos da API
  Future<void> fetchTrailsFromApi(
    int reading, {
    bool keepSavedFavorites = false,
  }) async {
    try {
      final response = await fetchTrailsOfZone(zoneId);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        final List<dynamic> loaded;
        if (decoded is List) {
          debugPrint("✅ Trilhos carregados da API (${decoded.length})");
          loaded = decoded;
        } else if (decoded is Map && decoded.containsKey("features")) {
          loaded = decoded["features"] as List;
        } else {
          throw Exception("Formato inesperado: ${decoded.runtimeType}");
        }
        await _showTrails(
          reading,
          loaded,
          offline: false,
          favorites: keepSavedFavorites ? await _savedFavorites() : const {},
        );
      } else {
        debugPrint("⚠️ Falha no carregamento da API: ${response.statusCode}");
        await loadTrailsFromCache(reading);
      }
    } catch (e) {
      // The error's own text can quote the reply.
      DebugLogger.error('TrailsList', 'Trails not read: ${e.runtimeType}');
      await loadTrailsFromCache(reading);
    }
  }

  Future<void> _showSavedTrails(int reading) async {
    // An unreadable copy must not keep the trails from being asked for.
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(cacheKey);
      if (cached == null) return;
      final saved = jsonDecode(cached) as List;
      if (saved.isEmpty) return;
      await _showTrails(reading, saved, offline: false);
    } catch (e) {
      // The error's own text can quote what was saved.
      DebugLogger.error('TrailsList', 'Saved trails not read: ${e.runtimeType}');
    }
  }

  /// 💾 Carrega do cache
  Future<void> loadTrailsFromCache(int reading) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(cacheKey);
    if (cached != null) {
      await _showTrails(reading, jsonDecode(cached) as List, offline: true);
    } else if (reading == _reading) {
      trails = [];
      isOffline = true;
    }
  }

  Future<Map<Object?, bool>> _savedFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(cacheKey);
    if (cached == null) return const {};
    return {
      for (final trail
          in List<Map<String, dynamic>>.from(jsonDecode(cached)))
        trail["id"]: TrailHelper.isFavorite(trail),
    };
  }

  /// Shows the trails with [favorites] in place of the ones they came with, and
  /// the changes still waiting to be sent, then the hearts just tapped, over
  /// both.
  Future<void> _showTrails(
    int reading,
    List<dynamic> loaded, {
    required bool offline,
    Map<Object?, bool> favorites = const {},
  }) async {
    final wanted = {...favorites, ...await _favorites.pending(), ..._tapped};
    final list = List<Map<String, dynamic>>.from(loaded);
    for (final trail in list) {
      final favorite = wanted[trail["id"]];
      if (favorite != null) TrailHelper.setFavorite(trail, favorite);
    }

    if (!mounted || reading != _reading) return;
    setState(() {
      trails = list;
      isOffline = offline;
      isLoading = false;
    });
    await _saveTrails();
  }

  Future<void> _saveTrails() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(cacheKey, jsonEncode(trails));
  }

  Future<void> _markFavorite(Object? trailId, bool favorite) async {
    _tapped[trailId] = favorite;
    for (final trail in trails) {
      if (trail["id"] == trailId) TrailHelper.setFavorite(trail, favorite);
    }
    if (mounted) setState(() {});
    await _saveTrails();
  }

  Future<void> toggleFavorite(Map<String, dynamic> trail) async {
    final trailId = trail["id"];
    final favorite = !TrailHelper.isFavorite(trail);
    await _markFavorite(trailId, favorite);
    final outcome = await _favorites.setFavorite(trailId, favorite);

    // A later tap has its own answer.
    final tappedAgain = trails.any(
      (t) => t["id"] == trailId && TrailHelper.isFavorite(t) != favorite,
    );
    if (tappedAgain) return;

    if (outcome == FavoriteOutcome.rejected) {
      await _markFavorite(trailId, !favorite);
      return;
    }
    if (!mounted) return;

    final translations = AppLocalizations.of(context)!;
    final message = switch (outcome) {
      FavoriteOutcome.saved => favorite
          ? translations.favorite_added
          : translations.favorite_removed,
      FavoriteOutcome.queued => favorite
          ? translations.favorite_added_offline
          : translations.favorite_removed_offline,
      _ => translations.session_expired,
    };
    showAppSnackBar(context, message, duration: const Duration(seconds: 2));
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = context.watch<LocaleProvider>().locale.languageCode;

    return Scaffold(
      // No visible bar; it keeps the status bar readable in both themes.
      appBar: AppBar(toolbarHeight: 0, automaticallyImplyLeading: false),
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeaderWidget(
              leading: SquareIconButtonWidget(
                icon: Icons.chevron_left,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
              title: translations.trails,
              subtitle: translations.zone_subtitle(
                ZoneHelper.name(widget.zone, locale),
              ),
              actions: [
                const LanguageSwitchWidget(),
                if (!isLoading && trails.isNotEmpty)
                  Badge.count(
                    count: filter.activeCount,
                    isLabelVisible: filter.activeCount > 0,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    textColor: Theme.of(context).colorScheme.onPrimary,
                    child: SquareIconButtonWidget(
                      icon: Icons.filter_list,
                      tooltip: translations.filters,
                      onPressed: () => openFilters(locale),
                    ),
                  ),
              ],
            ),
            Expanded(child: _buildBody(context, locale)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, String locale) {
    final translations = AppLocalizations.of(context)!;

    if (isLoading) {
      return const ListSkeletonWidget.cards();
    }

    final banner = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: OfflineBannerWidget(message: translations.offline_saved_data),
    );

    if (trails.isEmpty) {
      return Column(
        children: [
          if (isOffline)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: banner,
            ),
          Expanded(
            child: EmptyStateWidget(
              icon: Icons.hiking,
              title: translations.no_trails_available,
            ),
          ),
        ],
      );
    }

    final matches = _matching(filter, locale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: _buildSearchField(translations),
        ),
        // Only the search stays put: with the keyboard open, a small screen
        // has no room to pin the chips too.
        Expanded(
          child: RefreshIndicator(
            onRefresh: loadTrails,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  sliver: SliverList.list(
                    children: [
                      if (filter.activeCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TrailFilterChips(
                            filter: filter,
                            locale: locale,
                            onChanged: (changed) =>
                                setState(() => filter = changed),
                          ),
                        ),
                      if (isOffline) banner,
                      if (matches.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            translations.trails_sorted_by(
                              matches.length,
                              trailSortLabel(filter.sort, translations)
                                  .toLowerCase(),
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      for (final trail in matches)
                        TrailCardWidget(
                          trail,
                          key: ValueKey(trail["id"]),
                          onFavoritePressed: () => toggleFavorite(trail),
                        ),
                    ],
                  ),
                ),
                if (matches.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateWidget(
                      icon: Icons.search_off,
                      title: translations.no_trails_found,
                      body: translations.no_trails_found_body,
                      action: FilledButton(
                        onPressed: clearSearchAndFilters,
                        child: Text(translations.clear_search_and_filters),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(AppLocalizations translations) {
    return TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(
        hintText: translations.search_trails,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: translations.clear_search,
                icon: const Icon(Icons.close),
                onPressed: () => setState(_search.clear),
              ),
      ),
    );
  }
}
