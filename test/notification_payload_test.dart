import 'package:appcraft_notifications/appcraft_notifications.dart';
import 'package:appcraft_notifications/src/notification_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('encodeNotificationPayload', () {
    test('survives a round trip with values that break a naive format', () {
      final AppCraftNotification source = AppCraftNotification(
        messageId: '0:1700000000000000%abcdef',
        title: 'Order: 12, ready',
        body: 'Pick it up until 21:00',
        data: <String, String>{
          'url': 'https://example.com/orders/1?from=push&ref=a,b',
          'note': '  a: b, c  ',
          'json': '{"nested": [1, 2]}',
        },
        receivedAt: DateTime.utc(2026, 8, 7, 12, 30, 15, 250),
      );

      final AppCraftNotification? restored = decodeNotificationPayload(
        encodeNotificationPayload(source),
      );

      expect(restored, isNotNull);
      expect(restored!.messageId, source.messageId);
      expect(restored.title, source.title);
      expect(restored.body, source.body);
      expect(restored.data, source.data);
      expect(restored.receivedAt, source.receivedAt);
    });

    test('keeps an empty notification empty', () {
      final AppCraftNotification? restored = decodeNotificationPayload(
        encodeNotificationPayload(
          AppCraftNotification(receivedAt: DateTime.utc(2026)),
        ),
      );

      expect(restored, isNotNull);
      expect(restored!.messageId, isNull);
      expect(restored.title, isNull);
      expect(restored.body, isNull);
      expect(restored.data, isEmpty);
    });
  });

  group('decodeNotificationPayload', () {
    test('returns nothing when there is no payload', () {
      expect(decodeNotificationPayload(null), isNull);
    });

    test('returns nothing for a payload of another origin', () {
      expect(decodeNotificationPayload(''), isNull);
      expect(decodeNotificationPayload('{"route": "/orders/1"}'), isNull);
      expect(decodeNotificationPayload('{title: Order, body: Ready}'), isNull);
      expect(decodeNotificationPayload('[1, 2, 3]'), isNull);
      expect(decodeNotificationPayload('"just a string"'), isNull);
      expect(decodeNotificationPayload('{"receivedAt": "yesterday"}'), isNull);
    });

    test('reads the payload a web service worker builds for a tap', () {
      // The shape example/web/firebase-messaging-sw.js writes for a
      // notification Firebase showed itself: the same keys, but composed
      // outside of the package.
      final AppCraftNotification? restored = decodeNotificationPayload(
        '{"messageId": "0:1700000000000000%abcdef", '
        '"title": "Order is ready", "body": "Pick it up until 21:00", '
        '"data": {"route": "/orders/1"}, '
        '"receivedAt": "2026-08-07T12:30:15.250Z"}',
      );

      expect(restored, isNotNull);
      expect(restored!.messageId, '0:1700000000000000%abcdef');
      expect(restored.title, 'Order is ready');
      expect(restored.data, <String, String>{'route': '/orders/1'});
      expect(restored.receivedAt, DateTime.utc(2026, 8, 7, 12, 30, 15, 250));
    });

    test('tolerates a payload with the fields of a wrong type', () {
      final AppCraftNotification? restored = decodeNotificationPayload(
        '{"messageId": 42, "title": [], "data": "none", '
        '"receivedAt": "2026-08-07T12:30:15.250Z"}',
      );

      expect(restored, isNotNull);
      expect(restored!.messageId, isNull);
      expect(restored.title, isNull);
      expect(restored.data, isEmpty);
      expect(restored.receivedAt, DateTime.utc(2026, 8, 7, 12, 30, 15, 250));
    });
  });
}
