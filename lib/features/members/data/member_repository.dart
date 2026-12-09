import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/state/auth_controller.dart';

// Public profile, follow, block, mute and privacy (levels plan, Phase 2).
// The server leaves out whatever this viewer may not see, and never sends
// Nikah, counseling, worship challenges or donation amounts.

int _i(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
List<Map<String, dynamic>> _l(dynamic v) => v is List ? v.map((e) => Map<String, dynamic>.from(e as Map)).toList() : const [];

class MemberCard {
  final int id;
  final String name;
  final String? avatar;
  final int? level; // shown on the picture; null when the member hides it
  const MemberCard({required this.id, required this.name, this.avatar, this.level});

  factory MemberCard.fromJson(Map<String, dynamic> j) =>
      MemberCard(id: _i(j['id']), name: j['name']?.toString() ?? '', avatar: j['avatar'] as String?, level: j['level'] == null ? null : _i(j['level']));
}

class MemberBadge {
  final String code;
  final String title;
  final String? reason;
  const MemberBadge({required this.code, required this.title, this.reason});

  factory MemberBadge.fromJson(Map<String, dynamic> j) =>
      MemberBadge(code: j['code']?.toString() ?? '', title: j['title']?.toString() ?? '', reason: j['reason'] as String?);
}

class MemberCertificate {
  final String title;
  final String verifyUrl;
  const MemberCertificate({required this.title, required this.verifyUrl});

  factory MemberCertificate.fromJson(Map<String, dynamic> j) =>
      MemberCertificate(title: j['title']?.toString() ?? '', verifyUrl: j['verify_url']?.toString() ?? '');
}

class MemberPost {
  final int id;
  final String body;
  final String? photoUrl;
  final int reactions;
  final int comments;
  final DateTime? createdAt;
  const MemberPost({required this.id, required this.body, this.photoUrl, required this.reactions, required this.comments, this.createdAt});

  factory MemberPost.fromJson(Map<String, dynamic> j) => MemberPost(
        id: _i(j['id']),
        body: j['body']?.toString() ?? '',
        photoUrl: j['photo_url'] as String?,
        reactions: _i(j['reactions_count']),
        comments: _i(j['comments_count']),
        createdAt: DateTime.tryParse('${j['created_at']}'),
      );
}

class MemberProfile {
  final int id;
  final String name;
  final String? avatar;
  final bool isMe;
  final bool canView;
  final String followStatus; // none | pending | accepted
  final bool followNeedsApproval;
  final bool isBlocked;
  final bool isMuted;
  final int followers;
  final int following;
  final String? memberSince;
  final String? city;
  final String? bio;
  final int? levelNumber;
  final int? levelMax;
  final String? levelName;
  final String? levelColor;
  final List<MemberBadge> adminBadges;
  final List<MemberBadge> donorBadges;
  final List<MemberCertificate> certificates;
  final List<MemberBadge> badges;
  final List<String> modules;
  final List<MemberPost> posts;

  const MemberProfile({
    required this.id,
    required this.name,
    this.avatar,
    required this.isMe,
    required this.canView,
    required this.followStatus,
    required this.followNeedsApproval,
    required this.isBlocked,
    required this.isMuted,
    required this.followers,
    required this.following,
    this.memberSince,
    this.city,
    this.bio,
    this.levelNumber,
    this.levelMax,
    this.levelName,
    this.levelColor,
    this.adminBadges = const [],
    this.donorBadges = const [],
    this.certificates = const [],
    this.badges = const [],
    this.modules = const [],
    this.posts = const [],
  });

  factory MemberProfile.fromJson(Map<String, dynamic> j, {required bool english}) {
    final counts = Map<String, dynamic>.from((j['counts'] ?? {}) as Map);
    final level = j['level'] is Map ? Map<String, dynamic>.from(j['level'] as Map) : null;
    return MemberProfile(
      id: _i(j['id']),
      name: j['name']?.toString() ?? '',
      avatar: j['avatar'] as String?,
      isMe: j['is_me'] == true,
      canView: j['can_view'] == true,
      followStatus: j['follow_status']?.toString() ?? 'none',
      followNeedsApproval: j['follow_needs_approval'] == true,
      isBlocked: j['is_blocked'] == true,
      isMuted: j['is_muted'] == true,
      followers: _i(counts['followers']),
      following: _i(counts['following']),
      memberSince: j['member_since'] as String?,
      city: j['city'] as String?,
      bio: j['bio'] as String?,
      levelNumber: level == null ? null : _i(level['number']),
      levelMax: level == null ? null : _i(level['max']),
      levelName: level == null ? null : (english ? level['name_en'] : level['name_ur'])?.toString(),
      levelColor: level?['tier_color'] as String?,
      adminBadges: _l(j['admin_badges']).map(MemberBadge.fromJson).toList(),
      donorBadges: _l(j['donor_badges']).map(MemberBadge.fromJson).toList(),
      certificates: _l(j['certificates']).map(MemberCertificate.fromJson).toList(),
      badges: _l(j['badges']).map(MemberBadge.fromJson).toList(),
      modules: _l(j['modules']).map((m) => m['label']?.toString() ?? '').toList(),
      posts: _l(j['posts']).map(MemberPost.fromJson).toList(),
    );
  }
}

class PrivacySettings {
  final String profileVisibility;
  final String photoVisibility;
  final String followPolicy;
  final bool showAchievements;
  final bool showDonorBadges;
  final bool shareMilestones;
  final String? bio;

  const PrivacySettings({
    required this.profileVisibility,
    required this.photoVisibility,
    required this.followPolicy,
    required this.showAchievements,
    required this.showDonorBadges,
    required this.shareMilestones,
    this.bio,
  });

  factory PrivacySettings.fromJson(Map<String, dynamic> j) => PrivacySettings(
        profileVisibility: j['profile_visibility']?.toString() ?? 'everyone',
        photoVisibility: j['photo_visibility']?.toString() ?? 'everyone',
        followPolicy: j['follow_policy']?.toString() ?? 'everyone',
        showAchievements: j['show_achievements'] != false,
        showDonorBadges: j['show_donor_badges'] == true,
        shareMilestones: j['share_milestones'] != false,
        bio: j['bio'] as String?,
      );
}

class MemberRepository {
  final ApiClient _client;
  MemberRepository(this._client);

  Future<MemberProfile> profile(int id, {required bool english}) async {
    final data = await _client.get('/members/$id');
    return MemberProfile.fromJson(Map<String, dynamic>.from(data['profile'] as Map), english: english);
  }

  Future<String> follow(int id) async => (await _client.post('/members/$id/follow'))['follow_status']?.toString() ?? 'none';
  Future<void> unfollow(int id) => _client.delete('/members/$id/follow');
  Future<bool> toggleBlock(int id) async => (await _client.post('/members/$id/block'))['is_blocked'] == true;
  Future<bool> toggleMute(int id) async => (await _client.post('/members/$id/mute'))['is_muted'] == true;

  Future<List<MemberCard>> followRequests() async {
    final data = await _client.get('/me/follow-requests');
    return _l(data['requests']).map(MemberCard.fromJson).toList();
  }

  Future<void> answerRequest(int id, bool accept) => _client.post('/members/$id/follow-request', data: {'accept': accept});

  Future<PrivacySettings> privacy() async =>
      PrivacySettings.fromJson(Map<String, dynamic>.from((await _client.get('/me/privacy'))['privacy'] as Map));

  Future<PrivacySettings> updatePrivacy(Map<String, dynamic> changes) async =>
      PrivacySettings.fromJson(Map<String, dynamic>.from((await _client.patch('/me/privacy', data: changes))['privacy'] as Map));
}

final memberRepositoryProvider = Provider((ref) => MemberRepository(ref.watch(apiClientProvider)));
