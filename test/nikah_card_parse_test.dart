import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/nikah/domain/nikah_card.dart';

void main() {
  test('NikahCard accepts integers sent as strings (production PDO)', () {
    final card = NikahCard.fromJson({
      'id': '12',
      'age': '27',
      'city': 'Lahore',
      'marital_status': 'never_married',
      'match_percentage': '40',
      'view_count': '3',
      'children_count': '2',
      'trust_badges': {'payment': true, 'cnic': 1, 'guardian': null},
    });
    expect(card.id, 12);
    expect(card.age, 27);
    expect(card.viewCount, 3);
    expect(card.childrenCount, 2);
    expect(card.trustBadges, {'payment': true, 'cnic': true, 'guardian': false});
  });
}
