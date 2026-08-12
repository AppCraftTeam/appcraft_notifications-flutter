/// Firebase Cloud Messaging and local notifications behind one API.
///
/// The package receives messages in all three states, shows a local copy of a
/// message that arrives while the application is running, reports taps and
/// hands over the FCM token. It makes no assumption about a backend:
/// registering the token on a server, storing a notification history and
/// navigating by a payload belong to the application.
///
/// Supported platforms are Android and iOS.
library;

export 'package:firebase_messaging/firebase_messaging.dart'
    show AuthorizationStatus, NotificationSettings;
export 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show AndroidNotificationChannel, Importance;

export 'src/appcraft_notification.dart';
export 'src/appcraft_notifications.dart';
