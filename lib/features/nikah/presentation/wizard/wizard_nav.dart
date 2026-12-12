import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens wizard step [step] to change one section from the Review screen.
/// The step then returns straight to Review when saved, instead of walking
/// through every later step again (owner, 12 Dec 2026).
void editWizardStep(BuildContext context, int step) => context.push('/nikah/wizard/step$step?review=1');

/// After a step saves: back to Review if it was opened from there, else on
/// to [nextRoute].
void continueWizard(BuildContext context, String nextRoute) {
  final fromReview = GoRouterState.of(context).uri.queryParameters['review'] == '1';
  if (fromReview && context.canPop()) {
    context.pop();
  } else {
    context.push(nextRoute);
  }
}
