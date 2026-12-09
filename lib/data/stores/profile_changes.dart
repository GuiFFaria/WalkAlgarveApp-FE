import 'package:flutter/foundation.dart';

/// Counts the changes that may have moved the favorites or zones the profile
/// shows, so it can read them again.
final profileChanges = ValueNotifier<int>(0);
