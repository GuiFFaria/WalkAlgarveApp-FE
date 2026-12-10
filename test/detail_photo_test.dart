import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/cached_photo/cached_photo_widget.dart';
import 'package:walk_algarve_app/views/components/cached_photo/trail_photo_flight.dart';
import 'package:walk_algarve_app/views/components/photo_placeholder/photo_placeholder_widget.dart';
import 'package:walk_algarve_app/views/components/trail_card/trail_card_widget.dart';
import 'package:walk_algarve_app/views/components/zone_card/zone_card_widget.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/trail_details/trail_details_screen.dart';
import 'package:walk_algarve_app/views/screens/zone_details/zone_details_screen.dart';

import 'image_store.dart';

const photoUrl = 'http://photos.test/ria.jpg';

Map<String, dynamic> zone(String photo) => {'id': 3, 'thumbnail_url': photo};

Map<String, dynamic> trail(String photo, {int id = 1}) => {
  'id': id,
  'properties': {'thumbnail_url': photo},
};

late ImageStore images;

/// Image loading runs outside the test's fake clock.
Future<void> loadImages(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

Future<void> show(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => LocaleProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: screen),
      ),
    ),
  );
  await loadImages(tester);
}

List<Object> heroTags(WidgetTester tester) => [
  for (final hero in tester.widgetList<Hero>(
    find.byType(Hero, skipOffstage: false),
  ))
    hero.tag,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['wifi'],
        );
    images = ImageStore();
    CachedNetworkImageProvider.defaultCacheManager = images;
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  for (final (name, card, details) in [
    (
      'trail',
      TrailCardWidget(trail(photoUrl)) as Widget,
      TrailDetailsScreen(trail: trail(photoUrl)) as Widget,
    ),
    (
      'zone',
      ZoneCardWidget(zone(photoUrl)),
      ZoneDetailsScreen(zone: zone(photoUrl)),
    ),
  ]) {
    testWidgets('$name details show a photo its card saved, offline', (
      tester,
    ) async {
      await show(tester, card);
      images.offline = true;
      imageCache.clear();
      imageCache.clearLiveImages();

      await show(tester, details);

      expect(
        tester
            .widget<CachedNetworkImage>(find.byType(CachedNetworkImage))
            .imageUrl,
        photoUrl,
      );
      expect(find.byType(PhotoPlaceholderWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a trail photo flies from its card to details and back', (
    tester,
  ) async {
    await show(tester, TrailCardWidget(trail(photoUrl)));
    final cardTags = heroTags(tester);
    expect(cardTags, hasLength(1));

    await tester.tap(find.byType(CachedNetworkImage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(
      tester.widget<ClipPath>(find.byType(ClipPath).last).clipper,
      isA<TrailPhotoClipper>(),
    );

    // Both screens share the tag, so the photo is between them.
    final flying = tester
        .getSize(
          find.descendant(
            of: find.byType(ClipPath).last,
            matching: find.byType(Image),
          ),
        )
        .height;
    expect(flying, allOf(greaterThan(220), lessThan(300)));

    await loadImages(tester);
    await tester.pumpAndSettle();
    expect(find.byType(TrailDetailsScreen), findsOneWidget);
    expect(tester.widget<Hero>(find.byType(Hero)).tag, cardTags.single);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(TrailDetailsScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the trail photo also follows a back swipe', (tester) async {
    await show(tester, TrailDetailsScreen(trail: trail(photoUrl)));

    expect(
      tester.widget<Hero>(find.byType(Hero)).transitionOnUserGestures,
      isTrue,
    );
  });

  group('the flying trail photo', () {
    const size = Size(400, 300);
    const corner = Offset(1, 1);
    const underPanel = Offset(200, 299);
    const besidePanelCorner = Offset(1, 290);

    test('leaves the card with its rounded top', () {
      final shape = const TrailPhotoClipper(0).getClip(size);

      expect(shape.contains(corner), isFalse);
      expect(shape.contains(underPanel), isTrue);
    });

    test('lands without covering the details panel', () {
      final shape = const TrailPhotoClipper(1).getClip(size);

      expect(shape.contains(corner), isTrue);
      expect(shape.contains(underPanel), isFalse);
      expect(shape.contains(besidePanelCorner), isTrue);
    });
  });

  for (final (name, screen) in [
    ('a trail card', TrailCardWidget(trail(photoUrl)) as Widget),
    ('trail details', TrailDetailsScreen(trail: trail(photoUrl)) as Widget),
  ]) {
    testWidgets('$name with a failed photo has no flying photo', (
      tester,
    ) async {
      images.offline = true;

      await show(tester, screen);

      expect(find.byType(PhotoPlaceholderWidget), findsOneWidget);
      expect(find.byType(Hero), findsNothing);
    });
  }

  testWidgets('a photo already on screen flies from the first frame', (
    tester,
  ) async {
    await show(tester, TrailCardWidget(trail(photoUrl)));

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(home: Image(image: CachedNetworkImageProvider(photoUrl))),
    );
    await loadImages(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: CachedPhotoWidget(
          photoUrl,
          placeholder: const SizedBox(),
          heroTag: 'ria',
        ),
      ),
    );

    expect(find.byType(Hero), findsOneWidget);
  });

  testWidgets('a card photo fades in, the one it flies to does not', (
    tester,
  ) async {
    Duration fade() => tester
        .widget<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .fadeInDuration;

    await show(tester, TrailCardWidget(trail(photoUrl)));
    expect(fade(), greaterThan(Duration.zero));

    await show(tester, TrailDetailsScreen(trail: trail(photoUrl)));
    expect(fade(), Duration.zero);
  });

  testWidgets('each trail card has its own photo tag', (tester) async {
    await show(
      tester,
      ListView(
        children: [
          TrailCardWidget(trail(photoUrl)),
          TrailCardWidget(trail(photoUrl, id: 2)),
        ],
      ),
    );

    expect(heroTags(tester).toSet(), hasLength(2));
  });

  for (final (name, screen) in [
    ('a trail card', TrailCardWidget(trail('')) as Widget),
    ('trail details', TrailDetailsScreen(trail: trail('')) as Widget),
    ('a zone card', ZoneCardWidget(zone(photoUrl))),
    ('zone details', ZoneDetailsScreen(zone: zone(photoUrl))),
  ]) {
    testWidgets('$name has no flying photo', (tester) async {
      await show(tester, screen);

      expect(find.byType(Hero), findsNothing);
    });
  }
}
