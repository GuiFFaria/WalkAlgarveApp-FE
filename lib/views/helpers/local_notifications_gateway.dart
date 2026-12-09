import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/views/helpers/notifications_service.dart';

/// The device's notifications, through flutter_local_notifications.
class LocalNotificationsGateway implements NotificationsGateway {
  LocalNotificationsGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> init(void Function(String? payload) onTap) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // The permission is asked on the first toggle, not at launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => onTap(response.payload),
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details?.notificationResponse?.payload
        : null;
  }

  NotificationDetails _details(
    NotificationChannel channel,
    String channelName,
  ) => NotificationDetails(
    android: AndroidNotificationDetails(
      channel.name,
      channelName,
      icon: 'ic_notification',
    ),
    // Shown while the app is open too; the app decides when to post one.
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
  );

  @override
  Future<void> show({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required String title,
    required String body,
    required String payload,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: _details(channel, channelName),
    payload: payload,
  );

  @override
  Future<void> schedule({
    required int id,
    required NotificationChannel channel,
    required String channelName,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
  }) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: at,
    title: title,
    body: body,
    notificationDetails: _details(channel, channelName),
    // Inexact: no exact-alarm permission, at the cost of some minutes' drift.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: payload,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<bool> hasPermission() async =>
      _granted(await Permission.notification.status);

  @override
  Future<bool> requestPermission() async =>
      _granted(await Permission.notification.request());

  static bool _granted(PermissionStatus status) =>
      status.isGranted || status.isProvisional;
}
