import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// A notification in the form the package hands over to the application.
///
/// One flat shape is used for all delivery paths. A [RemoteMessage] is not
/// available on every one of them: after a tap on a locally shown copy and
/// after a cold start only the payload survives, so the message itself never
/// leaves the package.
@immutable
class AppCraftNotification {
  /// Creates a notification.
  const AppCraftNotification({
    required this.receivedAt,
    this.messageId,
    this.title,
    this.body,
    this.data = const <String, String>{},
  });

  /// Builds a notification out of an FCM [message].
  ///
  /// Values of [RemoteMessage.data] are converted to strings: by the FCM
  /// protocol every value arrives as a string, and nested structures come as a
  /// string with JSON inside. Nothing is parsed further and nothing is guessed.
  ///
  /// [title] and [body] stay `null` when the message carries no notification
  /// block — a data-only message is not turned into an empty notification.
  factory AppCraftNotification.fromRemoteMessage(RemoteMessage message) =>
      AppCraftNotification(
        messageId: message.messageId,
        title: message.notification?.title,
        body: message.notification?.body,
        data: <String, String>{
          for (final MapEntry<String, dynamic> entry in message.data.entries)
            entry.key: entry.value?.toString() ?? '',
        },
        receivedAt: DateTime.now(),
      );

  /// Identifier assigned to the message by FCM.
  ///
  /// Null for a notification the application showed itself and for messages
  /// FCM delivered without an id. It is the natural deduplication key
  /// for an application that stores a notification history: the same message
  /// can reach both the background handler and a tap handler.
  final String? messageId;

  /// Title of the notification, `null` for a data-only message.
  final String? title;

  /// Body of the notification, `null` for a data-only message.
  final String? body;

  /// Data of the message as it arrived, without any conversion.
  final Map<String, String> data;

  /// Moment the package received the notification.
  ///
  /// For a tap it is the moment of the original delivery, not of the tap: the
  /// value travels with the notification payload.
  final DateTime receivedAt;
}
