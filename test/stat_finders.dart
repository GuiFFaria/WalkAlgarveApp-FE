import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The value shown above [label] in its stats card.
String shownFor(WidgetTester tester, String label) {
  final stat = find.ancestor(
    of: find.text(label),
    matching: find.byType(Column),
  );
  final texts = tester.widgetList<Text>(
    find.descendant(of: stat.first, matching: find.byType(Text)),
  );
  return texts.first.data!;
}
