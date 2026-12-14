// Mirrors Api\V1\NikahProfileController::profilePayload() on the backend.
class NikahProfile {
  final int id;
  final String publicToken;
  final String? gender;
  final DateTime? dateOfBirth;
  final int age;
  final String? height;
  final String maritalStatus;
  final bool? hasChildren;
  final int? childrenCount;
  final String? livingSituation;
  final String? sect;
  final String? caste;
  final String? prayerFrequency;
  final String? hijabOrBeard;
  final String? smokes;
  final String? diet;
  final String? education;
  final String? profession;
  final String city;
  final String? address;
  final String? state;
  final String? country;
  final String? language;
  final String? familyType;
  // Nullable — a counselor can create a profile without these two filled
  // in yet (web admin wizard relaxed this requirement for a rushed
  // walk-in intake; see Admin\NikahProfileWizardController::saveStep()'s
  // own comment). A non-nullable String here used to crash this whole
  // screen outright the moment such a profile was opened on mobile.
  final String? guardianName;
  final String? guardianContact;
  final String? guardianRelation;
  final String? about;
  final String? expectations;
  final bool hasPhoto;
  final bool allowPhotoSharing;
  final bool hasCnicNumber;
  final String verificationStatus;
  final String? rejectionReason;
  final String visibility;
  final bool isActive;
  final String paymentStatus;
  final String? paymentRejectionReason;
  final DateTime? paymentConfirmedAt;
  final String? paymentAmount;
  final NikahPaymentInstructions paymentInstructions;
  // "Paused for non-payment" vs the member's own separate voluntary
  // isActive toggle — both end up isActive=false, but only this one
  // should show the "Extend 7 Days" prompt. See NikahProfile::
  // isPausedForNonPayment() on the backend.
  final bool isPausedForNonPayment;
  final int? paymentDeadlineDaysRemaining;
  final bool canExtendPaymentDeadline;
  final int paymentDeadlineExtensionsUsed;
  final int maxPaymentDeadlineExtensions;
  final String? supportWhatsappLink;
  final int? prefMinAge;
  final int? prefMaxAge;
  final String? prefCity;
  final String? prefSect;
  final String? prefEducation;
  final String? prefMaritalStatus;
  final String? prefIncome;
  final String? prefOther;
  // Sent to build 67+ (Api\V1\NikahProfileController::profilePayload()):
  // the multi-select partner preferences as lists, and whether "Any" was
  // picked. An old free-text pref_sect comes back as a one-item list.
  final List<String> prefSectList;
  final List<String> prefMaritalStatusList;
  final bool prefSectAny;
  final bool prefMaritalStatusAny;
  final int completenessPercentage;
  final bool canBrowse;
  // Share text with my public link; null until the profile is verified/live.
  final String? shareText;

  NikahProfile({
    required this.id,
    required this.publicToken,
    this.gender,
    this.dateOfBirth,
    required this.age,
    this.height,
    required this.maritalStatus,
    this.hasChildren,
    this.childrenCount,
    this.livingSituation,
    this.sect,
    this.caste,
    this.prayerFrequency,
    this.hijabOrBeard,
    this.smokes,
    this.diet,
    this.education,
    this.profession,
    required this.city,
    this.address,
    this.state,
    this.country,
    this.language,
    this.familyType,
    this.guardianName,
    this.guardianContact,
    this.guardianRelation,
    this.about,
    this.expectations,
    required this.hasPhoto,
    required this.allowPhotoSharing,
    required this.hasCnicNumber,
    required this.verificationStatus,
    this.rejectionReason,
    required this.visibility,
    required this.isActive,
    required this.paymentStatus,
    this.paymentRejectionReason,
    this.paymentConfirmedAt,
    this.paymentAmount,
    required this.paymentInstructions,
    this.isPausedForNonPayment = false,
    this.paymentDeadlineDaysRemaining,
    this.canExtendPaymentDeadline = true,
    this.paymentDeadlineExtensionsUsed = 0,
    this.maxPaymentDeadlineExtensions = 3,
    this.supportWhatsappLink,
    this.prefMinAge,
    this.prefMaxAge,
    this.prefCity,
    this.prefSect,
    this.prefEducation,
    this.prefMaritalStatus,
    this.prefIncome,
    this.prefOther,
    this.prefSectList = const [],
    this.prefMaritalStatusList = const [],
    this.prefSectAny = false,
    this.prefMaritalStatusAny = false,
    required this.completenessPercentage,
    required this.canBrowse,
    this.shareText,
  });

