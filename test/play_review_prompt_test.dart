import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/core/services/play_review_prompt.dart';

void main() {
  final now = DateTime(2026, 12, 30);

  test('asks only a returning member, a week in, not again for 90 days', () {
    bool ask({int daysIn = 10, int open = 6, int? askedDaysAgo}) => PlayReviewPrompt.shouldAsk(
          now: now,
          firstSeen: now.subtract(Duration(days: daysIn)),
          openDays: open,
          lastAsked: askedDaysAgo == null ? null : now.subtract(Duration(days: askedDaysAgo)),
        );

    expect(ask(), isTrue);
    expect(ask(open: 4), isFalse);
    expect(ask(daysIn: 3), isFalse);
    expect(ask(askedDaysAgo: 30), isFalse);
    expect(ask(askedDaysAgo: 91), isTrue);
    expect(PlayReviewPrompt.shouldAsk(now: now, openDays: 9), isFalse);
  });
}
