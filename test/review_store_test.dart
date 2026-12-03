import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/review_store.dart';

import 'fake_reviews_api.dart';

void connectivity(String result) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [result],
      );
}

Future<T> against<T>(
  Future<http.Response> Function(http.Request) api,
  Future<T> Function() action,
) => http.runWithClient(action, () => MockClient(api));

Future<List<dynamic>> waiting() async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString(ReviewStore.queueKey) ?? '[]');
}

Future<void> signIn(int id) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('user', '{"id": $id}');
}

void main() {
  late ReviewStore store;
  var renewals = 0;
  var renews = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'old',
      'user': '{"id": 7}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connectivity('wifi');
    renewals = 0;
    renews = false;
    store = ReviewStore(
      refreshToken: () async {
        renewals++;
        if (renews) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', 'new');
        }
        return renews;
      },
    );
  });

  Future<PublishOutcome> publish() =>
      store.publish(6, rating: 4, comment: 'Falésias');

  test('publishes the rating and comment signed in', () async {
    final api = FakeReviewsApi();

    final outcome = await against(api.handle, publish);

    expect(outcome, PublishOutcome.published);
    final request = api.requests.single;
    expect(request.url.path, '/api/trails/6/reviews/');
    expect(request.headers['Authorization'], 'Bearer old');
    expect(jsonDecode(request.body), {'rating': 4, 'comment': 'Falésias'});
    expect(await waiting(), isEmpty);
  });

  test('an offline review is published once later', () async {
    final api = FakeReviewsApi();

    expect(await against(unreachable, publish), PublishOutcome.waiting);
    expect(await waiting(), hasLength(1));

    await against(api.handle, () async {
      await store.sync();
      await store.sync();
    });

    expect(api.posted, hasLength(1));
    expect(await waiting(), isEmpty);
  });

  test('a review whose reply was lost is published once', () async {
    final api = FakeReviewsApi();

    await against((request) async {
      await api.handle(request);
      throw http.ClientException('reply lost');
    }, publish);
    await against(api.handle, store.sync);

    expect(api.published, hasLength(1));
    expect(await waiting(), isEmpty);
  });

  test('syncing twice at once publishes one review', () async {
    final api = FakeReviewsApi();
    await against(unreachable, publish);

    await against(api.handle, () => Future.wait([store.sync(), store.sync()]));

    expect(api.published, hasLength(1));
    expect(await waiting(), isEmpty);
  });

  Future<http.Response> reviewedBefore(http.Request _) async =>
      reply({'code': 'already_reviewed'}, 409);

  test('publishing over an earlier review says so and keeps none', () async {
    expect(
      await against(reviewedBefore, publish),
      PublishOutcome.alreadyReviewed,
    );
    expect(await waiting(), isEmpty);
  });

  test('a waiting review the API already has is dropped', () async {
    await against(unreachable, publish);

    await against(reviewedBefore, store.sync);

    expect(await waiting(), isEmpty);
  });

  test('a sync does not send a review being published', () async {
    final api = FakeReviewsApi();
    final reply = Completer<void>();

    final outcome = await against(
      (request) async {
        await reply.future;
        return api.handle(request);
      },
      () async {
        final publishing = publish();
        await pumpEventQueue();
        final syncing = store.sync();
        await pumpEventQueue();
        reply.complete();
        await syncing;
        return publishing;
      },
    );

    expect(outcome, PublishOutcome.published);
    expect(api.posted, hasLength(1));
  });

  for (final status in [400, 404]) {
    test('a review refused with $status is not kept', () async {
      final outcome = await against(
        (_) async => reply({'detail': 'no'}, status),
        publish,
      );

      expect(outcome, PublishOutcome.failed);
      expect(await waiting(), isEmpty);
    });
  }

  final unconfirmed = <String, Future<http.Response> Function(http.Request)>{
    'a slow server': (_) async => throw TimeoutException('slow'),
    'a server error': (_) async => http.Response('', 500),
    'a busy server': (_) async => http.Response('', 429),
    'a Wi-Fi sign-in page': (_) async => http.Response('<html>', 200),
    'an odd reply to the post': (_) async => http.Response('<html>', 201),
    'a session that has ended': (_) async => http.Response('', 401),
  };
  unconfirmed.forEach((situation, api) {
    test('$situation keeps the review waiting', () async {
      expect(await against(api, publish), PublishOutcome.waiting);
      expect(await waiting(), hasLength(1));
    });
  });

  test('an expired token is renewed and the review sent again', () async {
    renews = true;
    final api = FakeReviewsApi();

    final outcome = await against(
      (request) async => request.headers['Authorization'] == 'Bearer old'
          ? http.Response('', 401)
          : api.handle(request),
      publish,
    );

    expect(outcome, PublishOutcome.published);
    expect(renewals, 1);
    expect(api.published, hasLength(1));
  });

  test('only the account that wrote a review sends it', () async {
    final api = FakeReviewsApi();
    await against(unreachable, publish);

    await signIn(8);
    await against(api.handle, store.sync);
    expect(api.requests, isEmpty);

    await signIn(7);
    await against(api.handle, store.sync);
    expect(api.posted, hasLength(1));
  });

  test('a waiting review counts as reviewed, only for its account', () async {
    await against(unreachable, publish);
    connectivity('none');

    expect(await store.hasReviewed(6), isTrue);
    expect(await store.hasReviewed(9), isFalse);
    await signIn(8);
    expect(await store.hasReviewed(6), isFalse);
  });

  test('a published review of the user counts as reviewed', () async {
    Future<bool> reviewed(List<Map<String, dynamic>> listed) =>
        against((_) async => reply(listed), () => store.hasReviewed(6));

    expect(await reviewed([review(1), review(2, own: true)]), isTrue);
    expect(await reviewed([review(1)]), isFalse);
  });

  test('an earlier review is unknown without an answer', () async {
    expect(await against(unreachable, () => store.hasReviewed(6)), isFalse);
  });

  test('lists the reviews with the user\'s own first', () async {
    final result = await against(
      (_) async => reply([review(2, comment: 'Ótimo'), review(1, own: true)]),
      () => store.load(6),
    );

    expect(result.status, ReviewsStatus.loaded);
    expect(result.reviews.map((r) => r.id), [1, 2]);
    expect(result.reviews.last.comment, 'Ótimo');
  });

  test('a session that has ended still reads the public list', () async {
    final result = await against(
      (request) async => request.headers.containsKey('Authorization')
          ? http.Response('', 401)
          : reply([review(1)]),
      () => store.load(6),
    );

    expect(result.reviews, hasLength(1));
  });

  test('reading without a connection is offline', () async {
    expect(
      (await against(unreachable, () => store.load(6))).status,
      ReviewsStatus.offline,
    );
    connectivity('none');
    expect((await store.load(6)).status, ReviewsStatus.offline);
  });

  test('an unexpected reply is a failure', () async {
    for (final response in [
      http.Response('', 500),
      http.Response('<html>', 200),
    ]) {
      final result = await against((_) async => response, () => store.load(6));

      expect(result.status, ReviewsStatus.failed);
    }
  });
}
