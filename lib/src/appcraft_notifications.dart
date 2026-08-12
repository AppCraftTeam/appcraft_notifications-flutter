import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'appcraft_notification.dart';
import 'local_notifications.dart';

/// Receives Firebase Cloud Messaging messages and shows local notifications.
///
/// The package knows nothing about a backend: it hands over messages, taps and
/// the FCM token, and registering that token on a server, storing a history
/// and navigating by a payload stay in the application.
///
/// An instance is created by [create] and owned by the application; there is
/// no global instance and no public constructor, so a second set of listeners
/// over the same messages cannot be created by accident.
class AppCraftNotifications {
  AppCraftNotifications._(
    this._local, {
    required String? vapidKey,
    required bool debugLogs,
  }) : _vapidKey = vapidKey,
       _debugLogs = debugLogs;

  /// Creates an instance with the listeners already in place.
  ///
  /// Requires an initialized Firebase: call `Firebase.initializeApp()` and
  /// register the background message handler before this, and await the result
  /// — until it completes messages are not being received.
  ///
  /// [androidChannel] is created as is; its id is a permanent technical key
  /// and must match `com.google.firebase.messaging.default_notification_channel_id`
  /// in the manifest, otherwise the notifications shown by FCM itself land in
  /// a different channel. [androidIcon] is the name of a drawable resource of
  /// the application. Both are required because neither can be guessed.
  ///
  /// [vapidKey] is the public key of the Web Push certificate of the Firebase
  /// project and is required to get a token on the web; it is ignored
  /// everywhere else. Both [androidChannel] and [androidIcon] stay required on
  /// the web too — a web-only application passes whatever it would pass on
  /// Android, the values are simply not used there.
  ///
  /// With [debugLogs] every received message and every tap is written to the
  /// developer log.
  static Future<AppCraftNotifications> create({
    required AndroidNotificationChannel androidChannel,
    required String androidIcon,
    String? vapidKey,
    bool debugLogs = false,
  }) async {
    final AppCraftNotifications notifications = AppCraftNotifications._(
      LocalNotifications(channel: androidChannel, androidIcon: androidIcon),
      vapidKey: vapidKey,
      debugLogs: debugLogs,
    );
    await notifications._start();
    return notifications;
  }

  final LocalNotifications _local;
  final String? _vapidKey;
  final bool _debugLogs;

  final StreamController<AppCraftNotification> _messages =
      StreamController<AppCraftNotification>.broadcast();
  final StreamController<AppCraftNotification> _taps =
      StreamController<AppCraftNotification>.broadcast();

  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  AppCraftNotification? _launchNotification;

  /// Messages received while the application is running.
  ///
  /// A local copy of a message that has a notification block is shown by the
  /// package itself; in the other states the notification is shown by the
  /// system.
  Stream<AppCraftNotification> get messages => _messages.stream;

  /// Taps on a notification while the application is running or in the
  /// background.
  ///
  /// A tap that launched the application is not delivered here — subscribing
  /// happens after the launch, so it is returned by [takeLaunchNotification].
  Stream<AppCraftNotification> get taps => _taps.stream;

  /// The FCM token of the device, or `null` on an Apple platform that has not
  /// issued an APNS token yet.
  ///
  /// Without a granted permission iOS does not issue an APNS token, so the
  /// call before [requestPermission] returns `null` there.
  ///
  /// Throws a [StateError] on the web when no `vapidKey` was given to
  /// [create]: there FCM issues a token only for the Web Push certificate of
  /// the project, and a missing key is a misconfiguration rather than a state
  /// that resolves itself.
  Future<String?> getToken() async {
    if (kIsWeb) {
      final String? vapidKey = _vapidKey;
      if (vapidKey == null) {
        throw StateError(
          'Pass vapidKey to AppCraftNotifications.create() to get a token on '
          'the web.',
        );
      }
      return FirebaseMessaging.instance.getToken(vapidKey: vapidKey);
    }
    if (_isApple && await FirebaseMessaging.instance.getAPNSToken() == null) {
      _log('APNS token is not available yet');
      return null;
    }
    return FirebaseMessaging.instance.getToken();
  }

