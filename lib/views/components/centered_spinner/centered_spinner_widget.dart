import 'package:flutter/material.dart';

/// The loading indicator shown in the middle of a screen or section.
class CenteredSpinner extends StatelessWidget {
  const CenteredSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}
