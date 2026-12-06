import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config/app_config.dart';
import '../../../core/storage/secure_store.dart';
import '../../auth/state/auth_controller.dart';

class VolunteerApplicationInfo {
  final int id;
  final String status;
  final String? city;
  final String? areaOfInterest;
  final String? message;
  final DateTime createdAt;
  final bool hasIdCard;

  VolunteerApplicationInfo({
    required this.id,
    required this.status,
    this.city,
    this.areaOfInterest,
    this.message,
    required this.createdAt,
    required this.hasIdCard,
  });

  factory VolunteerApplicationInfo.fromJson(Map<String, dynamic> json) => VolunteerApplicationInfo(
        id: json['id'] as int,
        status: json['status'] as String,
        city: json['city'] as String?,
        areaOfInterest: json['area_of_interest'] as String?,
        message: json['message'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        hasIdCard: json['has_id_card'] as bool? ?? false,
      );
}

// Conditions to apply (levels plan): Level 5, the 5 daily prayers
// challenge, and the required Quran courses. Earlier applicants are exempt.
class VolunteerCondition {
  final String label;
  final String detail;
  final bool done;
  final String? route;
  const VolunteerCondition({required this.label, required this.detail, required this.done, this.route});

  factory VolunteerCondition.fromJson(Map<String, dynamic> j) => VolunteerCondition(
        label: j['label']?.toString() ?? '',
        detail: j['detail']?.toString() ?? '',
        done: j['done'] == true,
        route: j['app'] as String?,
      );
}

class VolunteerRequirements {
  final bool ok;
  final int done;
  final int total;
  final List<VolunteerCondition> items;
  const VolunteerRequirements({required this.ok, required this.done, required this.total, required this.items});

  factory VolunteerRequirements.fromJson(Map<String, dynamic> j) => VolunteerRequirements(
        ok: j['ok'] == true,
        done: (j['done'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        items: ((j['items'] ?? []) as List).map((e) => VolunteerCondition.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );
}

class VolunteerRepository {
  final ApiClient _client;
  VolunteerRepository(this._client);

  Future<(VolunteerApplicationInfo?, VolunteerRequirements?)> status() async {
    final data = await _client.get('/volunteer/status');
    final app = data['application'] == null ? null : VolunteerApplicationInfo.fromJson(Map<String, dynamic>.from(data['application'] as Map));
    final req = data['requirements'] is Map ? VolunteerRequirements.fromJson(Map<String, dynamic>.from(data['requirements'] as Map)) : null;
    return (app, req);
  }

  Future<VolunteerApplicationInfo> apply({String? city, String? areaOfInterest, String? message}) async {
    final data = await _client.post('/volunteer/apply', data: {
      'city': city,
      'area_of_interest': areaOfInterest,
      'message': message,
    });
    return VolunteerApplicationInfo.fromJson(Map<String, dynamic>.from(data['application'] as Map));
  }

  // The ID card isn't JSON, so this bypasses ApiClient's helpers and talks
  // to Dio directly — same base URL/bearer-token pattern as everywhere
  // else, just a binary response saved to a temp file for share_plus to
  // hand off to the OS (open/save/share).
  Future<File> downloadCertificate() async {
    final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl));
    final token = await SecureStore.readToken();

    final response = await dio.get<List<int>>(
      '/volunteer/certificate',
      options: Options(
        responseType: ResponseType.bytes,
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Sallaamti-Volunteer-ID.pdf');
    await file.writeAsBytes(response.data!);
    return file;
  }
}

final volunteerRepositoryProvider = Provider((ref) => VolunteerRepository(ref.watch(apiClientProvider)));
