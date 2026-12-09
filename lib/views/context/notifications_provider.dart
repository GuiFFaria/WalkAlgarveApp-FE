import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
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
    _accountChanged();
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
  Future<void> _accountSync = Future.value();
  final _announcing = <String>{};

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
    // On: the history may never have been read, so it is read before the
    // summary is scheduled. Off, or refused: the one scheduled is cancelled.
    await reschedule(readHistory: true);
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
  /// A badge is announced once, and only after the system took it. While the
  /// app is open the celebration covers it, and while the choice is off the
  /// badge is recorded without a notification, so turning the choice on later
  /// does not announce what the user already knew.
  Future<void> badgeUnlocked(BadgeStatus badge, Object? userId) async {
    // A reading can arrive before the account has been settled.
    await _accountSync;
    if (userId == null || userId != _userId) return;
    final prefs = await SharedPreferences.getInstance();
    if (_notified(prefs, userId).contains(badge.key)) return;
    // Another reading of the same badge is already being announced.
    if (!_announcing.add(badge.key)) return;
    try {
      if (_badges && !_inForeground()) {
        if (!await service.showBadge(badge, _strings)) return;
      }
      await _markNotified(prefs, userId, badge.key);
    } finally {
      _announcing.remove(badge.key);
    }
  }

  List<String> _notified(SharedPreferences prefs, Object userId) =>
      prefs.getStringList('$_notifiedPrefix$userId') ?? [];

  Future<void> _markNotified(
    SharedPreferences prefs,
    Object userId,
    String key,
  ) {
    final notified = _notified(prefs, userId);
    if (notified.contains(key)) return Future.value();
    return prefs.setStringList('$_notifiedPrefix$userId', [...notified, key]);
  }

  AppLocalizations get _strings => lookupAppLocalizations(locale.locale);

  /// Schedules the summary of the week before the next Monday 09:00, or
  /// nothing if that week has no completed walk.
  Future<void> reschedule({bool readHistory = false}) async {
    if (!_weekly || _userId == null) return _scheduleWeekly();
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

    // Not scheduled at all rather than at 09:00 in a guessed zone.
    final location = await service.currentLocation();
    if (location == null) return;
    final window = WeeklySummaryWindow.after(_now(), location);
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

  /// One change at a time, so two notifications of the same sign-in or
  /// sign-out can't both act on the old state.
  void _accountChanged() {
    _accountSync = _accountSync
        .then((_) => _applyAccount())
        .catchError(
          (Object e) => DebugLogger.error('Notifications', 'Account', e),
        );
  }

  Future<void> _applyAccount() async {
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
    // Outside the chain: reading the history can take a while.
    unawaited(recheckPermission().then((_) => reschedule(readHistory: true)));
  }
}
