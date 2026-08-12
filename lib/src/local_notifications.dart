import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'appcraft_notification.dart';
import 'notification_payload.dart';

/// The local-notifications half of the package: plugin initialization, the
/// Android channel, showing a notification and taps on a shown one.
///
/// Kept apart from Firebase so that it can be driven by a fake platform
/// channel in tests.
class LocalNotifications {
  /// Creates the local notifications of a single Android [channel].
  LocalNotifications({required this.channel, required this.androidIcon});

  /// Android channel every notification of this package is shown in.
  final AndroidNotificationChannel channel;

  /// Name of the Android drawable resource used as the notification icon.
  final String androidIcon;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Initializes the plugin and creates the Android channel.
  ///
  /// [onTap] is called for a tap on a notification shown by this package while
  /// the application is running; a payload of any other origin is ignored.
  ///
  /// Returns whether the plugin is ready to show notifications. Only the web
  /// answers `false` — there the plugin needs the Notification API and a
  /// service worker, and either can be unavailable.
  Future<bool> initialize({
    required void Function(AppCraftNotification notification) onTap,
  }) async {
    final bool? initialized = await _plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(androidIcon),
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final AppCraftNotification? notification = decodeNotificationPayload(
          response.payload,
        );
        if (notification != null) {
          onTap(notification);
        }
      },
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    return initialized ?? false;
  }

  /// Returns the notification the application was launched from, if it was
  /// launched by a tap on a notification shown by this package.
  Future<AppCraftNotification?> readLaunchNotification() async {
    final NotificationAppLaunchDetails? details = await _plugin
        .getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) {
      return null;
    }
    return decodeNotificationPayload(details.notificationResponse?.payload);
  }

  /// Shows [notification] in the notification drawer.
  Future<void> show(AppCraftNotification notification) => _plugin.show(
    id: notificationId(notification),
    title: notification.title,
    body: notification.body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        icon: androidIcon,
        importance: channel.importance,
        priority: _priorityOf(channel.importance),
        playSound: channel.playSound,
        enableVibration: channel.enableVibration,
        channelShowBadge: channel.showBadge,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
    payload: encodeNotificationPayload(notification),
  );
}

/// Derives the identifier a notification is shown with.
///
/// The identifier is stable for a message, so a repeated show updates the
/// existing notification instead of adding a copy, and different messages
/// never overwrite each other in the drawer. The mask is required: a hash code
/// can be negative and can exceed the Android integer range.
int notificationId(AppCraftNotification notification) {
  final String source =
      notification.messageId ??
      '${notification.title}|${notification.body}|${notification.data}';
  return source.hashCode & 0x7fffffff;
}

/// Maps the importance of the channel onto the priority of a notification.
///
/// Priority is what Android below 8.0 uses in place of the channel, so it is
/// derived from the channel and is not a separate setting.
Priority _priorityOf(Importance importance) {
  if (importance.value >= Importance.high.value) {
    return Priority.high;
  }
  if (importance.value <= Importance.min.value) {
    return Priority.min;
  }
  if (importance.value == Importance.low.value) {
    return Priority.low;
  }
  return Priority.defaultPriority;
}
