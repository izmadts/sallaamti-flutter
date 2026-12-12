// Mirrors App\Http\Resources\Api\UserResource on the backend — keep the two
// in sync by hand; there are few enough fields that a shared schema tool
// would be more overhead than it saves right now.
class AppUser {
  final int id;
  final String name;
  final String? username;
  final String? email;
  final String? phone;
  final String? gender;
  final String? city;
  final String avatarUrl;
  final List<String> roles;
  final Map<String, bool> modules;
  final bool hasNikahProfile;
  final bool mustChangePassword;
  // False means there's no real password to check yet (e.g. a phone+OTP
  // self-signup) — see the backend UserResource's own comment.
  final bool hasRealPassword;
  // Same test the web's Post::isAutoPublishedFor() uses — gates the
  // Community Posts feature in the app; common members are pointed at Wall
  // for their own posting instead.
  final bool canWritePosts;
  // "Silent" mode, not "off" — see the backend's notification_sound_enabled
  // migration comment. True (sound on) by default.
  final bool notificationSoundEnabled;
  // Set on a son/daughter account: the parent who manages it (12 Dec 2026).
  final String? guardianName;
  final int childrenCount;

  bool get isChildAccount => guardianName != null;

  AppUser({
    required this.id,
    required this.name,
    this.username,
    this.email,
    this.phone,
    this.gender,
    this.city,
    required this.avatarUrl,
    required this.roles,
    required this.modules,
    required this.hasNikahProfile,
    this.mustChangePassword = false,
    this.hasRealPassword = true,
    this.canWritePosts = false,
    this.notificationSoundEnabled = true,
    this.guardianName,
    this.childrenCount = 0,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as int,
        name: json['name'] as String,
        username: json['username'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        gender: json['gender'] as String?,
        city: json['city'] as String?,
        avatarUrl: json['avatar_url'] as String? ?? '',
        roles: (json['roles'] as List? ?? []).map((e) => e.toString()).toList(),
        modules: Map<String, bool>.from(json['modules'] as Map? ?? {}),
        hasNikahProfile: json['has_nikah_profile'] as bool? ?? false,
        mustChangePassword: json['must_change_password'] as bool? ?? false,
        hasRealPassword: json['has_real_password'] as bool? ?? true,
        canWritePosts: json['can_write_posts'] as bool? ?? false,
        notificationSoundEnabled: json['notification_sound_enabled'] as bool? ?? true,
        guardianName: (json['guardian'] as Map?)?['name'] as String?,
        childrenCount: (json['children_count'] as num?)?.toInt() ?? 0,
      );

  AppUser copyWith({bool? mustChangePassword, bool? hasRealPassword, bool? notificationSoundEnabled}) => AppUser(
        id: id,
        name: name,
        username: username,
        email: email,
        phone: phone,
        gender: gender,
        city: city,
        avatarUrl: avatarUrl,
        roles: roles,
        modules: modules,
        hasNikahProfile: hasNikahProfile,
        mustChangePassword: mustChangePassword ?? this.mustChangePassword,
        hasRealPassword: hasRealPassword ?? this.hasRealPassword,
        canWritePosts: canWritePosts,
        notificationSoundEnabled: notificationSoundEnabled ?? this.notificationSoundEnabled,
        guardianName: guardianName,
        childrenCount: childrenCount,
      );
}
