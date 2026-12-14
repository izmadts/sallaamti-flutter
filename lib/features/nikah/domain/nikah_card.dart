// Mirrors Api\V1\NikahBrowseController::cardPayload().
class NikahCard {
  final int id;
  final int age;
  final String? height;
  final String maritalStatus;
  final String? sect;
  final String? education;
  final String? profession;
  final String city;
  final String? country;
  final String? about;
  final String? gender;
  final Map<String, bool> trustBadges;
  final int matchPercentage;
  final bool hasSentInterest;
  final bool isSaved;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? lastActiveAt;
  // Only present when fetched via the detailed single-profile endpoint.
  final String? expectations;
  final String? familyType;
  final String? ethnicity;
  final String? language;
  final String? prayerFrequency;
  final String? hijabOrBeard;
  final String? diet;
  final String? smokes;
  final String? caste;
  final bool? hasChildren;
  final int? childrenCount;
  final String? livingSituation;
  final String? state;
  // Only present on a card returned by /nikah/who-viewed-me.
  final int? viewCount;
  final DateTime? lastViewedAt;

  NikahCard({
    required this.id,
    required this.age,
    this.height,
    required this.maritalStatus,
    this.sect,
    this.education,
    this.profession,
    required this.city,
    this.country,
    this.about,
    this.gender,
    required this.trustBadges,
    required this.matchPercentage,
    required this.hasSentInterest,
    required this.isSaved,
    this.photoUrl,
    this.createdAt,
    this.lastActiveAt,
    this.expectations,
    this.familyType,
    this.ethnicity,
    this.language,
    this.prayerFrequency,
    this.hijabOrBeard,
    this.diet,
    this.smokes,
    this.caste,
    this.hasChildren,
    this.childrenCount,
    this.livingSituation,
    this.state,
    this.viewCount,
    this.lastViewedAt,
  });

  factory NikahCard.fromJson(Map<String, dynamic> json) => NikahCard(
        id: json['id'] as int,
        // age/marital_status/city are hard-required on a normal, finished
        // profile — but a profile saved mid-way through the NC walk-in
        // wizard (see ClientController's "skip for now, pay later" flow)
        // can still be incomplete while already recorded as having
        // "viewed" someone, which is enough to land it in /who-viewed-me's
        // results. A bare `as int`/`as String` crashed the whole screen
        // with a generic "Something went wrong" for every other viewer in
        // the list too, not just the incomplete one.
        age: json['age'] as int? ?? 0,
        height: json['height'] as String?,
        maritalStatus: json['marital_status'] as String? ?? '',
        sect: json['sect'] as String?,
        education: json['education'] as String?,
        profession: json['profession'] as String?,
        city: json['city'] as String? ?? '',
        country: json['country'] as String?,
        about: json['about'] as String?,
        gender: json['gender'] as String?,
        trustBadges: Map<String, bool>.from(json['trust_badges'] as Map? ?? {}),
        matchPercentage: json['match_percentage'] as int? ?? 0,
        hasSentInterest: json['has_sent_interest'] as bool? ?? false,
        isSaved: json['is_saved'] as bool? ?? false,
        photoUrl: json['photo_url'] as String?,
        createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'] as String) : null,
        lastActiveAt: json['last_active_at'] != null ? DateTime.tryParse(json['last_active_at'] as String) : null,
        expectations: json['expectations'] as String?,
        familyType: json['family_type'] as String?,
        ethnicity: json['ethnicity'] as String?,
        language: json['language'] as String?,
        prayerFrequency: json['prayer_frequency'] as String?,
        hijabOrBeard: json['hijab_or_beard'] as String?,
        diet: json['diet'] as String?,
        smokes: json['smokes'] as String?,
        caste: json['caste'] as String?,
        hasChildren: json['has_children'] is bool ? json['has_children'] as bool : (json['has_children'] == null ? null : json['has_children'] == 1),
        childrenCount: json['children_count'] is int ? json['children_count'] as int : int.tryParse('${json['children_count'] ?? ''}'),
        livingSituation: json['living_situation'] as String?,
        state: json['state'] as String?,
        viewCount: json['view_count'] as int?,
        lastViewedAt: json['last_viewed_at'] != null ? DateTime.tryParse(json['last_viewed_at'] as String) : null,
      );
}
