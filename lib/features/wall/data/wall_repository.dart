import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/state/auth_controller.dart';

// Same fixed set as the backend's Reaction::TYPES. Like first: one tap on
// the reaction button is Like, holding it opens the rest (levels plan).
const wallReactionTypes = {
  'like': ('👍', 'Like'),
  'love': ('❤️', 'Love'),
  'ameen': ('🤲', 'Ameen'),
  'jazakallah': ('🌟', 'JazakAllah'),
  'mashaallah': ('✨', 'MashaAllah'),
};

class WallAuthor {
  // A member's id (their public profile); null for staff Community Posts.
  final int? id;
  final String name;
  final String? avatar;
  // Shown on the picture; null for staff posts or when the member hides it.
  final int? level;
  WallAuthor({this.id, required this.name, this.avatar, this.level});

  factory WallAuthor.fromJson(Map<String, dynamic> json) => WallAuthor(
        id: _asInt(json['id']),
        name: json['name'] as String,
        avatar: json['avatar'] as String?,
        level: _asInt(json['level']),
      );
}

class WallMediaItem {
  final String type; // 'image' | 'video'
  final String url;
  WallMediaItem({required this.type, required this.url});

  bool get isVideo => type == 'video';

  factory WallMediaItem.fromJson(Map<String, dynamic> json) => WallMediaItem(
        type: json['type'] as String? ?? 'image',
        url: json['url'] as String? ?? '',
      );
}

class PollOption {
  final int index;
  final String label;
  final int votes;
  final int percentage;
  PollOption({required this.index, required this.label, required this.votes, required this.percentage});

  factory PollOption.fromJson(Map<String, dynamic> json) => PollOption(
        index: _asInt(json['index']) ?? 0,
        label: json['label'] as String? ?? '',
        votes: _asInt(json['votes']) ?? 0,
        percentage: _asInt(json['percentage']) ?? 0,
      );
}

class WallItem {
  final String type; // 'dua' | 'post'
  // For a member post ('dua' type): general | dua | milestone (levels plan).
  final String? kind;
  final int id;
  final WallAuthor? author;
  final bool isAnonymous;
  final String? title;
  final String body;
  final String? photoUrl;
  final String? videoUrl;
  final List<WallMediaItem> media;
  final List<String> tags;
  final DateTime? eventAt;
  final bool isPinned;
  final Map<String, int> reactionCounts;
  final String? myReaction;
  final int commentsCount;
  // Owner (29 Nov 2026): newest two comments shown under the post, and how
  // many members have seen it.
  final List<WallComment> latestComments;
  final int viewsCount;
  final bool isSaved;
  final DateTime createdAt;
  final String? shareUrl;
  // Only non-null for a 'post' created as a poll — a 'dua' never is.
  final List<PollOption>? pollResults;
  final int? myPollVote;

  bool get isPoll => pollResults != null;

  // One kind of member post since 27 Dec 2026: one tap is always Like
  // (Ameen, MashaAllah… stay in the long-press list).
  String get defaultReaction => 'like';

  int get reactionTotal => reactionCounts.values.fold(0, (a, b) => a + b);

  // The reactions people used, most first (at most three, for the summary).
  List<String> get topReactions => (wallReactionTypes.keys.where((k) => (reactionCounts[k] ?? 0) > 0).toList()
        ..sort((a, b) => (reactionCounts[b] ?? 0).compareTo(reactionCounts[a] ?? 0)))
      .take(3)
      .toList();

  // What the server will do with a tap on [reaction], shown before it
  // answers: the same reaction again takes it back, another one moves my
  // reaction over (same rules as the API's react()).
  WallItem toggledReaction(String reaction) {
    final counts = Map<String, int>.from(reactionCounts);
    void bump(String key, int by) {
      final value = (counts[key] ?? 0) + by;
      if (value <= 0) {
        counts.remove(key);
      } else {
        counts[key] = value;
      }
    }

    final mine = myReaction;
    if (mine != null) bump(mine, -1);
    if (mine == reaction) return copyWith(reactionCounts: counts, clearMyReaction: true);
    bump(reaction, 1);
    return copyWith(reactionCounts: counts, myReaction: reaction);
  }

  WallItem({
    required this.type,
    this.kind,
    required this.id,
    this.author,
    required this.isAnonymous,
    this.title,
    required this.body,
    this.photoUrl,
    this.videoUrl,
    this.media = const [],
    required this.tags,
    this.eventAt,
    required this.isPinned,
    required this.reactionCounts,
    this.myReaction,
    required this.commentsCount,
    this.latestComments = const [],
    this.viewsCount = 0,
    required this.isSaved,
    required this.createdAt,
    this.shareUrl,
    this.pollResults,
    this.myPollVote,
    this.isMine = false,
  });

