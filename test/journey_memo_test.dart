import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/journey/data/journey_repository.dart';

void main() {
  final t0 = DateTime(2026, 12, 29, 10);

  test('a journey under 60 seconds old is reused for the same member and language', () {
    final memo = JourneyMemo<String>()..set('7:ur', 'j', now: t0);
    expect(memo.freshFor('7:ur', now: t0.add(const Duration(seconds: 59))), 'j');
    expect(memo.freshFor('7:ur', now: t0.add(const Duration(seconds: 61))), isNull);
  });

  test('never reused for another member or another language', () {
    final memo = JourneyMemo<String>()..set('7:ur', 'j', now: t0);
    expect(memo.freshFor('8:ur', now: t0), isNull);
    expect(memo.freshFor('7:en', now: t0), isNull);
    expect(memo.freshFor('null:ur', now: t0), isNull);
  });

  test('cleared when a task is done or the member pulls to refresh', () {
    final memo = JourneyMemo<String>()..set('7:ur', 'j', now: t0);
    memo.clear();
    expect(memo.freshFor('7:ur', now: t0), isNull);
  });
}
