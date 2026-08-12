// Handles the messages that arrive while this application is closed or sits in
// a background tab. Firebase looks for the file under exactly this name in the
// root of the site.
//
// There is no Dart here on purpose: `FirebaseMessaging.onBackgroundMessage()`
// does nothing on the web, and the background handler of a web application is
// this service worker. Storing a notification history on the web belongs here
// too.

// The click handler is registered BEFORE the Firebase libraries are imported,
// and the order is not a matter of taste. FCM installs its own
// `notificationclick` listener on import, and that one calls
// `stopImmediatePropagation()` — a listener registered after it never runs at
// all. The Firebase documentation states the same requirement:
// https://firebase.google.com/docs/cloud-messaging/js/receive

// Builds the payload of the package out of a clicked notification.
//
// A notification shown by the plugin already carries it. One shown by Firebase
// keeps the original message under `FCM_MSG`, so the payload is assembled from
// there.
function _payloadOf(notification) {
  const data = notification.data || {};
  if (typeof data.payload === 'string') {
    return data.payload;
  }

  const message = data.FCM_MSG;
  if (!message) {
    return '';
  }

  const push = message.notification || {};
  return JSON.stringify({
    messageId: message.fcmMessageId || null,
    title: push.title || null,
    body: push.body || null,
    data: message.data || {},
    receivedAt: new Date().toISOString(),
  });
}

// The plugin parses the identifier as an integer and drops the whole launch
// when it is not one, so a non-numeric tag becomes a zero.
function _idOf(notification) {
  const id = Number.parseInt(notification.tag, 10);
  return Number.isFinite(id) ? String(id) : '0';
}

// The page a click should land on.
//
// `fcm_options.link` of the message wins; FCM validates it against the origin
// of the application before it reaches here. Without it the click opens the
// root of the site.
function _urlOf(notification) {
  const message = (notification.data || {}).FCM_MSG;
  if (!message) {
    return '/';
  }
  const options = message.fcmOptions || message.fcm_options || {};
  const push = message.notification || {};
  return options.link || push.click_action || '/';
}

// Forwards a click into the application in the format
// `flutter_local_notifications_web` reads: a message for an open tab, query
// parameters of the opened URL for a closed one. The package picks both up as
// `taps` and `takeLaunchNotification()` respectively.
async function _handleClick(event) {
  // Takes the click away from the FCM listener that runs after this one —
  // otherwise it opens a window of its own on top of the one opened here.
  // Everything FCM would do with the link is done below.
  event.stopImmediatePropagation();

  // `event.waitUntil()` has to be called before the first await, otherwise the
  // event expires and opening a window later is denied as unrelated to it.
  const clientsPromise = clients.matchAll({
    type: 'window',
    includeUncontrolled: true,
  });
  event.waitUntil(clientsPromise);
  const openClients = await clientsPromise;

  const message = {
    id: _idOf(event.notification),
    payload: _payloadOf(event.notification),
    action: event.action || '',
    reply: event.reply || '',
  };

  if (openClients.length === 0) {
    const url = _urlOf(event.notification);
    const query =
      'notification_id=' + encodeURIComponent(message.id) +
      '&notification_payload=' + encodeURIComponent(message.payload) +
      '&notification_action=' + encodeURIComponent(message.action) +
      '&notification_reply=' + encodeURIComponent(message.reply);
    await clients.openWindow(url + (url.includes('?') ? '&' : '?') + query);
  } else {
    // An open tab is focused rather than duplicated, and the payload reaches
    // the running application as a message.
    const client = openClients[0];
    if (client.focus) {
      await client.focus();
    }
    client.postMessage(message);
  }

  event.notification.close();
}

self.addEventListener('notificationclick', _handleClick);

// A service worker normally takes effect only on the next load; these two make
// it take effect immediately.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(clients.claim()));

// The configuration below is a placeholder, just like `firebase_options.dart` —
// `flutterfire configure` does not write this file, so replace the values by
// hand with the ones of your own project. The SDK version is the one FlutterFire
// is tested against.

importScripts('https://www.gstatic.com/firebasejs/12.17.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/12.17.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'YOUR_WEB_API_KEY',
  appId: 'YOUR_WEB_APP_ID',
  messagingSenderId: 'YOUR_SENDER_ID',
  projectId: 'YOUR_PROJECT_ID',
});

// A message that carries a notification block is shown by Firebase itself, so
// nothing is shown from here — a second copy would only duplicate it. A
// data-only message is not shown at all; showing it is a deliberate decision of
// the application and its place is here.
firebase.messaging();
