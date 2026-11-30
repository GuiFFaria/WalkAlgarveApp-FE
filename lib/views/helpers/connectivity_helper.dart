import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityHelper {
  static Future<bool> hasConnection() async {
    // The plugin reports a list, which holds only `none` when offline.
    final results = await Connectivity().checkConnectivity();
    return _isConnected(results);
  }

  /// Fires when the phone reports a connection, including a change of network.
  static Stream<void> get connections =>
      Connectivity().onConnectivityChanged.where(_isConnected);

  static bool _isConnected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
