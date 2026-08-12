import 'package:appcraft_notifications/appcraft_notifications.dart';
import 'package:appcraft_notifications/src/local_notifications.dart';
import 'package:appcraft_notifications/src/notification_payload.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  const AndroidNotificationChannel androidChannel = AndroidNotificationChannel(
    'appcraft_notifications_orders',
    'Orders',
    description: 'Order status',
    importance: Importance.max,
  );
  const MethodCodec codec = StandardMethodCodec();

  final List<MethodCall> calls = <MethodCall>[];
  late LocalNotifications local;
  Map<String, Object?> launchDetails = <String, Object?>{
    'notificationLaunchedApp': false,
  };

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    launchDetails = <String, Object?>{'notificationLaunchedApp': false};
    local = LocalNotifications(
      channel: androidChannel,
      androidIcon: 'ic_notification',
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return switch (call.method) {
            'initialize' => true,
            'getNotificationAppLaunchDetails' => launchDetails,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Map<Object?, Object?> argumentsOf(String method) =>
      calls.singleWhere((MethodCall call) => call.method == method).arguments
          as Map<Object?, Object?>;

  Future<void> tap(String? payload) => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(
          MethodCall('didReceiveNotificationResponse', <String, Object?>{
            'notificationId': 1,
            'notificationResponseType': 0,
            'payload': payload,
          }),
        ),
        (ByteData? _) {},
      );

  test('creates the channel once with its own id and importance', () async {
    await local.initialize(onTap: (AppCraftNotification _) {});

    expect(argumentsOf('initialize')['defaultIcon'], 'ic_notification');

    final Map<Object?, Object?> created = argumentsOf(
      'createNotificationChannel',
    );
    expect(created['id'], 'appcraft_notifications_orders');
    expect(created['name'], 'Orders');
    expect(created['importance'], Importance.max.value);
  });

  test('shows a notification with an id derived from the message', () async {
    final AppCraftNotification notification = AppCraftNotification(
      messageId: '0:1700000000000000%abcdef',
      title: 'Order is ready',
      body: 'Pick it up until 21:00',
      data: const <String, String>{'url': 'https://example.com/orders/1'},
      receivedAt: DateTime.utc(2026, 8, 7, 12, 30),
    );

    await local.initialize(onTap: (AppCraftNotification _) {});
    await local.show(notification);

    final Map<Object?, Object?> shown = argumentsOf('show');
    expect(shown['id'], notificationId(notification));
    expect(shown['id'], isNot(0));
    expect(shown['title'], 'Order is ready');

    final AppCraftNotification? payload = decodeNotificationPayload(
      shown['payload'] as String?,
    );
    expect(payload?.messageId, notification.messageId);
    expect(payload?.data, notification.data);
    expect(payload?.receivedAt, notification.receivedAt);
  });

  test('gives different ids to different messages', () {
    final DateTime now = DateTime.utc(2026, 8, 7);
    expect(
      notificationId(AppCraftNotification(messageId: 'a', receivedAt: now)),
      isNot(
        notificationId(AppCraftNotification(messageId: 'b', receivedAt: now)),
      ),
    );
  });

  test('reports a tap on a notification of this package', () async {
    final List<AppCraftNotification> tapped = <AppCraftNotification>[];
    await local.initialize(onTap: tapped.add);

    await tap(
      encodeNotificationPayload(
        AppCraftNotification(
          messageId: '0:1700000000000000%abcdef',
          data: const <String, String>{'url': 'https://example.com/orders/1'},
          receivedAt: DateTime.utc(2026, 8, 7, 12, 30),
        ),
      ),
    );

    expect(tapped, hasLength(1));
    expect(tapped.single.data['url'], 'https://example.com/orders/1');
  });

  test('ignores a tap on a notification of another origin', () async {
    final List<AppCraftNotification> tapped = <AppCraftNotification>[];
    await local.initialize(onTap: tapped.add);

    await tap('{route: /orders/1}');
    await tap(null);

    expect(tapped, isEmpty);
  });

  test('reads the notification the application was launched from', () async {
    launchDetails = <String, Object?>{
      'notificationLaunchedApp': true,
      'notificationResponse': <String, Object?>{
        'notificationId': 1,
        'notificationResponseType': 0,
        'payload': encodeNotificationPayload(
          AppCraftNotification(
            messageId: '0:1700000000000000%abcdef',
            title: 'Order is ready',
            receivedAt: DateTime.utc(2026, 8, 7, 12, 30),
          ),
        ),
      },
    };

    expect(
      (await local.readLaunchNotification())?.messageId,
      '0:1700000000000000%abcdef',
    );
  });

  test('reports no launch notification for an ordinary launch', () async {
    expect(await local.readLaunchNotification(), isNull);
  });
}
