import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/file.dart' as fs;
import 'package:file/memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';

const oldUrl = 'http://photos.test/old.jpg';
const newUrl = 'http://photos.test/new.jpg';
const otherUrl = 'http://photos.test/other.jpg';

String jwt(int hours) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(Duration(hours: hours)).millisecondsSinceEpoch ~/ 1000})))}.signature';

final tokenA = jwt(1);
final tokenB = jwt(2);
final renewed = jwt(3);

class Api {
  /// The stored picture of each account.
  final pictures = <String, String?>{};
  bool pictureDown = false;
  int uploadStatus = 200;

  /// Statuses of the first uploads, before [uploadStatus] applies.
  final uploadStatuses = <int>[];
  final uploads = <http.Request>[];
  Completer<void>? uploadGate;
  final readGates = <String, Completer<void>>{};

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/auth/token/refresh/')) {
      return http.Response(jsonEncode({'access': renewed}), 200);
    }
    if (!path.endsWith('/profile-picture/')) return http.Response('{}', 500);

    final user = path.split('/').reversed.skip(2).first;
    if (request.method == 'GET') {
      final url = pictures[user];
      await readGates[user]?.future;
      if (pictureDown) return http.Response('{}', 500);
      return http.Response(jsonEncode({'url': url}), 200);
    }
    uploads.add(request);
    await uploadGate?.future;
    final status = uploadStatuses.isEmpty
        ? uploadStatus
        : uploadStatuses.removeAt(0);
    if (status != 200) return http.Response('{"detail": "no"}', status);
    pictures[user] = newUrl;
    return http.Response(jsonEncode({'url': newUrl}), 200);
  }
}

/// The image cache of the phone, with the network behind it.
class ImageStore implements BaseCacheManager {
  final files = <String, List<int>>{};
  final _disk = MemoryFileSystem();
  bool offline = false;
  bool full = false;
  Completer<void>? downloadGate;

  /// Addresses the image widget asked for.
  final shown = <String>[];

  Future<void> _download(String url) async {
    if (files.containsKey(url)) return;
    await downloadGate?.future;
    if (offline) throw const SocketException('offline');
    files[url] = File(
      'assets/images/profile_placeholder.jpg',
    ).readAsBytesSync();
  }

  @override
  Future<fs.File> getSingleFile(
    String url, {
    String? key,
    Map<String, String>? headers,
  }) async {
    await _download(url);
    return _file(url);
  }

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool? withProgress,
  }) async* {
    shown.add(url);
    await _download(url);
    yield FileInfo(_file(url), FileSource.Cache, DateTime(2100), url);
  }

  @override
  Future<fs.File> putFile(
    String url,
    Uint8List fileBytes, {
    String? key,
    String? eTag,
    Duration maxAge = const Duration(days: 30),
    String fileExtension = 'file',
  }) async {
    if (full) throw const FileSystemException('No space left');
    files[url] = fileBytes;
    return _file(url);
  }

  @override
  Future<void> removeFile(String key) async => files.remove(key);

  fs.File _file(String url) =>
      _disk.file('/${url.hashCode}')..writeAsBytesSync(files[url]!);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

late ImageStore images;

final en = lookupAppLocalizations(const Locale('en'));

late File photo;
String? pickedPath;
List<String> connection = ['wifi'];
Object? pickerError;
Map<Object?, Object?>? pickerArguments;

String user(int id) =>
    '{"id": $id, "username": "u$id", "email": "u$id@example.com"}';

void signIn({String? cachedUrl}) {
  SharedPreferences.setMockInitialValues({
    'auth_token': tokenA,
    'refresh_token': 'refresh-a',
    'user': user(7),
    if (cachedUrl != null)
      'cached_profile_picture': jsonEncode({'user_id': 7, 'url': cachedUrl}),
  });
}

Future<Object?> savedPicture() async {
  final saved = (await SharedPreferences.getInstance()).getString(
    'cached_profile_picture',
  );
  return saved == null ? null : jsonDecode(saved);
}

