import 'package:intl/intl.dart';

/// How walked distances and times are shown.
class WalkFormat {
  static String distance(double km, String locale) =>
      '${NumberFormat('0.0', locale).format(km)} km';

  static String duration(Duration duration) {
    final minutes = '${duration.inMinutes.remainder(60)} min';
    return duration.inHours > 0 ? '${duration.inHours} h $minutes' : minutes;
  }
}
