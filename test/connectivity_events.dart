import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the connection events of connectivity_plus, and returns a way
/// to send one.
void Function(List<String>) mockConnectivityEvents() {
  MockStreamHandlerEventSink? sink;
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockStreamHandler(
        const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
        MockStreamHandler.inline(
          // A block body: a returned value would be sent back as the reply.
          onListen: (_, events) {
            sink = events;
          },
          onCancel: (_) {},
        ),
      );
  return (results) => sink!.success(results);
}
