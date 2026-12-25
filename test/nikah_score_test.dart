import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/nikah/domain/nikah_card.dart';

void main() {
  test('card reads the Sallaamti Score fields and stays fine without them', () {
    final c = NikahCard.fromJson({
      'id': 5, 'age': 27, 'marital_status': 'single', 'city': 'Lahore',
      'sallaamti_score': 61.4,
      'quran_courses_done': ['Tawheed'],
      'quran_courses_progress': [{'title': 'Etiquette', 'percent': '75'}],
    });
    expect(c.sallaamtiScore, 61.4);
    expect(c.quranCoursesDone, ['Tawheed']);
    expect(c.quranCoursesProgress.first.percent, 75);

    final old = NikahCard.fromJson({'id': 6, 'age': 30, 'marital_status': 'single', 'city': 'Multan'});
    expect(old.quranCoursesDone, isEmpty);
    expect(old.sallaamtiScore, isNull);
  });

  test('score guide parses and is null when missing', () {
    expect(NikahScoreGuide.tryParse(null), isNull);
    final g = NikahScoreGuide.tryParse({
      'score': 18.2, 'max': 50, 'match_note': 'x',
      'parts': [{'key': 'quran', 'label': 'Quran courses', 'points': 4, 'max': 20}],
      'next_courses': [{'id': 3, 'title': 'Tawheed', 'slug': 't', 'percent': 0, 'points': 4}],
      'tips': ['a'],
    })!;
    expect(g.score, 18.2);
    expect(g.nextCourses.first.id, 3);
    expect(g.parts.first.max, 20);
  });
}
