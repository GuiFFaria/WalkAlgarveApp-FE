import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/achievements_store.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/badge_unlocks.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

/// The signed-in user's points, badges and passport, and the badges unlocked
/// since the user last saw them.
class AchievementsProvider extends ChangeNotifier {
  AchievementsProvider({
    required this.refreshToken,
    Listenable? account,
    this.onBadgeUnlocked,
  }) : _store = AchievementsStore(refreshToken: refreshToken),
       _account = account {
    WalkStore.saves.addListener(refresh);
    _account?.addListener(_accountChanged);
  }

  final Future<bool> Function() refreshToken;

  /// Told of each badge found unlocked and not yet seen, with the account.
  final Future<void> Function(BadgeStatus badge, Object? userId)?
  onBadgeUnlocked;
  final AchievementsStore _store;
  final Listenable? _account;

  AchievementsResult? _result;
  final List<BadgeStatus> _pending = [];
  Object? _userId;
  int _reading = 0;

  /// Null until the first reading ends.
  AchievementsResult? get result => _result;

  /// The account the shown data belongs to, null when signed out.
  Object? get userId => _userId;

  /// Unlocked and not yet celebrated, in the API's track and tier order.
  List<BadgeStatus> get pending => List.unmodifiable(_pending);

  @override
  void dispose() {
    WalkStore.saves.removeListener(refresh);
    _account?.removeListener(_accountChanged);
    super.dispose();
  }

  /// Reads again, keeping what is shown if the reading fails.
  Future<void> refresh() async {
    // Only the latest reading counts, whatever order the replies come in.
    final reading = ++_reading;
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return _reset();
    if (userId != _userId) _switchTo(userId);

    var result = await _store.loadAchievements();
    if (reading != _reading || signedInUserId(prefs) != userId) return;

    final shown = _result?.data;
    if (result.data == null && shown != null) {
      final status = result.status;
      if (status == AchievementsStatus.failed ||
          status == AchievementsStatus.offline) {
        result = AchievementsResult(status, shown);
      }
    }
    if (result.status == AchievementsStatus.loaded) {
      await _collectUnlocks(prefs, userId, result.data!);
      if (reading != _reading) return;
    }
    _result = result;
    notifyListeners();
  }

  /// Marks a celebrated badge as seen for [userId], the account that saw it,
  /// so it is never celebrated again. Does nothing if the account has changed.
  Future<void> acknowledge(BadgeStatus badge, Object? userId) async {
    if (userId == null || userId != _userId) return;
    final prefs = await SharedPreferences.getInstance();
    final seen = AchievementsStore.seenBadges(prefs, userId) ?? <String>{};
    // Saved before leaving the queue, so a reading in between can't queue it.
    await AchievementsStore.saveSeenBadges(prefs, userId, {...seen, badge.key});
    if (userId != _userId) return;
    _pending.removeWhere((b) => b.key == badge.key);
    notifyListeners();
  }

  Future<void> _collectUnlocks(
    SharedPreferences prefs,
    Object? userId,
    Achievements data,
  ) async {
    final seen = AchievementsStore.seenBadges(prefs, userId);
    final diff = BadgeUnlocks.diff(data.badges, seen);
    // The first reading of an account only records what it already holds.
    if (seen == null) {
      await AchievementsStore.saveSeenBadges(prefs, userId, diff.unlockedKeys);
      return;
    }
    for (final badge in diff.fresh) {
      if (!_pending.any((b) => b.key == badge.key)) _pending.add(badge);
      await onBadgeUnlocked?.call(badge, userId);
    }
  }

  void _switchTo(Object userId) {
    _userId = userId;
    _result = null;
    _pending.clear();
  }

  void _reset() {
    _userId = null;
    _result = null;
    _pending.clear();
    notifyListeners();
  }

  Future<void> _accountChanged() async {
    final userId = signedInUserId(await SharedPreferences.getInstance());
    if (userId == _userId) return;
    _reading++;
    if (userId == null) return _reset();
    _switchTo(userId);
    notifyListeners();
    // Reading at sign-in records the badges held before any walk can unlock one.
    await refresh();
  }
}
