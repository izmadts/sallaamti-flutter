import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Install/activation tracking only, for Meta Ads attribution — not
// Facebook Login (flutter_facebook_auth, dropped for recurring native-SDK/
// key-hash crashes, stays removed). The native SDK auto-logs its own
// install/open signals once initialized via the ApplicationId in
// AndroidManifest.xml; logging this event explicitly here is just the one
// extra, Meta-documented call on top of that (AppEventsConstants
// .EVENT_NAME_ACTIVATED_APP on the native side — this package has no
// named constant for it, so the raw event name is used directly).
Future<void> initMetaAppEvents() async {
  try {
    await FacebookAppEvents().logEvent(name: 'fb_mobile_activate_app');
  } catch (_) {
    // Never block app startup over an ad-attribution signal.
  }
}

// CompleteRegistration — logged the moment a member finishes the Nikah
// wizard and submits their profile for verification (NikahReviewScreen's
// _submit()). That's the real "signed up for the thing we're actually
// advertising" moment for Meta's ad-campaign optimization, not the bare
// account registration/login, which fires no event of its own here.
Future<void> logNikahProfileCompleted({String? gender}) async {
  try {
    // One event, both params — logCompletedRegistration() alone only sets
    // fb_registration_method; this adds gender onto the same call instead
    // of firing a second CompleteRegistration (which would double-count
    // every submission for ad optimization).
    await FacebookAppEvents().logEvent(
      name: FacebookAppEvents.eventNameCompletedRegistration,
      parameters: {
        FacebookAppEvents.paramNameRegistrationMethod: 'nikah_profile',
        if (gender != null) 'gender': gender,
      },
    );
  } catch (_) {
    // Never block the wizard over an ad-attribution signal.
  }
}

// InitiatedCheckout — the member sent their verification-fee proof
// (NikahPaymentScreen's _submit()). Not a Purchase: the money only counts
// once the team confirms it (owner, 29 Nov 2026).
Future<void> logVerificationFeeSubmitted(double amount) async {
  try {
    await FacebookAppEvents().logInitiatedCheckout(totalPrice: amount, currency: 'PKR');
  } catch (_) {
    // Never block the payment flow over an ad-attribution signal.
  }
}

// Purchase — once the fee is confirmed (seen on the next profile load after
// admin/customer service confirmed it). Same event id as the website's
// Conversions API event (nikah_fee_<profile id>) so Meta counts it once.
// Logged once per profile per device, and only for a confirmation in the
// last 7 days so members who paid long ago don't all fire on update.
Future<void> logVerificationFeeConfirmedOnce({required int profileId, required double amount, DateTime? confirmedAt}) async {
  if (amount <= 0 || confirmedAt == null) return;
  if (DateTime.now().difference(confirmedAt).inDays > 7) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final key = 'meta_purchase_logged_$profileId';
    if (prefs.getBool(key) == true) return;
    final eventId = 'nikah_fee_$profileId';
    await FacebookAppEvents().logPurchase(
      amount: amount,
      currency: 'PKR',
      parameters: {
        'event_id': eventId,
        'fb_order_id': eventId,
        'fb_content_type': 'nikah_verification_fee',
      },
    );
    await prefs.setBool(key, true);
  } catch (_) {
    // Never block the app over an ad-attribution signal.
  }
}
