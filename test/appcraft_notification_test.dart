import 'package:appcraft_notifications/appcraft_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppCraftNotification.fromRemoteMessage', () {
    test('takes the identifier, the title and the body of the message', () {
      final AppCraftNotification notification =
          AppCraftNotification.fromRemoteMessage(
            const RemoteMessage(
              messageId: '0:1700000000000000%abcdef',
              notification: RemoteNotification(
                title: 'Order is ready',
                body: 'Pick it up until 21:00',
              ),
            ),
          );

      expect(notification.messageId, '0:1700000000000000%abcdef');
      expect(notification.title, 'Order is ready');
      expect(notification.body, 'Pick it up until 21:00');
    });

    test('leaves the title and the body empty for a data-only message', () {
      final AppCraftNotification notification =
          AppCraftNotification.fromRemoteMessage(
            const RemoteMessage(data: <String, dynamic>{'type': 'sync'}),
          );

      expect(notification.title, isNull);
      expect(notification.body, isNull);
      expect(notification.data, <String, String>{'type': 'sync'});
    });

    test('converts the values of the data to strings', () {
      final AppCraftNotification notification =
          AppCraftNotification.fromRemoteMessage(
            const RemoteMessage(
              data: <String, dynamic>{
                'url': 'https://example.com/orders/1?from=push',
                'count': 3,
                'empty': null,
              },
            ),
          );

      expect(notification.data, <String, String>{
        'url': 'https://example.com/orders/1?from=push',
        'count': '3',
        'empty': '',
      });
    });
  });
}
