import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/helpers/weekly_summary.dart';

/// The signed-in user's two notification choices, and what follows from them:
/// the badge notification and the weekly summary, both off until turned on.
class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({
    required this.service,
    required this.walks,
    required this.locale,
    Listenable? account,
    DateTime Function()? now,
    bool Function()? inForeground,
  }) : _account = account,
       _now = now ?? DateTime.now,
       _inForeground = inForeground ?? _appIsOpen {
    WalkStore.saves.addListener(_walkSaved);
    locale.addListener(_languageChanged);
    _account?.addListener(_accountChanged);
    _lifecycle = AppLifecycleListener(onResume: _resumed);
    unawaited(_accountChanged());
  }

  final NotificationsService service;
  final WalkStore walks;
  final LocaleProvider locale;
  final Listenable? _account;
  final DateTime Function() _now;
  final bool Function() _inForeground;
  late final AppLifecycleListener _lifecycle;

  static const _badgesPrefix = 'notify_badges_';
  static const _weeklyPrefix = 'notify_weekly_';
  static const _notifiedPrefix = 'notified_badges_';

  Object? _userId;
  bool _badges = false;
  bool _weekly = false;
  bool _blocked = false;
  int _scheduling = 0;

  bool get badgesEnabled => _badges;
  bool get weeklyEnabled => _weekly;

  /// True after the system refused the permission a toggle needs, until it is
  /// granted in the device settings.
  bool get blocked => _blocked;

  static bool _appIsOpen() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WalkStore.saves.removeListener(_walkSaved);
    locale.removeListener(_languageChanged);
    _account?.removeListener(_accountChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> setBadges(bool on) =>
      _set(on, _badgesPrefix, (v) => _badges = v);

  Future<void> setWeekly(bool on) async {
    await _set(on, _weeklyPrefix, (v) => _weekly = v);
    await _scheduleWeekly();
  }

  Future<void> _set(bool on, String prefix, void Function(bool) apply) async {
    final userId = _userId;
    if (userId == null) return;
    if (on && !await _allowed()) {
      notifyListeners();
      return;
    }
    if (userId != _userId) return;
    apply(on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$prefix$userId', on);
    notifyListeners();
  }

  /// Asks only when the permission is missing, and remembers a refusal.
  Future<bool> _allowed() async {
    final granted =
        await service.hasPermission() || await service.requestPermission();
    _blocked = !granted;
    return granted;
  }

  /// Turns the choices off if the user took the permission away.
  Future<void> recheckPermission() async {
    if (_userId == null) return;
    if (await service.hasPermission()) {
      if (_blocked) {
        _blocked = false;
        notifyListeners();
      }
      return;
    }
    if (!_badges && !_weekly) return;
    final userId = _userId;
    _badges = false;
    _weekly = false;
    _blocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_badgesPrefix$userId', false);
    await prefs.setBool('$_weeklyPrefix$userId', false);
    await service.cancelAll();
    notifyListeners();
  }

  /// Called for each badge the achievements reading finds unlocked and unseen.
  /// While the app is open the celebration covers it, and either way a badge
  /// is announced once.
  Future<void> badgeUnlocked(BadgeStatus badge, Object? userId) async {
    if (userId == null || userId != _userId || !_badges) return;
    final prefs = await SharedPreferences.getInstance();
    final notified = prefs.getStringList('$_notifiedPrefix$userId') ?? [];
    if (notified.contains(badge.key)) return;
    // Recorded first, as a second reading may come while this one waits.
    await prefs.setStringList('$_notifiedPrefix$userId', [
      ...notified,
      badge.key,
    ]);
    if (_inForeground()) return;
    await service.showBadge(badge, _strings);
  }

  AppLocalizations get _strings => lookupAppLocalizations(locale.locale);

  /// Schedules the summary of the week before the next Monday 09:00, or
  /// nothing if that week has no completed walk.
  Future<void> reschedule({bool readHistory = false}) async {
    if (!_weekly || _userId == null) return;
    if (readHistory) {
      // Scheduled from what is saved first, as the reading may take a while.
      await _scheduleWeekly();
      await walks.refreshHistory();
    }
    await _scheduleWeekly();
  }

  Future<void> _scheduleWeekly() async {
    final reading = ++_scheduling;
    final userId = _userId;
    if (!_weekly || userId == null) return service.cancelWeekly();

    final window = WeeklySummaryWindow.after(_now(), service.location);
    final km = await walks.distanceBetween(window.from, window.to);
    // A newer request, or another account, has taken over.
    if (reading != _scheduling || userId != _userId || !_weekly) return;

    if (km == null || km <= 0) return service.cancelWeekly();
    await service.scheduleWeekly(km: km, window: window, t: _strings);
  }

  void _walkSaved() => unawaited(_scheduleWeekly());

  void _languageChanged() => unawaited(_scheduleWeekly());

  void _resumed() {
    unawaited(recheckPermission().then((_) => reschedule(readHistory: true)));
  }

  Future<void> _accountChanged() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == _userId) return;
    _scheduling++;
    final previous = _userId;
    _userId = userId;
    // Whatever was scheduled belonged to the account that left.
    if (previous != null) await service.cancelAll();
    if (userId == null) {
      _badges = false;
      _weekly = false;
      _blocked = false;
      return notifyListeners();
    }
    _badges = prefs.getBool('$_badgesPrefix$userId') ?? false;
    _weekly = prefs.getBool('$_weeklyPrefix$userId') ?? false;
    _blocked = false;
    notifyListeners();
    await recheckPermission();
    await reschedule(readHistory: true);
  }
}
