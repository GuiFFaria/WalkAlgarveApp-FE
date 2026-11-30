import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

/// Tells the user when a walk isn't saved, and lets them try again. Made from a
/// screen's context, it keeps working after that screen closes.
class WalkSaveNotice {
  WalkSaveNotice.of(BuildContext context)
    : _messenger = ScaffoldMessenger.of(context),
      _translations = AppLocalizations.of(context)!;

  final ScaffoldMessengerState _messenger;
  final AppLocalizations _translations;

  /// Sends a walk that has just ended or changed.
  Future<void> send(WalkStore walks, Walk walk, {required bool stored}) async {
    if (!stored) return _showNotStored(walks, walk);

    final status = await walks.outcome(walk.clientUuid);
    // An earlier message about the walk no longer holds once it is saved.
    if (status == WalkStatus.saved) return _clear();
    _show(status, () => retry(walks, walk.clientUuid));
  }

  /// Tries a stored walk again and says how it went.
  Future<void> retry(WalkStore walks, String clientUuid) async {
    await walks.allowResend(clientUuid);
    final status = await walks.outcome(clientUuid);
    _show(status, () => retry(walks, clientUuid));
  }

  /// Holds the walk in memory until the phone can store it.
  void _showNotStored(WalkStore walks, Walk walk) {
    _show(WalkStatus.notStored, () async {
      // It may have been stored since, with a rating this copy lacks.
      final stored = await walks.has(walk.clientUuid) || await walks.add(walk);
      stored
          ? await retry(walks, walk.clientUuid)
          : _showNotStored(walks, walk);
    });
  }

  void _clear() {
    if (_messenger.mounted) _messenger.clearSnackBars();
  }

  void _show(WalkStatus status, VoidCallback onRetry) {
    if (!_messenger.mounted) return;

    // A problem the app won't sort out by itself stays until dismissed.
    final stays =
        status == WalkStatus.refused || status == WalkStatus.notStored;

    _clear();
    _messenger.showSnackBar(
      SnackBar(
        content: Text(switch (status) {
          WalkStatus.saved => _translations.walk_saved,
          WalkStatus.waiting => _translations.walk_waiting,
          WalkStatus.refused => _translations.walk_refused,
          WalkStatus.notStored => _translations.walk_not_stored,
        }),
        duration: const Duration(seconds: 6),
        persist: stays,
        showCloseIcon: stays,
        action: status == WalkStatus.saved
            ? null
            : SnackBarAction(label: _translations.retry, onPressed: onRetry),
      ),
    );
  }
}
