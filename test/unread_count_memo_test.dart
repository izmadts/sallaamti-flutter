import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/notifications/data/notification_repository.dart';

void main() {
  final t0 = DateTime(2026, 12, 27, 10);

  test('a count under 45 seconds old is reused for the same member', () {
    final memo = UnreadCountMemo()..set(7, 3, now: t0);
    expect(memo.isFreshFor(7, now: t0.add(const Duration(seconds: 30))), isTrue);
    expect(memo.isFreshFor(7, now: t0.add(const Duration(seconds: 46))), isFalse);
  });

  test('never reused for another member (family switch, logout)', () {
    final memo = UnreadCountMemo()..set(7, 3, now: t0);
    expect(memo.isFreshFor(8, now: t0), isFalse);
    expect(memo.isFreshFor(null, now: t0), isFalse);
  });

  test('cleared after the notifications screen', () {
    final memo = UnreadCountMemo()..set(7, 3, now: t0);
    memo.clear();
    expect(memo.isFreshFor(7, now: t0), isFalse);
  });

  test('a push or coming back to the app drops the remembered count', () {
    unreadCountMemo.set(7, 3);
    expect(unreadCountMemo.isFreshFor(7), isTrue);
    kickUnreadCount();
    expect(unreadCountMemo.isFreshFor(7), isFalse);
  });

  test('polls every two minutes', () {
    expect(unreadPollInterval, const Duration(seconds: 120));
  });
}
