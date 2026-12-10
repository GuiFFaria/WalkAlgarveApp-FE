import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/cached_photo/trail_photo_flight.dart';

/// A trail or zone photo, saved on the phone once it has been downloaded.
class CachedPhotoWidget extends StatelessWidget {
  final String url;
  final Widget placeholder;

  /// Screens showing this photo with the same tag animate it between them.
  final Object? heroTag;

  /// Off on the screen the photo flies to, where a fade would blink.
  final bool fadeIn;

  const CachedPhotoWidget(
    this.url, {
    super.key,
    required this.placeholder,
    this.heroTag,
    this.fadeIn = true,
  });

  static String trailTag(Map<String, dynamic> trail) =>
      'trail-photo-${trail['id']}';

  @override
  Widget build(BuildContext context) {
    // The API sends an empty address for a missing photo.
    if (url.isEmpty) return placeholder;

    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      fadeInDuration: fadeIn
          ? const Duration(milliseconds: 500)
          : Duration.zero,
      fadeOutDuration: fadeIn ? const Duration(seconds: 1) : Duration.zero,
      // Only a loaded photo flies, so a loading or failed one is not fetched
      // again on the way.
      imageBuilder: heroTag == null
          ? null
          : (_, image) => Hero(
              tag: heroTag!,
              transitionOnUserGestures: true,
              flightShuttleBuilder: trailPhotoFlight,
              child: Image(image: image, fit: BoxFit.cover),
            ),
      placeholder: (_, __) => const CenteredSpinner(),
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}
