/// Google Play Payments policy (warning of 31 Dec 2026, fix by 14 Jan 2027):
/// an app on Play may not take payment for a digital service (the Nikah
/// verification fee, a course certificate, a counselor package) outside Google
/// Play Billing, nor show bank / JazzCash details or ask for a receipt for it.
///
/// Owner's decision (1 Jan 2027): the app shows no fees, amounts, accounts or
/// receipt uploads. A member whose verification is still due is told that a
/// Sallaamti Nikah Counselor will contact them; the fee is settled with the
/// counselor / office, outside the app. The website is unchanged.
///
/// Set to true only together with Google Play Billing.
const bool kInAppPayments = false;