  /// Fires when FCM issues a new token.
  ///
  /// Register the new token on the server first, revoke the previous one only
  /// after that succeeds, and only then overwrite the stored value — the
  /// reverse order leaves the user without notifications when a request fails.
  Stream<String> get tokenChanges => FirebaseMessaging.instance.onTokenRefresh;

  /// Returns the notification the application was launched from, once.
  ///
  /// A broadcast stream does not buffer, and the launch notification is known
  /// before anyone can subscribe, so it is kept aside instead. Call it when
  /// the navigator exists; a repeated call returns `null`.
  AppCraftNotification? takeLaunchNotification() {
    final AppCraftNotification? notification = _launchNotification;
    _launchNotification = null;
    return notification;
  }

  /// Asks the user for the notification permission and returns the answer.
  ///
  /// Covers both iOS and `POST_NOTIFICATIONS` on Android 13+. Choose the
  /// moment: the system dialog is shown once, and a denial on iOS is final —
  /// afterwards the permission can only be granted in the system settings.
  Future<AuthorizationStatus> requestPermission() async {
    final NotificationSettings settings = await FirebaseMessaging.instance
        .requestPermission();
    return settings.authorizationStatus;
  }

  /// Returns the current notification settings without asking the user.
  Future<NotificationSettings> getPermissionStatus() =>
      FirebaseMessaging.instance.getNotificationSettings();

  /// Shows a local notification in the channel of this package.
  ///
  /// [data] is delivered to [taps] when the notification is tapped.
  Future<void> show({
    required String title,
    required String body,
    Map<String, String> data = const <String, String>{},
  }) => _local.show(
    AppCraftNotification(
      title: title,
      body: body,
      data: data,
      receivedAt: DateTime.now(),
    ),
  );

  /// Cancels the subscriptions and closes the streams.
  ///
  /// After this the instance is unusable and a new one can be created.
  Future<void> dispose() async {
    await _messageSubscription?.cancel();
    _messageSubscription = null;
    await _openedAppSubscription?.cancel();
    _openedAppSubscription = null;
    await _messages.close();
    await _taps.close();
  }

  Future<void> _start() async {
    // Listeners first, so that a message arriving during the initialization is
    // not lost.
    _messageSubscription = FirebaseMessaging.onMessage.listen(_onMessage);
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _onMessageOpenedApp,
    );

    if (_isApple) {
      // Otherwise the system shows its own copy on top of the local one.
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: false,
            badge: true,
            sound: false,
          );
    }

    // On the web the initialization fails when the browser has no Notification
    // API or refuses the service worker the plugin shows notifications through.
    final bool localReady = await _local.initialize(onTap: _onTap);
    _log('local notifications ready: $localReady');

    // A launch has a single starting point, so of the two sources the first
    // non-empty one wins: both describe the same tap when both are present.
    final RemoteMessage? initialMessage = await FirebaseMessaging.instance
        .getInitialMessage();
    _launchNotification = initialMessage == null
        ? await _local.readLaunchNotification()
        : AppCraftNotification.fromRemoteMessage(initialMessage);

    _log('started, launch notification: ${_launchNotification?.messageId}');
  }

  Future<void> _onMessage(RemoteMessage message) async {
    final AppCraftNotification notification =
        AppCraftNotification.fromRemoteMessage(message);
    _log('message ${notification.messageId}');

    if (!_messages.isClosed) {
      _messages.add(notification);
    }

    // A data-only message has nothing to show and does not become an empty
    // notification.
    if (notification.title != null || notification.body != null) {
      try {
        await _local.show(notification);
      } on StateError catch (error) {
        // On the web showing throws until the permission is granted and the
        // service worker is up; losing a copy must not break the stream.
        _log('not shown: ${error.message}');
      }
    }
  }

  void _onMessageOpenedApp(RemoteMessage message) =>
      _onTap(AppCraftNotification.fromRemoteMessage(message));

  void _onTap(AppCraftNotification notification) {
    _log('tap ${notification.messageId}');
    if (!_taps.isClosed) {
      _taps.add(notification);
    }
  }

  void _log(String message) {
    if (_debugLogs) {
      developer.log(message, name: 'appcraft_notifications');
    }
  }
}

bool get _isApple =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);
