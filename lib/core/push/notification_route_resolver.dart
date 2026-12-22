// Maps a notification's `type`+`data` (from an FCM push's data payload — no
// `url` available there) or `url` (from the in-app notification list, which
// reads Laravel's `database` channel rows) to the in-app route to open on
// tap. Shared by notifications_screen.dart (tapping a list item) and
// push_notification_service.dart (tapping a system-tray push) so the two
// paths can never resolve the same notification two different ways.
library;

// Quran Live's own notification `data.type`s (see QuranFeeReminder/
// QuranClassReminder/QuranClassAssigned/QuranLivePaymentConfirmed/
// QuranClassLinkPosted notifications) all land on My Class.
const _quranLiveTypes = {
  'quran_fee_due',
  'quran_class_today',
  'quran_class_assigned',
  'quran_payment_confirmed',
  'quran_class_link_posted',
  'quran_progress_ready',
};

// Nikah types resolved directly off `type` alone — needed because an FCM
// push's data payload never carries `url`, only `type`.
const _nikahPaymentTypes = {
  'payment_confirmed',
  'payment_rejected',
  'nikah_payment_reminder',
};

// NewProposalBatchReceived / NewConsentRequested (see Api\V1\
// NikahMatchmakingController) — both land on "My Matchmaker".
const _nikahMatchmakingTypes = {
  'proposal_batch_received',
  'consent_requested',
};

// CommentReceived/ReactionReceived land on the generic Wall feed — no
// comment/reaction deep-link to the specific item yet, same as web.
// CommunityAnnouncementPosted is handled separately below so it can land
// on the Announcements tab specifically, not buried in "All".
const _wallTypes = {
  'wall_comment',
  'wall_reaction',
  // CommunityPostPublished — every non-announcement Community Post, see
  // that notification's own class docblock.
  'community_post',
  // NewPostFromFollowed: someone you follow posted (levels plan).
  'wall_following_post',
};

// NikahProfileVerified/NikahProfileRejected/NikahProfileSuspended — all land
// on the Nikah hub, which already shows the current verification status
// front and center.
const _nikahStatusTypes = {
  'profile_verified',
  'profile_rejected',
  'profile_suspended',
};

// CourseCertificateDecided — approved or rejected, both land on the
// member's certificates list.
const _certificateTypes = {
  'certificate_approved',
  'certificate_rejected',
};

// DonationReceived/DonationConfirmed — both land on the donate screen. These
// used to carry no `type` at all, and their `url` (route('donate.my'),
// "/my-donations") doesn't contain any of the substrings the url-fallback
// checks below look for ('payment'/'interests'/'browse'/'edit'), so they
// fell all the way through to the final catch-all and opened the Nikah hub
// instead — exactly the "old notification opens the Nikah tab" bug.
const _donationTypes = {
  'donation_received',
  'donation_confirmed',
  // DonationUsed: your donation was spent on something (transparency).
  'donation_used',
};

// CounselingBookingRequested/Confirmed/Cancelled/Reassigned/Reminder — all
// land on the member's own bookings list (Counselor\BookingController /
// CounselingBookingAdminController notify $booking->member for every one
// of these).
const _counselingBookingTypes = {
  'counseling_booking_requested',
  'counseling_booking_confirmed',
  'counseling_booking_cancelled',
  'counseling_booking_reassigned',
  'counseling_booking_reminder',
};

// [data] is the FCM push's full data payload (may be empty/absent for an
// in-app-list tap, which only ever has [url]/[type]).
// The exact Wall post/dua a notification is about (owner, 22 Dec 2026:
// "exactly usi post per land karain"), or null when the payload predates
// these ids — then the caller falls back to the whole feed. Newer payloads
// send wall_type/wall_id; older rows still carry their own ids
// (dua_id, community_post_id, reactable_type+reactable_id).
String? _wallItemRoute(String? type, Map<String, dynamic> data) {
  String? kind = data['wall_type']?.toString();
  String? id = data['wall_id']?.toString();
  if (id == null || id.isEmpty) {
    if (data['dua_id'] != null) {
      kind = 'dua';
      id = data['dua_id'].toString();
    } else if (data['community_post_id'] != null) {
      kind = 'post';
      id = data['community_post_id'].toString();
    } else if (data['reactable_id'] != null) {
      final cls = data['reactable_type']?.toString() ?? '';
      kind = cls.endsWith('DuaRequest') ? 'dua' : (cls.endsWith('CommunityPost') ? 'post' : null);
      id = data['reactable_id'].toString();
    }
  }
  if ((kind != 'dua' && kind != 'post') || id == null || int.tryParse(id) == null) return null;
  return '/wall/item/$kind/$id${type == 'wall_comment' ? '?comments=1' : ''}';
}

// Booking notices sent to the member about their own booking open that
// booking; requested/reassigned can go to the counselor side, so those
// stay on the list.
const _counselingBookingDetailTypes = {
  'counseling_booking_confirmed',
  'counseling_booking_cancelled',
  'counseling_booking_reminder',
};

