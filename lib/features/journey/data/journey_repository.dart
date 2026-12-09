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
final journeyProvider = FutureProvider.autoDispose<Journey>((ref) {
  ref.watch(localeControllerProvider);
  return ref.watch(journeyRepositoryProvider).show();
});
