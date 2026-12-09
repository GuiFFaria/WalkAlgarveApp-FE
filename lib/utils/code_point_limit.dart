import 'package:flutter/services.dart';

/// Cuts input at the server's limit, which counts code points, while
/// maxLength counts what looks like one character.
TextInputFormatter codePointLimit(int max) =>
    TextInputFormatter.withFunction((_, value) {
      if (value.text.runes.length <= max) return value;
      final text = String.fromCharCodes(value.text.runes.take(max));
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
