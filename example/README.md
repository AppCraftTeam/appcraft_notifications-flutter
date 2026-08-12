# appcraft_notifications example

Shows the whole API of the package: messages received while the application
runs, taps, a launch from a notification, the permission, the FCM token and a
locally shown notification.

## Running

1. Create a Firebase project and add an Android, an iOS and a web application
   to it.
2. Run `flutterfire configure` in this directory — it replaces the placeholder
   `lib/firebase_options.dart` and puts `google-services.json` and
   `GoogleService-Info.plist` in place.
3. For iOS, upload the APNs key in the Firebase console.
4. For the web, fill in two things by hand — `flutterfire configure` writes
   neither: the configuration in `web/firebase-messaging-sw.js` and the
   `vapidKey` constant in `lib/main.dart`, which is the Web Push certificate
   from Project settings → Cloud Messaging.
5. `flutter run`, or `flutter run -d chrome` for the web.

## What to look at

- `lib/main.dart` — `Firebase.initializeApp()`, the background message handler
  and `AppCraftNotifications.create()` in `main()`, subscriptions to
  `messages`, `taps` and `tokenChanges` in the state of the page.
- `android/app/src/main/AndroidManifest.xml` — the `POST_NOTIFICATIONS`
  permission and `default_notification_channel_id` with the id of the same
  channel that is passed to `create()`.
- `android/app/src/main/res/drawable/ic_notification.xml` — the drawable whose
  name is passed as `androidIcon`.
- `web/firebase-messaging-sw.js` — the background handler of the web
  application; the Dart one is not called there. Its `notificationclick` part
  forwards a tap on a background push back into the application, so such taps
  show up in the log like any other.

Delivery of a push in three states and a tap on a notification are checked by
hand on a device: send a message from the Firebase console to the token the
`Get token` button shows, with the application open, in the background and
closed. On the web there are two states instead of three — the tab open and the
tab closed — and a message that arrives with the tab closed is handled by the
service worker, not by the package.