String? shownUrl(WidgetTester tester) {
  final image = find.byType(CachedNetworkImage);
  return image.evaluate().isEmpty
      ? null
      : tester.widget<CachedNetworkImage>(image).imageUrl;
}

/// Lets file reads and HTTP replies, which run outside the fake clock, finish.
Future<void> drain(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> withProfile(
  WidgetTester tester,
  Api api,
  Future<void> Function() act, {
  ValueNotifier<bool>? visible,
  AuthProvider? auth,
  Locale locale = const Locale('en'),
}) => http.runWithClient(() async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: auth ?? AuthProvider(),
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ValueListenableBuilder(
          key: UniqueKey(),
          valueListenable: visible ?? ValueNotifier(true),
          builder: (_, shown, __) => ProfileScreen(visible: shown),
        ),
      ),
    ),
  );
  await drain(tester);
  await act();
}, () => MockClient(api.handle));

Future<void> pick(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.camera_alt));
  await drain(tester);
}

Future<void> switchToB(AuthProvider auth) async {
  await auth.logout();
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('user', user(8));
  await auth.setToken(tokenB, refreshToken: 'refresh-b');
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  setUpAll(() {
    photo = File('${Directory.systemTemp.createTempSync().path}/picked.jpg')
      ..writeAsBytesSync(
        File('assets/images/profile_placeholder.jpg').readAsBytesSync(),
      );
  });

  tearDownAll(() => photo.parent.deleteSync(recursive: true));

  setUp(() {
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connection = ['wifi'];
    pickerError = null;
    pickerArguments = null;
    pickedPath = null;
    images = ImageStore();
    CachedNetworkImageProvider.defaultCacheManager = images;
    // A picture decoded by an earlier test must not hide a failed download.
    imageCache.clear();
    imageCache.clearLiveImages();
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => connection,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/image_picker'),
      (call) async {
        if (pickerError != null) throw pickerError!;
        pickerArguments = call.arguments as Map<Object?, Object?>;
        return pickedPath ?? photo.path;
      },
    );
  });

  testWidgets('uploads the picked photo, shrunk, and shows it', (tester) async {
    signIn(cachedUrl: oldUrl);
    final api = Api()..pictures['7'] = oldUrl;

    await withProfile(tester, api, () async {
      expect(shownUrl(tester), oldUrl);
      await pick(tester);

      expect(shownUrl(tester), newUrl);
    });

    expect(pickerArguments!['maxWidth'], 1024);
    expect(pickerArguments!['maxHeight'], 1024);
    final upload = api.uploads.single;
    expect(
      upload.url.toString(),
      'http://api.test/api/users/7/profile-picture/',
    );
    expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    expect(upload.headers['Authorization'], 'Bearer $tokenA');
    final body = latin1.decode(upload.bodyBytes);
    expect(body, contains('name="picture"; filename="picked.jpg"'));
    expect(body, contains('content-type: image/jpeg'));
    expect(await savedPicture(), {'user_id': 7, 'url': newUrl});
  });

  testWidgets('shows progress over the previous photo while uploading', (
    tester,
  ) async {
    signIn();
    final api = Api()
      ..pictures['7'] = oldUrl
      ..uploadGate = Completer<void>();

    await withProfile(tester, api, () async {
      await pick(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(shownUrl(tester), oldUrl);

      await pick(tester);
      expect(api.uploads, hasLength(1));

      api.uploadGate!.complete();
      await drain(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  for (final status in [400, 500]) {
    testWidgets('a $status reply keeps the previous photo and says so', (
      tester,
    ) async {
      signIn();
      final api = Api()
        ..pictures['7'] = oldUrl
        ..uploadStatus = status;

      await withProfile(tester, api, () async {
        await pick(tester);

        expect(find.text(en.profile_picture_upload_failed), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(shownUrl(tester), oldUrl);
      });

      expect(await savedPicture(), {'user_id': 7, 'url': oldUrl});
    });
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('offline keeps the previous photo and says so in $locale', (
      tester,
    ) async {
      signIn(cachedUrl: oldUrl);
      connection = ['none'];
      final api = Api()..pictureDown = true;

      await withProfile(tester, api, locale: locale, () async {
        await pick(tester);

        expect(
          find.text(lookupAppLocalizations(locale).profile_picture_offline),
          findsOneWidget,
        );
        expect(shownUrl(tester), oldUrl);
      });

      expect(api.uploads, isEmpty);
    });
  }

  testWidgets('a rejected token is renewed and the file sent again', (
    tester,
  ) async {
    signIn();
    final api = Api()..uploadStatuses.add(401);

    await withProfile(tester, api, () async {
      await pick(tester);

      expect(shownUrl(tester), newUrl);
    });

    expect(api.uploads, hasLength(2));
    expect(api.uploads.last.headers['Authorization'], 'Bearer $renewed');
    expect(
      api.uploads.last.bodyBytes.length,
      api.uploads.first.bodyBytes.length,
    );
  });

  testWidgets('says the session expired when the renewed token is rejected', (
    tester,
  ) async {
    signIn();
    final api = Api()..uploadStatus = 401;

    await withProfile(tester, api, () async {
      await pick(tester);

      expect(find.text(en.session_expired), findsOneWidget);
      expect(shownUrl(tester), isNull);
    });
  });

  testWidgets('says so when the photos cannot be opened', (tester) async {
    signIn();
    pickerError = PlatformException(code: 'photo_access_denied');
    final api = Api();

    await withProfile(tester, api, () async {
      await pick(tester);

      expect(find.text(en.profile_picture_upload_failed), findsOneWidget);
    });

    expect(api.uploads, isEmpty);
  });

  testWidgets('shows the stored photo again after a restart, even offline', (
    tester,
  ) async {
    signIn();
    final api = Api()..pictures['7'] = oldUrl;

    await withProfile(tester, api, () async {
      expect(shownUrl(tester), oldUrl);
    });

    api.pictureDown = true;
    connection = ['none'];
    await withProfile(tester, api, () async {
      expect(shownUrl(tester), oldUrl);
    });
  });

  testWidgets('forgets a photo the account no longer has', (tester) async {
    signIn(cachedUrl: oldUrl);

    await withProfile(tester, Api(), () async {
      expect(shownUrl(tester), isNull);
    });

    expect(await savedPicture(), isNull);
  });

  testWidgets('a reading older than an upload does not replace it', (
    tester,
  ) async {
    signIn();
    final api = Api()
      ..pictures['7'] = oldUrl
      ..readGates['7'] = Completer<void>();

    await withProfile(tester, api, () async {
      await pick(tester);
      api.readGates['7']!.complete();
      await drain(tester);

      expect(shownUrl(tester), newUrl);
    });

    expect(await savedPicture(), {'user_id': 7, 'url': newUrl});
  });

  testWidgets('never shows another account\'s saved photo', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': tokenB,
      'user': user(8),
      'cached_profile_picture': jsonEncode({'user_id': 7, 'url': oldUrl}),
    });

    await withProfile(tester, Api()..pictureDown = true, () async {
      expect(shownUrl(tester), isNull);
    });
  });

  testWidgets('a late reading for the previous account is dropped', (
    tester,
  ) async {
    signIn(cachedUrl: oldUrl);
    final auth = AuthProvider();
    final api = Api()
      ..pictures['7'] = oldUrl
      ..readGates['7'] = Completer<void>();

    await withProfile(tester, api, auth: auth, () async {
      await switchToB(auth);
      await drain(tester);
      expect(shownUrl(tester), isNull);

      api.readGates['7']!.complete();
      await drain(tester);
      expect(shownUrl(tester), isNull);
    });

    expect(await savedPicture(), isNull);
  });

  testWidgets('a late upload reply for the previous account is dropped', (
    tester,
  ) async {
    signIn();
    final auth = AuthProvider();
    final api = Api()
      ..pictures['8'] = otherUrl
      ..uploadGate = Completer<void>();

    await withProfile(tester, api, auth: auth, () async {
      await pick(tester);
      await switchToB(auth);
      await drain(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      api.uploadGate!.complete();
      await drain(tester);

      expect(shownUrl(tester), otherUrl);
      expect(find.byType(SnackBar), findsNothing);
    });

    expect(await savedPicture(), {'user_id': 8, 'url': otherUrl});
  });

  testWidgets('the uploaded photo is on the phone before any download', (
    tester,
  ) async {
    signIn();
    images.offline = true;

    await withProfile(tester, Api(), () async {
      await pick(tester);

      expect(shownUrl(tester), newUrl);
    });

    expect(images.files[newUrl], photo.readAsBytesSync());
    expect(await savedPicture(), {'user_id': 7, 'url': newUrl});
  });

  testWidgets('an upload that cannot be cached keeps the previous photo', (
    tester,
  ) async {
    signIn();
    images.full = true;

    await withProfile(tester, Api()..pictures['7'] = oldUrl, () async {
      await pick(tester);

      expect(find.text(en.profile_picture_upload_failed), findsOneWidget);
      expect(shownUrl(tester), oldUrl);
    });

    expect(await savedPicture(), {'user_id': 7, 'url': oldUrl});
  });

  testWidgets('a changed photo replaces the old one only once downloaded', (
    tester,
  ) async {
    signIn(cachedUrl: oldUrl);
    images
      ..files[oldUrl] = photo.readAsBytesSync()
      ..offline = true;
    final visible = ValueNotifier(true);

    await withProfile(
      tester,
      Api()..pictures['7'] = newUrl,
      visible: visible,
      () async {
        expect(shownUrl(tester), oldUrl);
        expect(await savedPicture(), {'user_id': 7, 'url': oldUrl});

        images.offline = false;
        visible.value = false;
        await tester.pump();
        visible.value = true;
        await drain(tester);

        expect(shownUrl(tester), newUrl);
      },
    );

    expect(images.files, contains(newUrl));
    expect(await savedPicture(), {'user_id': 7, 'url': newUrl});
  });

  testWidgets('a download finishing after an account switch is not kept', (
    tester,
  ) async {
    signIn();
    images.downloadGate = Completer<void>();
    final auth = AuthProvider();

    await withProfile(
      tester,
      Api()..pictures['7'] = oldUrl,
      auth: auth,
      () async {
        await switchToB(auth);
        await drain(tester);
        images.downloadGate!.complete();
        await drain(tester);

        expect(shownUrl(tester), isNull);
      },
    );

    expect(images.files, isEmpty);
    expect(await savedPicture(), isNull);
  });

  testWidgets('a photo that failed to load is tried again with the tab', (
    tester,
  ) async {
    signIn(cachedUrl: oldUrl);
    images.offline = true;
    final visible = ValueNotifier(true);

    await withProfile(
      tester,
      Api()..pictureDown = true,
      visible: visible,
      () async {
        expect(images.shown, [oldUrl]);

        images.offline = false;
        visible.value = false;
        await tester.pump();
        visible.value = true;
        await drain(tester);

        expect(images.shown, [oldUrl, oldUrl]);
        expect(images.files, contains(oldUrl));
      },
    );
  });

  testWidgets('an old upload reply does not drop the new account\'s reading', (
    tester,
  ) async {
    signIn();
    final auth = AuthProvider();
    final api = Api()
      ..pictures['8'] = otherUrl
      ..uploadGate = Completer<void>()
      ..readGates['8'] = Completer<void>();

    await withProfile(tester, api, auth: auth, () async {
      await pick(tester);
      await switchToB(auth);
      await drain(tester);

      api.uploadGate!.complete();
      await drain(tester);
      api.readGates['8']!.complete();
      await drain(tester);

      expect(shownUrl(tester), otherUrl);
    });

    expect(images.files.keys, [otherUrl]);
    expect(await savedPicture(), {'user_id': 8, 'url': otherUrl});
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('a GIF is refused as an unsupported format in $locale', (
      tester,
    ) async {
      signIn();
      pickedPath = '/photos/picked.GIF';
      final api = Api();

      await withProfile(tester, api, locale: locale, () async {
        await pick(tester);

        expect(
          find.text(lookupAppLocalizations(locale).profile_picture_unsupported),
          findsOneWidget,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      expect(api.uploads, isEmpty);
    });
  }
}
