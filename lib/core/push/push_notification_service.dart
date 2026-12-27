import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/api_client.dart';
import '../storage/secure_store.dart';
import '../api/api_exception.dart';
import '../router/app_router.dart';
import 'notification_route_resolver.dart';
import '../../features/notifications/data/notification_repository.dart' show kickUnreadCount;

// Read once by SplashScreen before it decides where to land — a cold start
// from tapping a notification used to lose the race against the splash
// screen's own unconditional context.go('/dashboard'): that go() fires the
// instant auth state resolves, while the old getInitialMessage() check
// inside registerThisDevice() only ran after requestPermission()/getToken()/
// a device-token HTTP call had all already finished, by which point the
// splash screen had already navigated away and the deep-link push on top
// of it landed too late to matter (or silently found a stale context). This
// reads the SAME already-buffered initial message directly and independently,
// fast enough to actually win that race.
final initialPushRouteProvider = FutureProvider<String?>((ref) async {
  try {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    if (message == null) return null;
    return resolveNotificationRoute(type: message.data['type'] as String?, data: message.data);
  } catch (_) {
    return null;
  }
});

const _androidChannel = AndroidNotificationChannel(
  'default_channel',
  'General Notifications',
  description: 'Interest requests, payment confirmations, and profile verification updates.',
  importance: Importance.high,
);

// A member who's turned off notification sound (see the Notifications
// screen's own settings toggle) still gets every notification — this is
// the channel PushNotificationService picks for them server-side; "low"
// importance is what suppresses sound/vibration/heads-up on Android while
// still showing the notification in the shade and the status bar.
const _silentAndroidChannel = AndroidNotificationChannel(
  'silent_channel',
  'Silent Notifications',
  description: 'Same notifications as General, without sound or vibration.',
  importance: Importance.low,
  playSound: false,
  enableVibration: false,
);

final _localNotifications = FlutterLocalNotificationsPlugin();

// Android only shows a push automatically from the system tray while the
// app is backgrounded or terminated — a "notification" payload arriving
// while the app is in the foreground is delivered silently to the Dart
// side with nothing shown on screen unless something displays it. This is
// that something; called once at startup (main.dart), independent of auth.
Future<void> initLocalNotifications() async {
  await _localNotifications.initialize(
    const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    // Tapping a push that arrived while the app was open (shown by
    // _showForegroundNotification below) opens the same exact screen as a
    // system-tray tap; it used to do nothing (22 Dec 2026).
    onDidReceiveNotificationResponse: (response) {
      final payload = response.payload;
      if (payload == null || payload.isEmpty) return;
      try {
        _navigateFromPushData(Map<String, dynamic>.from(jsonDecode(payload) as Map));
      } catch (_) {}
    },
  );

  final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.createNotificationChannel(_androidChannel);
  await androidPlugin?.createNotificationChannel(_silentAndroidChannel);
}

// A push's data payload only ever carries `type` (never `url` — see
// notification_route_resolver.dart's doc comment), so this is the `type`-
// only half of that same resolver. Navigates via rootNavigatorKey rather
// than needing a BuildContext/ref passed in, since this runs from a plain
// top-level Firebase callback, not a widget.
void _navigateFromPushData(Map<String, dynamic> data) {
  final route = resolveNotificationRoute(type: data['type'] as String?, data: data);
  if (route == null) return;

  final context = rootNavigatorKey.currentContext;
  if (context == null) return;
  GoRouter.of(context).push(route);
}

void _showForegroundNotification(RemoteMessage message) {
  // A new notification: the bell's count now, not at the next poll.
  kickUnreadCount();
  final notification = message.notification;
  if (notification == null) return;

  // The channel PushNotificationService picked server-side (default or
  // silent, per the recipient's own sound preference) — Android only auto-
  // applies that choice while the app is backgrounded/terminated; a
  // foreground push is shown manually here, so it has to read the same
  // choice back out of the payload to match.
  final channel = notification.android?.channelId == _silentAndroidChannel.id ? _silentAndroidChannel : _androidChannel;

  _localNotifications.show(
    notification.hashCode,
    notification.title,
    notification.body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: channel.importance,
        priority: channel.importance == Importance.low ? Priority.low : Priority.high,
        playSound: channel.playSound,
        enableVibration: channel.enableVibration,
      ),
    ),
    payload: jsonEncode(message.data),
  );
}

// Handles background/terminated-state pushes. Must be a top-level (or
// static) function — Firebase runs it in its own isolate, so it re-inits
// Firebase itself via Firebase.initializeApp() before touching anything.
// The OS displays the notification from the payload automatically in this
// state; nothing else is needed here unless we later want to react to
// data-only pushes.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

// Requests notification permission, grabs this device's FCM token, and
// keeps it registered with the backend (POST/DELETE /device-token) so a
// push can actually reach this device. Firebase.initializeApp() itself
// happens once in main() before runApp — this only runs once a member is
// signed in, since the registration endpoint requires auth.
class PushNotificationService {
  final ApiClient _client;
  PushNotificationService(this._client);

  // A fresh PushNotificationService instance is constructed per Riverpod
  // provider read (see the provider below), but the underlying
  // FirebaseMessaging.onMessage stream is process-global — a static guard
  // stops registerThisDevice() (called on every login and session-restore)
  // from stacking a duplicate listener and showing each push twice.
  static bool _foregroundListenerAttached = false;

  Future<void> registerThisDevice() async {
    final messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(alert: true, badge: true, sound: true);

    final token = await messaging.getToken();
    if (token != null) await _sendToken(token);

    messaging.onTokenRefresh.listen(_sendToken);

    if (!_foregroundListenerAttached) {
      _foregroundListenerAttached = true;
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      // Tapping a push while the app is backgrounded (not terminated) —
      // the app is already running with a settled route, so there's no
      // splash-screen navigation to race against here, unlike the cold-
      // start case (see initialPushRouteProvider's own comment, which
      // SplashScreen uses for that case instead of this method).
      FirebaseMessaging.onMessageOpenedApp.listen((message) => _navigateFromPushData(message.data));
    }
  }

  Future<void> unregisterThisDevice() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;

    try {
      await _client.delete('/device-token', query: {'token': token});
    } on ApiException {
      // Best-effort on logout — the token row going stale server-side is
      // harmless (a send to it just fails silently on Firebase's end).
    }
  }

  Future<void> _sendToken(String token) async {
    // Inside a son/daughter account the request would carry the child's
    // token and move this phone's pushes off the parent's account.
    if (await SecureStore.readGuardianToken() != null) return;
    try {
      await _client.post('/device-token', data: {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
      });
    } on ApiException {
      // Best-effort — this device simply won't receive pushes until the
      // next successful registration attempt (app relaunch/login).
    }
  }
}

// Constructs its own ApiClient rather than sharing auth_controller.dart's
// apiClientProvider — that file already depends on this one (to trigger
// push registration on login/logout), so sharing the provider would create
// an import cycle. ApiClient is cheap and stateless (reads the bearer token
// fresh from SecureStore per request), so a second instance is harmless.
final pushNotificationServiceProvider = Provider((ref) => PushNotificationService(ApiClient()));
