/// Tells a refused imagery service, which fails many tiles at once, apart from
/// the odd tile lost on a weak signal.
class TileFailures {
  static const limit = 4;
  static const window = Duration(seconds: 10);

  final List<DateTime> _recent = [];

  /// Records a failure; true once [limit] of them fall within [window].
  bool add(DateTime at) {
    _recent
      ..removeWhere((earlier) => at.difference(earlier) >= window)
      ..add(at);
    return _recent.length >= limit;
  }
}
