import 'package:flutter/widgets.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/context/notifications_provider.dart';
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

class Shown {
  Shown(this.id, this.channel, this.title, this.body, this.payload, [this.at]);

  final int id;
  final NotificationChannel channel;
  final String title;
  final String body;
  final String payload;
  final tz.TZDateTime? at;
}

/// Stands in for the device: records what is shown and scheduled.
class FakeGateway implements NotificationsGateway {
  FakeGateway({this.granted = true, this.grantsOnRequest = true});

  bool granted;
  bool grantsOnRequest;
  int requests = 0;
  bool failing = false;
  bool showFails = false;
  void Function(String? payload)? onTap;
  String? launch;
  final shown = <Shown>[];
  final scheduled = <int, Shown>{};
  int cancelAllCalls = 0;

  @override
  Future<void> init(void Function(String? payload) onTap) async {
    if (failing) throw StateError('no plugin');
    this.onTap = onTap;
  }

  @override
  Future<String?> launchPayload() async => launch;

  @override
  Future<void> show({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (showFails) throw StateError('refused');
    shown.add(Shown(id, channel, title, body, payload));
  }

  @override
  Future<void> schedule({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
  }) async => scheduled[id] = Shown(id, channel, title, body, payload, at);

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<bool> requestPermission() async {
    requests++;
    granted = grantsOnRequest;
    return granted;
  }
}

Future<NotificationsService> startedService(
  FakeGateway gateway, {
  String zone = 'Europe/Lisbon',
  Future<String> Function()? timezoneName,
}) async {
  final service = NotificationsService(
    gateway: gateway,
    timezoneName: timezoneName ?? () async => zone,
  );
  await service.init();
  return service;
}

NotificationsProvider notificationsProvider(
  NotificationsService service, {
  LocaleProvider? locale,
  Listenable? account,
  DateTime Function()? now,
  bool Function()? inForeground,
}) => NotificationsProvider(
  service: service,
  walks: WalkStore(refreshToken: () async => false),
  locale: locale ?? LocaleProvider(),
  account: account,
  now: now,
  inForeground: inForeground ?? () => false,
);
