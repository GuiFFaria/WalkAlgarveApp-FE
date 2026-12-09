import 'package:timezone/timezone.dart' as tz;

/// When the weekly summary goes out and the week it covers.
class WeeklySummaryWindow {
  const WeeklySummaryWindow({
    required this.deliveryAt,
    required this.from,
    required this.to,
  });

  /// The next Monday 09:00 in the device's zone, always after the time asked.
  final tz.TZDateTime deliveryAt;

  /// The Monday 00:00 that starts the covered week.
  final tz.TZDateTime from;

  /// The Monday 00:00 that ends it, the midnight before [deliveryAt].
  final tz.TZDateTime to;

  /// Built from calendar fields in [location], so the hour holds across a
  /// daylight saving change.
  factory WeeklySummaryWindow.after(DateTime now, tz.Location location) {
    final local = tz.TZDateTime.from(now, location);
    var days = (DateTime.monday - local.weekday + 7) % 7;
    tz.TZDateTime at(int offset) =>
        tz.TZDateTime(location, local.year, local.month, local.day + offset, 9);

    var delivery = at(days);
    if (!delivery.isAfter(local)) delivery = at(days += 7);
    final monday = tz.TZDateTime(
      location,
      delivery.year,
      delivery.month,
      delivery.day,
    );
    return WeeklySummaryWindow(
      deliveryAt: delivery,
      from: tz.TZDateTime(location, monday.year, monday.month, monday.day - 7),
      to: monday,
    );
  }
}
