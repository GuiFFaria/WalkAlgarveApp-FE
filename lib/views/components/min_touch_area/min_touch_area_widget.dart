import 'package:flutter/material.dart';

/// Gives a small control the minimum 44x44 touch area, keeping [child] at its
/// own size in the middle of it.
class MinTouchArea extends StatelessWidget {
  static const double size = 44;

  final Widget child;

  const MinTouchArea({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: size, minHeight: size),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    );
  }
}
