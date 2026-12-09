import 'package:flutter/material.dart';

/// Opens [screen] on top of the current one.
Future<T?> pushScreen<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

/// Opens [screen] in place of the current one.
Future<T?> replaceWithScreen<T, R>(BuildContext context, Widget screen) =>
    Navigator.pushReplacement<T, R>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

/// Opens [screen] and drops every screen below it.
Future<T?> pushScreenAndClear<T>(BuildContext context, Widget screen) =>
    Navigator.pushAndRemoveUntil<T>(
      context,
      MaterialPageRoute(builder: (_) => screen),
      (_) => false,
    );