String? resolveNotificationRoute({String? url, String? type, Map<String, dynamic> data = const {}}) {
  // A son/daughter account's notification copied to the parent.
  if (type == 'child_account') return '/family';
  // The monthly fee notice opens that admission's own fee screen.
  if (type == 'quran_fee_due') {
    final courseId = int.tryParse(data['course_id']?.toString() ?? '');
    final admissionId = int.tryParse(data['admission_id']?.toString() ?? '');
    if (courseId != null && admissionId != null) return '/quran-live/$courseId/subscribe/$admissionId';
  }
  if (_quranLiveTypes.contains(type)) return '/quran-live/my-class';
  if (_nikahPaymentTypes.contains(type)) return '/nikah/payment';
  if (_nikahMatchmakingTypes.contains(type)) return '/nikah/matchmaking';
  // A new verified profile that fits my preferences (22 Dec 2026): open
  // it when I can already view profiles, else the step I still need.
  if (type == 'nikah_new_match') {
    final state = data['state']?.toString();
    final profileId = int.tryParse(data['profile_id']?.toString() ?? '');
    if (state == 'can_view' && profileId != null) return '/nikah/profile/$profileId';
    if (state == 'needs_payment') return '/nikah/payment';
    return '/nikah';
  }
  if (_wallTypes.contains(type) || type == 'community_announcement') {
    final itemRoute = _wallItemRoute(type, data);
    if (itemRoute != null) return itemRoute;
    return type == 'community_announcement' ? '/wall?tag=Announcement' : '/wall';
  }
  if (_nikahStatusTypes.contains(type)) return '/nikah';
  if (_donationTypes.contains(type)) return '/donate';
  if (_counselingBookingDetailTypes.contains(type)) {
    final bookingId = int.tryParse(data['booking_id']?.toString() ?? '');
    // for_member: a reminder also goes to the counselor, whose copy must
    // not open the member-only booking screen.
    if (bookingId != null && data['for_member']?.toString() == '1') return '/counseling/bookings/$bookingId';
  }
  if (_counselingBookingTypes.contains(type)) return '/counseling/bookings';
  if (_certificateTypes.contains(type)) return '/learning/certificates';
  if (type == 'question_answered') {
    final questionId = int.tryParse(data['question_id']?.toString() ?? '');
    return questionId != null ? '/qa?question=$questionId' : '/qa';
  }
  // Follow and badges (levels plan, Phase 2): the other member's profile,
  // the requests list, or your own profile for a badge.
  if (type == 'member_follow' || type == 'member_accepted' || type == 'badge_awarded') {
    final userId = data['user_id'];
    if (userId != null) return '/members/$userId';
  }
  if (type == 'member_request') return '/settings/privacy';
  // Today's tasks reminder (owner, 6 Dec 2026).
  if (type == 'daily_tasks_reminder') return '/journey';
  if (type == 'admin_message_reply') return '/support';
  if (type == 'volunteer_decision') return '/volunteer';
  if (type == 'counselor_certified') return '/dashboard';
  if (type == 'nikah_admin_message') return '/nikah/wizard/step1';
  // NikahInterestReceived lands on the default (Received) tab; accepted is
  // about an interest I SENT, so it needs the Sent tab specifically.
  if (type == 'interest_received') return '/nikah/interests';
  if (type == 'interest_declined') return '/nikah/interests';
  if (type == 'interest_accepted') return '/nikah/interests?tab=sent';
  if (type == 'post_reviewed') {
    final postId = data['post_id'];
    if (postId != null) return '/community/posts/$postId';
  }

  // A push's data payload never carries url — NikahGuardianMessageReceived
  // sends interest_id alongside type for exactly this reason (see
  // app/Notifications/NikahGuardianMessageReceived.php toFcm()).
  if (type == 'guardian_message') {
    final interestId = data['interest_id'];
    if (interestId != null) return '/nikah/interests/$interestId/messages';
  }

  // LeadClientMessageReceived — the counselor<->client channel's counterpart
  // to guardian_message above; sent to whichever side didn't send the
  // message, including the member (client) side.
  if (type == 'lead_client_message') {
    final leadId = data['lead_id'];
    if (leadId != null) return '/nikah/counselor/chat/$leadId';
  }

  // LibraryItemPublished (see app/Notifications/LibraryItemPublished.php) —
  // without this the push's data payload (no url, type+slug only) fell
  // through to the final catch-all and opened the Nikah hub instead of the
  // book that was just announced.
  if (type == 'library_item') {
    final slug = data['library_item_slug'];
    if (slug != null) return '/library/$slug';
  }

  // The web route names all start with 'quran-live.', but the URL PATHS
  // themselves don't consistently — /my-quran-class (my-class) vs
  // /quran-live/{course}/... (fee reminder) — so 'quran' alone is the
  // substring that's actually present in every one of them. No other
  // module's routes contain that word.
  if (url != null && Uri.tryParse(url)?.path.contains('quran') == true) return '/quran-live/my-class';

  // Covers DonationReceived/DonationConfirmed rows already sitting in the
  // database from before `type` was added to their toArray() above — a
  // notification's data is serialized once at creation time, so adding
  // `type` only fixes notifications sent from now on. Pre-existing rows
  // only have `url` (route('donate.my'), "/my-donations"), which this
  // catches the same way the 'quran' substring check above does.
  if (url != null && Uri.tryParse(url)?.path.contains('donat') == true) return '/donate';

  if (url == null) return null;
  final uri = Uri.tryParse(url);
  if (uri == null) return null;

  if (uri.path.contains('payment')) return '/nikah/payment';

  // /nikah/interests/{id}/messages (NikahGuardianMessageReceived's toArray()
  // url) used to match the generic 'interests' check below and lose the id
  // entirely, landing on the Interests list instead of the actual
  // conversation. Checked first so the more specific match wins.
  final messagesMatch = RegExp(r'/nikah/interests/(\d+)/messages').firstMatch(uri.path);
  if (messagesMatch != null) return '/nikah/interests/${messagesMatch.group(1)}/messages';

  if (uri.path.contains('interests')) return '/nikah/interests';
  if (uri.path.contains('browse')) return '/nikah/browse';
  if (uri.path.contains('edit')) return '/nikah/wizard/step1';
  return '/nikah';
}