  factory NikahProfile.fromJson(Map<String, dynamic> json) => NikahProfile(
    id: json['id'] as int,
    publicToken: json['public_token'] as String,
    shareText: json['share_text'] as String?,
    gender: json['gender'] as String?,
    dateOfBirth: json['date_of_birth'] != null ? DateTime.tryParse(json['date_of_birth'] as String) : null,
    age: json['age'] as int,
    height: json['height'] as String?,
    maritalStatus: json['marital_status'] as String,
    hasChildren: json['has_children'] as bool?,
    childrenCount: json['children_count'] as int?,
    livingSituation: json['living_situation'] as String?,
    sect: json['sect'] as String?,
    caste: json['caste'] as String?,
    prayerFrequency: json['prayer_frequency'] as String?,
    hijabOrBeard: json['hijab_or_beard'] as String?,
    smokes: json['smokes'] as String?,
    diet: json['diet'] as String?,
    education: json['education'] as String?,
    profession: json['profession'] as String?,
    city: json['city'] as String,
    address: json['address'] as String?,
    state: json['state'] as String?,
    country: json['country'] as String?,
    language: json['language'] as String?,
    familyType: json['family_type'] as String?,
    guardianName: json['guardian_name'] as String?,
    guardianContact: json['guardian_contact'] as String?,
    guardianRelation: json['guardian_relation'] as String?,
    about: json['about'] as String?,
    expectations: json['expectations'] as String?,
    hasPhoto: json['has_photo'] as bool? ?? false,
    allowPhotoSharing: json['allow_photo_sharing'] as bool? ?? true,
    hasCnicNumber: json['has_cnic_number'] as bool? ?? false,
    verificationStatus: json['verification_status'] as String,
    rejectionReason: json['rejection_reason'] as String?,
    visibility: json['visibility'] as String,
    isActive: json['is_active'] as bool? ?? true,
    paymentStatus: json['payment_status'] as String,
    paymentRejectionReason: json['payment_rejection_reason'] as String?,
    paymentConfirmedAt: DateTime.tryParse(json['payment_confirmed_at'] as String? ?? ''),
    paymentAmount: json['payment_amount']?.toString(),
    paymentInstructions: NikahPaymentInstructions.fromJson(
      json['payment_instructions'] as Map<String, dynamic>? ?? const {},
    ),
    isPausedForNonPayment: json['is_paused_for_non_payment'] as bool? ?? false,
    paymentDeadlineDaysRemaining: json['payment_deadline_days_remaining'] as int?,
    canExtendPaymentDeadline: json['can_extend_payment_deadline'] as bool? ?? true,
    paymentDeadlineExtensionsUsed: json['payment_deadline_extensions_used'] as int? ?? 0,
    maxPaymentDeadlineExtensions: json['max_payment_deadline_extensions'] as int? ?? 3,
    supportWhatsappLink: json['support_whatsapp_link'] as String?,
    prefMinAge: json['pref_min_age'] as int?,
    prefMaxAge: json['pref_max_age'] as int?,
    prefCity: json['pref_city'] as String?,
    prefSect: json['pref_sect'] as String?,
    prefEducation: json['pref_education'] as String?,
    prefMaritalStatus: json['pref_marital_status'] as String?,
    prefIncome: json['pref_income'] as String?,
    prefOther: json['pref_other'] as String?,
    prefSectList: _stringList(json['pref_sect_list']),
    prefMaritalStatusList: _stringList(json['pref_marital_status_list']),
    prefSectAny: json['pref_sect_any'] as bool? ?? false,
    prefMaritalStatusAny: json['pref_marital_status_any'] as bool? ?? false,
    completenessPercentage: json['completeness_percentage'] as int? ?? 0,
    canBrowse: json['can_browse'] as bool? ?? false,
  );

