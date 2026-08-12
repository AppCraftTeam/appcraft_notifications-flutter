import 'dart:convert';

import 'appcraft_notification.dart';

/// Payload keys of a locally shown notification.
const String _messageIdKey = 'messageId';
const String _titleKey = 'title';
const String _bodyKey = 'body';
const String _dataKey = 'data';
const String _receivedAtKey = 'receivedAt';

/// Serializes [notification] into the payload of a local notification.
///
/// The payload is the only thing that survives a tap on a shown notification
/// and a cold start, so it carries the whole notification and not just its
/// data. The format is JSON and belongs to the package: an application never
/// composes it and never parses it.
String encodeNotificationPayload(AppCraftNotification notification) =>
    jsonEncode(<String, dynamic>{
      _messageIdKey: notification.messageId,
      _titleKey: notification.title,
      _bodyKey: notification.body,
      _dataKey: notification.data,
      _receivedAtKey: notification.receivedAt.toIso8601String(),
    });

/// Restores a notification from the payload of a local notification.
///
/// Returns `null` for anything that is not a payload written by
/// [encodeNotificationPayload]: the callback also fires for notifications of
/// other origin, and a broken payload must not bring the application down on
/// a tap. A `null` means there is nothing to report and nowhere to navigate.
AppCraftNotification? decodeNotificationPayload(String? payload) {
  if (payload == null) {
    return null;
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(payload);
  } on FormatException {
    return null;
  }

  if (decoded is! Map<String, dynamic>) {
    return null;
  }

  final Object? receivedAt = decoded[_receivedAtKey];
  final DateTime? timestamp = receivedAt is String
      ? DateTime.tryParse(receivedAt)
      : null;
  if (timestamp == null) {
    return null;
  }

  final Object? data = decoded[_dataKey];

  return AppCraftNotification(
    messageId: decoded[_messageIdKey] is String
        ? decoded[_messageIdKey] as String
        : null,
    title: decoded[_titleKey] is String ? decoded[_titleKey] as String : null,
    body: decoded[_bodyKey] is String ? decoded[_bodyKey] as String : null,
    data: data is Map<String, dynamic>
        ? <String, String>{
            for (final MapEntry<String, dynamic> entry in data.entries)
              entry.key: entry.value?.toString() ?? '',
          }
        : const <String, String>{},
    receivedAt: timestamp,
  );
}
