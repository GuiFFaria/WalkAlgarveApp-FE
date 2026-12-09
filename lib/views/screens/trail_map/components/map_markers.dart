import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/screens/trail_map/helpers/map_style.dart';

class PoiMarker extends StatelessWidget {
  final String letter;
  final bool reached;

  const PoiMarker({super.key, required this.letter, required this.reached});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: reached ? reachedPoiColor : upcomingPoiColor,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            color: reached ? Colors.white : upcomingPoiTextColor,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// The user's position: a dot inside a soft halo.
class UserPositionMarker extends StatelessWidget {
  const UserPositionMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: userDotColor.withValues(alpha: 0.3),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: userDotColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
          ),
        ),
      ),
    );
  }
}