  // C4 (30 Dec 2026): Report shows only on other people's posts. Older
  // servers leave it out (false): the server still refuses a report on
  // your own post with a clear message.
  final bool isMine;

  WallItem copyWith({
    Map<String, int>? reactionCounts,
    String? myReaction,
    bool clearMyReaction = false,
    bool? isSaved,
    List<PollOption>? pollResults,
    int? myPollVote,
    int? commentsCount,
    List<WallComment>? latestComments,
  }) =>
      WallItem(
        type: type,
        kind: kind,
        id: id,
        author: author,
        isAnonymous: isAnonymous,
        title: title,
        body: body,
        photoUrl: photoUrl,
        videoUrl: videoUrl,
        media: media,
        tags: tags,
        eventAt: eventAt,
        isPinned: isPinned,
        reactionCounts: reactionCounts ?? this.reactionCounts,
        myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
        commentsCount: commentsCount ?? this.commentsCount,
        latestComments: latestComments ?? this.latestComments,
        viewsCount: viewsCount,
        isSaved: isSaved ?? this.isSaved,
        createdAt: createdAt,
        shareUrl: shareUrl,
        pollResults: pollResults ?? this.pollResults,
        myPollVote: myPollVote ?? this.myPollVote,
        isMine: isMine,
      );

  factory WallItem.fromJson(Map<String, dynamic> json) => WallItem(
        type: json['type'] as String,
        kind: json['kind'] as String?,
        id: _asInt(json['id']) ?? 0,
        author: json['author'] != null ? WallAuthor.fromJson(Map<String, dynamic>.from(json['author'] as Map)) : null,
        isAnonymous: json['is_anonymous'] as bool? ?? false,
        title: json['title'] as String?,
        body: json['body'] as String? ?? '',
        photoUrl: json['photo_url'] as String?,
        videoUrl: json['video_url'] as String?,
        media: _asList(json['media']).map((e) => WallMediaItem.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        tags: _asList(json['tags']).map((e) => e.toString()).toList(),
        eventAt: json['event_at'] != null ? DateTime.tryParse(json['event_at'].toString()) : null,
        isPinned: json['is_pinned'] as bool? ?? false,
        reactionCounts: Map<String, int>.from((json['reaction_counts'] as Map?)?.map((k, v) => MapEntry(k.toString(), _asInt(v) ?? 0)) ?? {}),
        myReaction: json['my_reaction'] as String?,
        commentsCount: _asInt(json['comments_count']) ?? 0,
        latestComments: _asList(json['latest_comments']).map((e) => WallComment.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        viewsCount: _asInt(json['views_count']) ?? 0,
        isSaved: json['is_saved'] as bool? ?? false,
        createdAt: DateTime.parse(json['created_at'] as String),
        shareUrl: json['share_url'] as String?,
        pollResults: json['poll_results'] != null
            ? _asList(json['poll_results']).map((e) => PollOption.fromJson(Map<String, dynamic>.from(e as Map))).toList()
            : null,
        myPollVote: _asInt(json['my_poll_vote']),
        isMine: json['is_mine'] as bool? ?? false,
      );
}

class WallComment {
  final int id;
  final WallAuthor? author;
  final String body;
  final int? parentId;
  final DateTime createdAt;
  final List<WallComment> replies;
  // Wall v2 (26 Dec 2026): the writer may fix their own comment; an
  // edited one shows "(edited)". Older servers leave both out (false).
  final bool isEdited;
  final bool canEdit;

  WallComment({
    required this.id,
    this.author,
    required this.body,
    this.parentId,
    required this.createdAt,
    required this.replies,
    this.isEdited = false,
    this.canEdit = false,
  });

  WallComment copyWith({String? body, bool? isEdited, List<WallComment>? replies}) => WallComment(
        id: id,
        author: author,
        body: body ?? this.body,
        parentId: parentId,
        createdAt: createdAt,
        replies: replies ?? this.replies,
        isEdited: isEdited ?? this.isEdited,
        canEdit: canEdit,
      );

  factory WallComment.fromJson(Map<String, dynamic> json) => WallComment(
        id: _asInt(json['id']) ?? 0,
        author: json['author'] != null ? WallAuthor.fromJson(Map<String, dynamic>.from(json['author'] as Map)) : null,
        body: json['body'] as String? ?? '',
        parentId: _asInt(json['parent_id']),
        createdAt: DateTime.parse(json['created_at'] as String),
        replies: _asList(json['replies']).map((e) => WallComment.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        isEdited: json['is_edited'] == true,
        canEdit: json['can_edit'] == true,
      );
}

class WallFeedPage {
  final List<WallItem> items;
  final bool hasMore;
  final List<String> tags;
  WallFeedPage({required this.items, required this.hasMore, required this.tags});
}

List<dynamic> _asList(dynamic value) {
  if (value is List) return value;
  if (value is Map) return value.values.toList();
  return [];
}

int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

class WallRepository {
  final ApiClient _client;
  WallRepository(this._client);

  Future<WallFeedPage> feed({String? tag, int page = 1}) async {
    final data = await _client.get('/wall', query: {
      if (tag != null && tag.isNotEmpty) 'tag': tag,
      'page': page,
    });
    return WallFeedPage(
      items: (data['items'] as List).map((e) => WallItem.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      hasMore: data['has_more'] as bool? ?? false,
      tags: _asList(data['tags']).map((e) => e.toString()).toList(),
    );
  }

  Future<WallFeedPage> saved({int page = 1}) async {
    final data = await _client.get('/wall/saved', query: {'page': page});
    return WallFeedPage(
      items: (data['items'] as List).map((e) => WallItem.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      hasMore: data['has_more'] as bool? ?? false,
      tags: const [],
    );
  }

  // Returns 'approved' (Level 3+ post straight away) or 'pending' (reviewed first).
  // clientRef: the same value for every retry of one post, so a try that
  // reached the server but timed out on the way back is not posted twice.
  Future<String> submitDua({required String body, bool isAnonymous = false, List<File> images = const [], String? clientRef}) async {
    final data = await _client.postMultipart('/wall/dua', fields: {
      'body': body,
      'client_ref': clientRef,
      'kind': 'general', // one kind of member post (27 Dec 2026)
      'is_anonymous': isAnonymous,
    }, files: {
      if (images.isNotEmpty) 'images[]': images,
    });
    return data['status']?.toString() ?? 'pending';
  }

  Future<WallItem> react(String type, int id, String reactionType) async {
    final data = await _client.post('/wall/$type/$id/react', data: {'type': reactionType});
    return WallItem.fromJson(data);
  }

  // Returns just the (index, pollResults, myPollVote) triple, not a whole
  // WallItem — the caller already has everything else and only needs to
  // patch these two fields in place, same reasoning as react()/toggleSave()
  // returning the minimum needed.
  Future<(List<PollOption>, int)> vote(String type, int id, int optionIndex) async {
    final data = await _client.post('/wall/$type/$id/vote', data: {'option_index': optionIndex});
    return (
      (data['poll_results'] as List).map((e) => PollOption.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      data['my_poll_vote'] as int,
    );
  }

  Future<bool> toggleSave(String type, int id) async {
    final data = await _client.post('/wall/$type/$id/save');
    return data['is_saved'] as bool;
  }

  // One post or dua (GET /wall/{type}/{id}), for a notification that
  // opens exactly that item.
  Future<WallItem> item(String type, int id) async {
    final data = await _client.get('/wall/$type/$id');
    return WallItem.fromJson(Map<String, dynamic>.from(data['item'] as Map));
  }

  Future<List<WallComment>> comments(String type, int id) async {
    final data = await _client.get('/wall/$type/$id/comments');
    return (data['comments'] as List).map((e) => WallComment.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<WallComment> postComment(String type, int id, {required String body, int? parentId}) async {
    final data = await _client.post('/wall/$type/$id/comments', data: {'body': body, 'parent_id': parentId});
    return WallComment.fromJson(Map<String, dynamic>.from(data['comment'] as Map));
  }

  // Only the comment's writer; anyone else gets a 403.
  Future<WallComment> updateComment(int commentId, String body) async {
    final data = await _client.patch('/wall/comments/$commentId', data: {'body': body});
    return WallComment.fromJson(Map<String, dynamic>.from(data['comment'] as Map));
  }

  Future<void> deleteComment(int commentId) async {
    await _client.delete('/wall/comments/$commentId');
  }

  // C4 (30 Dec 2026): report a post / dua (type 'dua' | 'post') or a
  // comment (type 'comment'). Returns the server's thank-you line.
  Future<List<(String, String)>> reportReasons() async {
    final data = await _client.get('/wall/report-reasons');
    return _asList(data['reasons'])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .map((m) => (m['value'].toString(), m['label'].toString()))
        .toList();
  }

  Future<String> report(String type, int id, {required String reason, String? note}) async {
    final path = type == 'comment' ? '/wall/comments/$id/report' : '/wall/$type/$id/report';
    final data = await _client.post(path, data: {'reason': reason, if (note != null && note.trim().isNotEmpty) 'note': note.trim()});
    return data['message']?.toString() ?? '';
  }
}

final wallRepositoryProvider = Provider((ref) => WallRepository(ref.watch(apiClientProvider)));
