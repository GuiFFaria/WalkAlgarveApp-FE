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
  AchievementsProvider({required this.refreshToken, Listenable? account})
    : _store = AchievementsStore(refreshToken: refreshToken),
      _account = account {
    WalkStore.saves.addListener(refresh);
    _account?.addListener(_accountChanged);
  }

  final Future<bool> Function() refreshToken;
  final AchievementsStore _store;
  final Listenable? _account;

  AchievementsResult? _result;
  final List<BadgeStatus> _pending = [];
  Object? _userId;
  int _reading = 0;

  /// Null until the first reading ends.
  AchievementsResult? get result => _result;

  /// Unlocked and not yet celebrated, oldest first.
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

  /// Marks a celebrated badge as seen, so it is never celebrated again.
  Future<void> acknowledge(BadgeStatus badge) async {
    _pending.removeWhere((b) => b.key == badge.key);
    final prefs = await SharedPreferences.getInstance();
    final seen = AchievementsStore.seenBadges(prefs, _userId) ?? <String>{};
    await AchievementsStore.saveSeenBadges(prefs, _userId, {
      ...seen,
      badge.key,
    });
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
    userId == null ? _reset() : _switchTo(userId);
    notifyListeners();
  }
}
