import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/state/auth_controller.dart';

/// One son/daughter account (Api\V1\FamilyController / FamilyAccounts::summary).
class ChildAccount {
  final int id;
  final String name;
  final String? gender;
  final bool hasNikahProfile;
  final String? verificationStatus;

  ChildAccount({required this.id, required this.name, this.gender, required this.hasNikahProfile, this.verificationStatus});

  factory ChildAccount.fromJson(Map<String, dynamic> json) => ChildAccount(
        id: json['id'] as int,
        name: json['name'] as String,
        gender: json['gender'] as String?,
        hasNikahProfile: json['has_nikah_profile'] as bool? ?? false,
        verificationStatus: json['verification_status'] as String?,
      );
}

class FamilyOverview {
  final bool canAdd;
  final List<ChildAccount> children;
  FamilyOverview({required this.canAdd, required this.children});
}

class FamilyRepository {
  final ApiClient _client;
  FamilyRepository(this._client);

  Future<FamilyOverview> overview() async {
    final data = await _client.get('/family/children');
    return FamilyOverview(
      canAdd: data['can_add'] as bool? ?? false,
      children: (data['children'] as List? ?? [])
          .map((e) => ChildAccount.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<String> addChild({required String name, required String gender, String? email, String? phone}) async {
    final data = await _client.post('/family/children', data: {
      'name': name,
      'gender': gender,
      if (email != null && email.isNotEmpty) 'email': email,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
    return data['message'] as String? ?? '';
  }
}

final familyRepositoryProvider = Provider((ref) => FamilyRepository(ref.watch(apiClientProvider)));

final familyOverviewProvider = FutureProvider.autoDispose((ref) => ref.watch(familyRepositoryProvider).overview());
