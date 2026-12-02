import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/state/auth_controller.dart';
import '../domain/challenge.dart';

// GET list/detail are public on the backend; join/checkin need the token,
// which ApiClient attaches automatically when the member is signed in.
class ChallengesRepository {
  final ApiClient _client;
  ChallengesRepository(this._client);

  Future<List<Challenge>> index() async {
    final data = await _client.get('/challenges');
    return (data['items'] as List).map((e) => Challenge.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<Challenge> show(String slug) async {
    final data = await _client.get('/challenges/$slug');
    return Challenge.fromJson(Map<String, dynamic>.from(data['item'] as Map));
  }

  Future<({Challenge item, String message})> join(String slug) async {
    final data = await _client.post('/challenges/$slug/join');
    return (item: Challenge.fromJson(Map<String, dynamic>.from(data['item'] as Map)), message: data['message']?.toString() ?? '');
  }

  Future<({Challenge item, String message})> checkin(String slug) async {
    final data = await _client.post('/challenges/$slug/checkin');
    return (item: Challenge.fromJson(Map<String, dynamic>.from(data['item'] as Map)), message: data['message']?.toString() ?? '');
  }
}

final challengesRepositoryProvider = Provider((ref) => ChallengesRepository(ref.watch(apiClientProvider)));
