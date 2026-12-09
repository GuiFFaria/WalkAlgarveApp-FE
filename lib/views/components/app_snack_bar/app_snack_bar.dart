import 'package:flutter/material.dart';

/// Shows [message] in a snack bar. [replace] drops the one on screen first.
void showAppSnackBar(
  BuildContext context,
  String message, {
  Duration? duration,
  bool replace = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  if (replace) messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: duration ?? const Duration(milliseconds: 4000),
    ),
  );
}
