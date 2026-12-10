import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// How far the trail details panel covers the bottom of the photo.
const trailPanelOverlap = 28.0;

/// The photo between a trail card, at 0, and the trail details, at 1.
Widget trailPhotoFlight(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  // The details hero holds the photo that is already on screen in both ways.
  final hero =
      (direction == HeroFlightDirection.push ? toContext : fromContext).widget
          as Hero;

  return AnimatedBuilder(
    animation: animation,
    child: hero.child,
    builder: (_, child) =>
        ClipPath(clipper: TrailPhotoClipper(animation.value), child: child),
  );
}

/// Shapes the flying photo like what is visible of it at each end.
class TrailPhotoClipper extends CustomClipper<Path> {
  final double t;

  const TrailPhotoClipper(this.t);

  @override
  Path getClip(Size size) {
    final photo = AppTheme.topCorners(
      AppTheme.cardRadius * (1 - t),
    ).getOuterPath(Offset.zero & size);
    if (t == 0) return photo;

    final overlap = trailPanelOverlap * t;
    final panel = AppTheme.topCorners(overlap).getOuterPath(
      Rect.fromLTWH(0, size.height - overlap, size.width, overlap * 2),
    );
    return Path.combine(PathOperation.difference, photo, panel);
  }

  @override
  bool shouldReclip(TrailPhotoClipper oldClipper) => oldClipper.t != t;
}
