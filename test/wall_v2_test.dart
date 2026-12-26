import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/wall/data/wall_repository.dart';
import 'package:sallaamti_app/features/wall/presentation/wall_text.dart';

WallItem _item({String type = 'post', String? kind, Map<String, int> counts = const {}, String? mine}) => WallItem.fromJson({
      'type': type,
      'kind': kind,
      'id': 7,
      'body': 'Hello',
      'tags': <String>[],
      'reaction_counts': counts,
      'my_reaction': mine,
      'comments_count': 0,
      'created_at': '2026-12-26T10:00:00Z',
    });

void main() {
  group('wallTextSegments', () {
    test('splits text, links and tags', () {
      final segments = wallTextSegments('Read https://sallaamti.com/blog/x. Join #Ramadan now');
      expect(segments, const [
        WallTextSegment(WallTextKind.text, 'Read '),
        WallTextSegment(WallTextKind.url, 'https://sallaamti.com/blog/x'),
        WallTextSegment(WallTextKind.text, '. Join '),
        WallTextSegment(WallTextKind.tag, '#Ramadan'),
        WallTextSegment(WallTextKind.text, ' now'),
      ]);
    });

    test('finds Urdu hashtags and www links', () {
      final segments = wallTextSegments('دعا #رمضان www.example.com');
      expect(segments.where((s) => s.kind == WallTextKind.tag).single.text, '#رمضان');
      expect(segments.where((s) => s.kind == WallTextKind.url).single.text, 'www.example.com');
    });

    test('plain text stays one piece', () {
      expect(wallTextSegments('Just words'), const [WallTextSegment(WallTextKind.text, 'Just words')]);
    });
  });

  test('wallShortLink shortens long links', () {
    expect(wallShortLink('https://www.sallaamti.com/'), 'sallaamti.com');
    expect(wallShortLink('https://www.youtube.com/watch?v=abcdefghijklmnop').length, 28);
    expect(wallLinkUri('www.x.com').toString(), 'https://www.x.com');
  });

  group('toggledReaction (optimistic)', () {
    test('adds my reaction', () {
      final next = _item(counts: {'like': 2}).toggledReaction('like');
      expect(next.myReaction, 'like');
      expect(next.reactionCounts['like'], 3);
    });

    test('same reaction again takes it back', () {
      final next = _item(counts: {'like': 1}, mine: 'like').toggledReaction('like');
      expect(next.myReaction, isNull);
      expect(next.reactionCounts.containsKey('like'), isFalse);
      expect(next.reactionTotal, 0);
    });

    test('another reaction moves mine', () {
      final next = _item(counts: {'like': 2, 'love': 1}, mine: 'like').toggledReaction('love');
      expect(next.myReaction, 'love');
      expect(next.reactionCounts, {'like': 1, 'love': 2});
    });
  });

  test('default reaction: Ameen on a dua request, Like elsewhere', () {
    expect(_item(type: 'dua', kind: 'dua').defaultReaction, 'ameen');
    expect(_item(type: 'dua', kind: 'general').defaultReaction, 'like');
    expect(_item().defaultReaction, 'like');
  });

  test('topReactions: most used first, at most three', () {
    final item = _item(counts: {'like': 1, 'love': 5, 'ameen': 3, 'mashaallah': 2});
    expect(item.topReactions, ['love', 'ameen', 'mashaallah']);
  });

  test('comment edit flags parse, and default to false on older servers', () {
    final edited = WallComment.fromJson({'id': 1, 'body': 'x', 'created_at': '2026-12-26T10:00:00Z', 'is_edited': true, 'can_edit': true});
    expect(edited.isEdited, isTrue);
    expect(edited.canEdit, isTrue);
    final old = WallComment.fromJson({'id': 2, 'body': 'y', 'created_at': '2026-12-26T10:00:00Z'});
    expect(old.isEdited, isFalse);
    expect(old.canEdit, isFalse);
  });
}
