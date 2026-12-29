import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/state/locale_controller.dart';
import '../../auth/state/auth_controller.dart';
import '../domain/journey.dart';

class JourneyRepository {
  final ApiClient _client;
  JourneyRepository(this._client);

  // Opening the journey also marks today's «حاضری» on the backend.
  Future<Journey> show() async {
    final data = await _client.get('/journey');
    return Journey.fromJson(Map<String, dynamic>.from(data['journey'] as Map));
  }

  // Daily task "read today's verse or hadith".
  // "Who invited you?": a friend's code, in the member's first week.
  Future<Journey> addReferrer(String code) async {
    final data = await _client.post('/journey/referrer', data: {'code': code});
    return Journey.fromJson(Map<String, dynamic>.from(data['journey'] as Map));
  }

  Future<Journey> markRead() async {
    final data = await _client.post('/journey/tasks/read');
    return Journey.fromJson(Map<String, dynamic>.from(data['journey'] as Map));
  }
}

final journeyRepositoryProvider = Provider((ref) => JourneyRepository(ref.watch(apiClientProvider)));
// Watches the language: the top bar's level picture keeps this alive the whole
// session, so without it today's verse/hadith stayed in the old language until
// the app was restarted. The new X-Locale is saved before the state changes.
// 29 Dec 2026 (server load): /journey was the third busiest URL (449 a day),
// asked again on every app resume and every screen with the level picture.
// A journey under 60 s old, for the same member and language, is reused.
// Finishing a task here (read, invite code) or pulling to refresh asks the
// server at once: refreshJourney().
const journeyReuseWindow = Duration(seconds: 60);

class JourneyMemo<T> {
  String? key;
  T? value;
  DateTime? fetchedAt;

  T? freshFor(String forKey, {DateTime? now}) =>
      value != null && fetchedAt != null && key == forKey &&
              (now ?? DateTime.now()).difference(fetchedAt!) < journeyReuseWindow
          ? value
          : null;

  void set(String forKey, T journey, {DateTime? now}) {
    key = forKey;
    value = journey;
    fetchedAt = now ?? DateTime.now();
  }

  void clear() {
    value = null;
    fetchedAt = null;
  }
}

final journeyMemo = JourneyMemo<Journey>();

final journeyProvider = FutureProvider.autoDispose<Journey>((ref) async {
  final locale = ref.watch(localeControllerProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.user?.id));
  final key = '$userId:${locale?.languageCode}';
  final repo = ref.watch(journeyRepositoryProvider);
  final memo = journeyMemo.freshFor(key);
  if (memo != null) return memo;
  final journey = await repo.show();
  journeyMemo.set(key, journey);
  return journey;
});

// Something changed the journey (a task done, a code added) or the member
// pulled to refresh: ask the server, not the memo.
void refreshJourney(WidgetRef ref) {
  journeyMemo.clear();
  ref.invalidate(journeyProvider);
}
