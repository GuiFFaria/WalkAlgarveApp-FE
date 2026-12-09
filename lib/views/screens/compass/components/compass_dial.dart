import 'dart:math';

import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

// The dial is dark in both themes.
const _face = Color(0xFF102429);
const _hub = Color(0xFF0A181C);
const _hubRing = Color(0xFF33525A);
const _tick = Color(0xFF6F8A90);
const _number = Color(0xFFA9C0C5);
const _north = Color(0xFFFF6B5E);
const _marker = Color(0xFFF2B65A);
const _markerText = Color(0xFF2A1A00);
const _hubDot = Color(0xFF5CC4C2);

/// A compass rose turned so that what the phone points at is at the top.
class CompassDial extends StatelessWidget {
  static const _width = 340.0;
  static const _height = 358.0;

  final double heading;

  /// North, east, south and west, as abbreviated in the app's language.
  final List<String> cardinals;

  /// The marked point's direction from north and its letter.
  final double? bearing;
  final String? letter;

  const CompassDial({
    super.key,
    required this.heading,
    required this.cardinals,
    this.bearing,
    this.letter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 332),
      child: AspectRatio(
        aspectRatio: _width / _height,
        child: CustomPaint(
          painter: CompassDialPainter(
            heading: heading,
            cardinals: cardinals,
            bearing: bearing,
            letter: letter,
            border: theme.colorScheme.outline,
            pointer: theme.colorScheme.onSurface,
            pointerEdge: theme.scaffoldBackgroundColor,
          ),
        ),
      ),
    );
  }
}

class CompassDialPainter extends CustomPainter {
  final double heading;
  final List<String> cardinals;
  final double? bearing;
  final String? letter;
  final Color border;
  final Color pointer;
  final Color pointerEdge;

  const CompassDialPainter({
    required this.heading,
    required this.cardinals,
    required this.bearing,
    required this.letter,
    required this.border,
    required this.pointer,
    required this.pointerEdge,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / CompassDial._width);
    // The origin is the dial's centre; the pointer sticks out above it.
    canvas.translate(170, 188);

    canvas.drawCircle(Offset.zero, 168, _fill(_face));
    canvas.drawCircle(Offset.zero, 168, _stroke(border, 2));

    canvas.save();
    canvas.rotate(_radians(-heading));
    _paintRose(canvas);
    if (bearing != null) _paintMarker(canvas, bearing!);
    canvas.restore();

    _paintHub(canvas);
  }

  void _paintRose(Canvas canvas) {
    for (var degrees = 0; degrees < 360; degrees += 2) {
      final major = degrees % 30 == 0;
      canvas.drawLine(
        _at(degrees, major ? 143.5 : 149.5),
        _at(degrees, 158.5),
        major ? _stroke(Colors.white, 2.5) : _stroke(_tick, 1),
      );
    }
    canvas.drawPath(
      _triangle(const Offset(0, -146), const Offset(-9, -164), 18),
      _fill(_north),
    );
    for (var degrees = 0; degrees < 360; degrees += 30) {
      final cardinal = degrees % 90 == 0;
      _paintText(
        canvas,
        cardinal ? cardinals[degrees ~/ 90] : '$degrees',
        _at(degrees, 122),
        size: cardinal ? 24 : 13,
        weight: cardinal ? FontWeight.w800 : FontWeight.w600,
        color: degrees == 0
            ? _north
            : cardinal
            ? Colors.white
            : _number,
      );
    }
  }

  void _paintMarker(Canvas canvas, double bearing) {
    canvas.save();
    canvas.rotate(_radians(bearing));
    final arrow = _triangle(const Offset(0, -142), const Offset(-14, -168), 28);
    canvas.drawPath(arrow, _fill(_marker));
    canvas.drawPath(arrow, _stroke(_face, 2));
    canvas.restore();

    final centre = _at(bearing, 84);
    canvas.drawCircle(centre, 13, _fill(_marker));
    _paintText(
      canvas,
      letter ?? '',
      centre,
      size: 13,
      weight: FontWeight.w800,
      color: _markerText,
    );
  }

  void _paintHub(Canvas canvas) {
    canvas.drawCircle(Offset.zero, 66, _fill(_hub));
    canvas.drawCircle(Offset.zero, 66, _stroke(_hubRing, 1.5));
    final cross = _stroke(_tick, 1.5)..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -36), const Offset(0, 36), cross);
    canvas.drawLine(const Offset(-36, 0), const Offset(36, 0), cross);
    canvas.drawCircle(Offset.zero, 7, _fill(_hub));
    canvas.drawCircle(Offset.zero, 7, _stroke(_hubDot, 3));

    final top = _triangle(const Offset(0, -136), const Offset(-10, -186), 20);
    canvas.drawPath(top, _fill(pointer));
    canvas.drawPath(top, _stroke(pointerEdge, 2));
  }

  /// Text stays upright while the dial under it turns.
  void _paintText(
    Canvas canvas,
    String text,
    Offset centre, {
    required double size,
    required FontWeight weight,
    required Color color,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: size,
          fontWeight: weight,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(_radians(heading));
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    painter.dispose();
  }

  static double _radians(num degrees) => degrees * pi / 180;

  static Offset _at(num degrees, double radius) =>
      Offset(sin(_radians(degrees)) * radius, -cos(_radians(degrees)) * radius);

  static Path _triangle(Offset tip, Offset corner, double width) => Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(corner.dx, corner.dy)
    ..lineTo(corner.dx + width, corner.dy)
    ..close();

  static Paint _fill(Color color) => Paint()..color = color;

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  bool shouldRepaint(CompassDialPainter old) =>
      old.heading != heading ||
      old.bearing != bearing ||
      old.letter != letter ||
      old.cardinals.join() != cardinals.join() ||
      old.border != border ||
      old.pointer != pointer ||
      old.pointerEdge != pointerEdge;
}
