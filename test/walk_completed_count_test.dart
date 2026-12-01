import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

Map<String, dynamic> read(String id) => {
  'client_uuid': id,
  'distance_actual_km': 1.0,
  'duration_actual_min': 10,
};

Map<String, dynamic> queued(
  String id, {
  int userId = 7,
  bool completed = true,
  bool refused = false,
}) => {
  'client_uuid': id,
  'user_id': userId,
  'distance_actual_km': 1.0,
  'duration_actual_min': 10,
  'completed': completed,
  if (refused) 'refused': true,
};

void signIn({
  List<Map<String, dynamic>>? history,
  List<Map<String, dynamic>> waiting = const [],
  int historyOwner = 7,
}) {
  SharedPreferences.setMockInitialValues({
    'user': jsonEncode({'id': 7}),
    if (history != null)
      'cached_walk_history': jsonEncode({
        'user_id': historyOwner,
        'walks': history,
      }),
    'pending_walks': jsonEncode(waiting),
  });
}

void main() {
  final store = WalkStore(refreshToken: () async => false);

  test('is null when the history was never read', () async {
    signIn(waiting: [queued('a')]);

    expect(await store.completedCount(), isNull);
  });

  test('is zero for a history without completed walks', () async {
    signIn(history: []);

    expect(await store.completedCount(), 0);
  });

  test('counts each walk of the same trail', () async {
    signIn(history: [read('a'), read('b')]);

    expect(await store.completedCount(), 2);
  });

  test('adds the completed walks still waiting to be sent', () async {
    signIn(history: [read('a')], waiting: [queued('b')]);

    expect(await store.completedCount(), 2);
  });

  test('counts a walk both read and still queued once', () async {
    signIn(history: [read('a')], waiting: [queued('a')]);

    expect(await store.completedCount(), 1);
  });

  test('leaves out queued walks that are not completed or were refused', () async {
    signIn(
      history: [read('a')],
      waiting: [
        queued('b', completed: false),
        queued('c', refused: true),
      ],
    );

    expect(await store.completedCount(), 1);
  });

  test('leaves out another account\'s walks', () async {
    signIn(history: [read('a')], waiting: [queued('b', userId: 8)]);

    expect(await store.completedCount(), 1);
  });

  test('is null when the history belongs to another account', () async {
    signIn(history: [read('a')], historyOwner: 8);

    expect(await store.completedCount(), isNull);
  });
}