  static List<String> _stringList(Object? raw) =>
      raw is List ? raw.map((e) => e.toString()).toList() : const [];

  bool get _needsFamilyDetails => const ['divorced', 'khula', 'widowed', 'separated', 'married'].contains(maritalStatus);

  static bool _blank(String? v) => v == null || v.trim().isEmpty;

  /// The wizard steps (1-4, matching the shared order: Basic, Deen &
  /// Education, Family & Guardian, About & Partner Preferences) that still
  /// miss a required field. Step 5 (photo, CNIC, visibility) has nothing
  /// required: photo and CNIC are optional (owner, 29 Nov 2026).
  List<int> get incompleteSteps => [
        if (dateOfBirth == null ||
            _blank(height) ||
            _blank(city) ||
            (_needsFamilyDetails && hasChildren == null) ||
            (_needsFamilyDetails && _blank(livingSituation)))
          1,
        if (_blank(sect) || _blank(education) || _blank(profession)) 2,
        if (_blank(guardianName) || _blank(guardianContact) || _blank(guardianRelation)) 3,
        if (_blank(expectations) ||
            prefMinAge == null ||
            prefMaxAge == null ||
            (!prefSectAny && prefSectList.isEmpty) ||
            (!prefMaritalStatusAny && prefMaritalStatusList.isEmpty))
          4,
      ];

  /// Every required field is filled. This used to be `hasPhoto`, left over
  /// from when the photo was required, so a member who skipped the
  /// (optional) photo was told on Review to go back and finish
  /// verification and could never submit (owner's report, 12 Dec 2026).
  bool get isComplete => incompleteSteps.isEmpty;

  /// For the Nikah home screen: past the wizard. A profile that has already
  /// paid or been verified counts even if a field made required in Dec 2026
  /// (guardian relation, partner preferences) is still empty, so existing
  /// members are not sent back into the wizard.
  bool get isSetupDone =>
      isComplete || verificationStatus == 'verified' || paymentStatus == 'submitted' || paymentStatus == 'confirmed';
}

// Wherever to actually send the verification fee — configured by admins in
// Settings, same source of truth the web payment page reads from. Any of
// these can be null if that method hasn't been configured yet.
class NikahPaymentInstructions {
  final String? jazzcashNumber;
  final String? jazzcashAccountTitle;
  final String? easypaisaNumber;
  final String? bankName;
  final String? bankAccountTitle;
  final String? bankAccountNumber;
  final String? bankAccountIban;

  const NikahPaymentInstructions({
    this.jazzcashNumber,
    this.jazzcashAccountTitle,
    this.easypaisaNumber,
    this.bankName,
    this.bankAccountTitle,
    this.bankAccountNumber,
    this.bankAccountIban,
  });

  factory NikahPaymentInstructions.fromJson(Map<String, dynamic> json) =>
      NikahPaymentInstructions(
        jazzcashNumber: json['jazzcash_number'] as String?,
        jazzcashAccountTitle: json['jazzcash_account_title'] as String?,
        easypaisaNumber: json['easypaisa_number'] as String?,
        bankName: json['bank_name'] as String?,
        bankAccountTitle: json['bank_account_title'] as String?,
        bankAccountNumber: json['bank_account_number'] as String?,
        bankAccountIban: json['bank_account_iban'] as String?,
      );

  bool get hasJazzcash => jazzcashNumber != null && jazzcashNumber!.isNotEmpty;
  bool get hasEasypaisa =>
      easypaisaNumber != null && easypaisaNumber!.isNotEmpty;
  bool get hasBankTransfer => bankName != null && bankName!.isNotEmpty;
  bool get hasAnyMethod => hasJazzcash || hasEasypaisa || hasBankTransfer;
}
