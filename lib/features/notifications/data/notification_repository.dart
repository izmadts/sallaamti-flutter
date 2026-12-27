import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/state/auth_controller.dart';

class AppNotification {
  final String id;
  final String? type;
  final String? message;
  final String? url;
  final bool read;
  final DateTime createdAt;
  // The notification's full raw database payload (post_id, comment_id,
  // interest_id, lead_id, etc. — whatever that notification class's
  // toArray() included beyond type/message/url). Several resolver branches
  // in notification_route_resolver.dart (post_reviewed, guardian_message,
  // lead_client_message) need one of these ids to build the exact deep
  // link — without passing this through, tapping a notification from this
  // in-app list (as opposed to a live push, which always carries its full
  // data payload) had nothing for those branches to read and fell through
  // to a generic/wrong screen.
  final Map<String, dynamic> data;

  AppNotification({
    required this.id,
    this.type,
    this.message,
    this.url,
    required this.read,
    required this.createdAt,
    this.data = const {},
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'] as String,
        type: json['type'] as String?,
        message: json['message'] as String?,
        url: json['url'] as String?,
        read: json['read'] as bool? ?? false,
        createdAt: DateTime.parse(json['created_at'] as String),
        data: json['data'] != null ? Map<String, dynamic>.from(json['data'] as Map) : const {},
      );
}

class NotificationRepository {
  final ApiClient _client;
  NotificationRepository(this._client);

  Future<({List<AppNotification> notifications, int unreadCount})> index() async {
    final data = await _client.get('/notifications');
    return (
      notifications: (data['notifications'] as List).map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      unreadCount: data['unread_count'] as int? ?? 0,
    );
  }

  Future<int> unreadCount() async {
    final data = await _client.get('/notifications/unread-count');
    return data['unread_count'] as int? ?? 0;
  }

  Future<void> markRead(String id) => _client.post('/notifications/$id/read');

  Future<void> markAllRead() => _client.post('/notifications/read-all');
}

final notificationRepositoryProvider = Provider((ref) => NotificationRepository(ref.watch(apiClientProvider)));

// A single fetch only reflects reality at the moment the dashboard happened
// to mount — a push arriving while the member is just sitting on a screen
// would otherwise leave the badge stale until some unrelated navigation
// re-triggered it. Polling keeps it honest without needing to wire the FCM
// foreground handler (a plain top-level function, outside the widget tree)
// into Riverpod's provider graph just for this.
// How often the badge asks while the app is on screen.
const unreadPollInterval = Duration(seconds: 120);
// A screen with the bell opened within this long of the last ask reuses it.
const unreadReuseWindow = Duration(seconds: 45);

// The last count the server gave, for one member. Every screen with a bell
// used to ask again as it opened (the provider is re-created per screen).
class UnreadCountMemo {
  int? userId;
  int? value;
  DateTime? fetchedAt;

  bool isFreshFor(int? forUser, {DateTime? now}) =>
      value != null &&
      fetchedAt != null &&
      forUser != null &&
      forUser == userId &&
      (now ?? DateTime.now()).difference(fetchedAt!) < unreadReuseWindow;

  void set(int? forUser, int count, {DateTime? now}) {
    userId = forUser;
    value = count;
    fetchedAt = now ?? DateTime.now();
  }

  void clear() {
    value = null;
    fetchedAt = null;
  }
}

final unreadCountMemo = UnreadCountMemo();

// The bell after the member comes back from the notifications screen:
// ask the server again, not the memo.
void refreshUnreadCount(WidgetRef ref) {
  unreadCountMemo.clear();
  ref.invalidate(unreadNotificationCountProvider);
}

// Cuts the wait to the next ask short: a push arrived, or the app came back
// to the screen (owner list, 27 Dec 2026: count at once, not at the next tick).
Completer<void>? _unreadWait;

void kickUnreadCount() {
  unreadCountMemo.clear();
  final wait = _unreadWait;
  _unreadWait = null;
  if (wait != null && !wait.isCompleted) wait.complete();
}

Future<void> _waitForNextUnreadAsk() {
  final wait = Completer<void>();
  _unreadWait = wait;
  final timer = Timer(unreadPollInterval, () {
    if (!wait.isCompleted) wait.complete();
  });
  return wait.future.whenComplete(timer.cancel);
}

final unreadNotificationCountProvider = StreamProvider.autoDispose<int>((ref) async* {
  final repo = ref.watch(notificationRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.user?.id));
  // 13 Dec 2026: every 20 s, also in the background (~2,800 requests a day),
  // then every 60 s while on screen. 27 Dec 2026 it was still the busiest URL
  // (~1,000 a day): now every 120 s while the app is on screen, and opening
  // another screen with the bell reuses a count under 45 s old.
  // Back on screen after the background: ask once at once (nothing is asked
  // while the app is in the background).
  final lifecycle = AppLifecycleListener(onResume: kickUnreadCount);
  ref.onDispose(lifecycle.dispose);
  var first = true;
  while (true) {
    final onScreen = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (first && unreadCountMemo.isFreshFor(userId)) {
      yield unreadCountMemo.value!;
    } else if (first || onScreen) {
      try {
        final count = await repo.unreadCount();
        unreadCountMemo.set(userId, count);
        yield count;
      } catch (_) {
        // Transient network hiccup — keep the last-known count on screen and
        // just try again next tick rather than surfacing an error state for
        // what's a minor badge number.
      }
    }
    first = false;
    await _waitForNextUnreadAsk();
  }
});

final notificationsListProvider = FutureProvider.autoDispose((ref) => ref.watch(notificationRepositoryProvider).index());
