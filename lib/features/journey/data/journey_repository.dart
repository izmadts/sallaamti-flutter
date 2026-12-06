import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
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
  Future<Journey> markRead() async {
    final data = await _client.post('/journey/tasks/read');
    return Journey.fromJson(Map<String, dynamic>.from(data['journey'] as Map));
  }
}

final journeyRepositoryProvider = Provider((ref) => JourneyRepository(ref.watch(apiClientProvider)));
final journeyProvider = FutureProvider.autoDispose<Journey>((ref) => ref.watch(journeyRepositoryProvider).show());
