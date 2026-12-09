import 'package:flutter/material.dart';
import '../../journey/presentation/level_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/html_text.dart';
import '../../../shared/widgets/selectable_linkified_text.dart';
import '../data/wall_repository.dart';
import 'wall_comments_screen.dart';
import 'wall_media_download.dart';
import 'wall_media_carousel.dart';
import 'wall_media_viewer_screen.dart';

String _timeAgo(AppLocalizations l10n, DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return l10n.justNowLabel;
  if (diff.inMinutes < 60) return l10n.minutesAgoLabel(diff.inMinutes);
  if (diff.inHours < 24) return l10n.hoursAgoLabel(diff.inHours);
  if (diff.inDays < 7) return l10n.daysAgoLabel(diff.inDays);
  final months = [
    l10n.monthAbbrevJan, l10n.monthAbbrevFeb, l10n.monthAbbrevMar, l10n.monthAbbrevApr,
    l10n.monthAbbrevMay, l10n.monthAbbrevJun, l10n.monthAbbrevJul, l10n.monthAbbrevAug,
    l10n.monthAbbrevSep, l10n.monthAbbrevOct, l10n.monthAbbrevNov, l10n.monthAbbrevDec,
  ];
  return '${date.day} ${months[date.month - 1]}';
}

// Shared feed-card widget — used by both the main wall feed and the
// Saved screen, since a saved item needs the exact same reactions/
// comments/save affordances as it did on the feed.
class WallItemCard extends ConsumerStatefulWidget {
  final WallItem item;
  final ValueChanged<WallItem>? onChanged;
  const WallItemCard({super.key, required this.item, this.onChanged});

  @override
  ConsumerState<WallItemCard> createState() => _WallItemCardState();
}

class _WallItemCardState extends ConsumerState<WallItemCard> {
  late WallItem _item = widget.item;
  bool _reacting = false;
  bool _saving = false;
  bool _voting = false;

  @override
  void didUpdateWidget(covariant WallItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id || oldWidget.item.type != widget.item.type) {
      _item = widget.item;
    }
  }

  Future<void> _react(String type) async {
    if (_reacting) return;
    setState(() => _reacting = true);
    try {
      final updated = await ref.read(wallRepositoryProvider).react(_item.type, _item.id, type);
      setState(() => _item = updated);
      widget.onChanged?.call(updated);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.wallReactError)));
    } finally {
      if (mounted) setState(() => _reacting = false);
    }
  }

  Future<void> _toggleSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final isSaved = await ref.read(wallRepositoryProvider).toggleSave(_item.type, _item.id);
      final updated = _item.copyWith(isSaved: isSaved);
      setState(() => _item = updated);
      widget.onChanged?.call(updated);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.wallSaveError)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _vote(int optionIndex) async {
    if (_voting) return;
    setState(() => _voting = true);
    try {
      final (results, myVote) = await ref.read(wallRepositoryProvider).vote(_item.type, _item.id, optionIndex);
      final updated = _item.copyWith(pollResults: results, myPollVote: myVote);
      setState(() => _item = updated);
      widget.onChanged?.call(updated);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.wallVoteError)));
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  // Everything a Community Post shows: the carousel, or the single
  // photo / video fields older posts use.
  List<WallMediaItem> get _downloadableMedia {
    if (_item.media.isNotEmpty) return _item.media;
    return [
      if (_item.photoUrl != null) WallMediaItem(type: 'image', url: _item.photoUrl!),
      if (_item.videoUrl != null) WallMediaItem(type: 'video', url: _item.videoUrl!),
    ];
  }

  // Hold the reaction button: all five reactions (levels plan).
  Future<void> _pickReaction() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final e in wallReactionTypes.entries)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(c).pop(e.key),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(e.value.$1, style: const TextStyle(fontSize: 30)),
                      const SizedBox(height: 4),
                      Text(e.value.$2, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) _react(picked);
  }

  // A dua request asks for Ameen, so one tap there says Ameen.
  String get _defaultReaction => _item.isDuaRequest ? 'ameen' : 'like';

  void _openProfile() {
    final id = _item.author?.id;
    if (id != null) context.push('/members/$id');
  }

  void _openComments() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => WallCommentsScreen(item: _item)));
  }

  void _share() {
    final url = _item.shareUrl;
    if (url == null) return;
    final l10n = AppLocalizations.of(context)!;
    final caption = _item.isDuaRequest ? l10n.wallDuaShareCaption : (_item.title ?? stripHtmlToText(_item.body));
    SharePlus.instance.share(ShareParams(text: '$caption\n\n$url'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // A dua request keeps its own look; a General post looks like a post.
    final isDua = _item.isDuaRequest;
    final isMilestone = _item.kind == 'milestone';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDua ? const Color(0xFFF4F0FB) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: isDua ? Border.all(color: const Color(0xFFDCD0F0)) : null,
        boxShadow: isDua
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_item.isPinned)
            Container(
              width: double.infinity,
              color: const Color(0xFFB8962E),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(l10n.pinnedLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
            ),
          if (_item.media.length > 1)
            WallMediaCarousel(media: _item.media, allowDownload: _item.type == 'post')
          else if (_item.photoUrl != null)
            // Full photo, not cropped — a fixed AspectRatio + BoxFit.cover
            // here forced every photo into a 16:10 box, chopping off most of
            // a portrait phone photo (the common case) to fill it. fitWidth
            // instead scales to the card's width and lets height follow the
            // photo's own real proportions.
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => WallMediaViewerScreen(media: [WallMediaItem(type: 'image', url: _item.photoUrl!)], allowDownload: _item.type == 'post'),
              )),
              child: Image.network(
                _item.photoUrl!,
                width: double.infinity,
                fit: BoxFit.fitWidth,
                errorBuilder: (context, error, stack) => AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Container(color: Colors.grey.shade100),
                ),
              ),
            )
          else if (!isDua && _item.videoUrl != null)
            WallMediaCarousel(media: [WallMediaItem(type: 'video', url: _item.videoUrl!)], allowDownload: _item.type == 'post'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _openProfile,
                      child: LevelAvatar.member(
                      url: _item.author?.avatar,
                      level: _item.author?.level,
                      radius: 16,
                      backgroundColor: isDua ? const Color(0xFF6D4AAE).withValues(alpha: 0.15) : Colors.teal.withValues(alpha: 0.1),
                      fallback: Text(isDua ? '🤲' : (_item.author?.name.characters.first ?? '?'), style: const TextStyle(fontSize: 13)),
                    ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: _openProfile,
                            child: Text(
                              _item.author?.name ?? l10n.communityMemberFallback,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                          Text(
                            _timeAgo(l10n, _item.createdAt.toLocal()),
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                    if (isDua) const Text('🤲', style: TextStyle(fontSize: 20)),
                    if (isMilestone) const Text('🏅', style: TextStyle(fontSize: 20)),
                  ],
                ),
                const SizedBox(height: 12),
                if (!isDua && (_item.title ?? '').isNotEmpty) ...[
                  Text(_item.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 6),
                ],
                SelectableLinkifiedText(
                  // A 'post' item's body can be Trix-authored HTML from the
                  // web admin panel — this is a compact feed card, not a
                  // detail view, so a flat stripped snippet (matching
                  // learning_widgets.dart's course-card pattern) is right
                  // here, not full HtmlText block rendering. Selectable (so
                  // a member can copy a verse reference, a phone number,
                  // etc.) and auto-linkifies a bare URL the member typed.
                  stripHtmlToText(_item.body),
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    fontStyle: isDua ? FontStyle.italic : FontStyle.normal,
                    color: Colors.black87,
                  ),
                ),
                if (_item.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _item.tags
                        .map((t) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                              child: Text(t, style: const TextStyle(fontSize: 11, color: Colors.teal, fontWeight: FontWeight.w600)),
                            ))
                        .toList(),
                  ),
                ],
                if (_item.isPoll) ...[
                  const SizedBox(height: 12),
                  _PollWidget(
                    options: _item.pollResults!,
                    myVote: _item.myPollVote,
                    busy: _voting,
                    onVote: _vote,
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    // One tap: Ameen on a dua request, Like on anything else (or
                    // take back my reaction); hold: all five (owner, 7 Dec 2026).
                    Tooltip(
                      message: l10n.wallReactHoldHint,
                      child: _ReactionChip(
                        emoji: wallReactionTypes[_item.myReaction]?.$1 ?? wallReactionTypes[_defaultReaction]!.$1,
                        label: _item.myReaction == null ? (_defaultReaction == 'ameen' ? l10n.wallReactAmeen : l10n.wallReactLike) : null,
                        count: _item.reactionCounts.values.fold(0, (a, b) => a + b),
                        active: _item.myReaction != null,
                        onTap: _reacting ? null : () => _react(_item.myReaction ?? _defaultReaction),
                        onLongPress: _reacting ? null : _pickReaction,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // The reactions people used, most first.
                    Text(
                      (wallReactionTypes.keys.where((k) => (_item.reactionCounts[k] ?? 0) > 0).toList()
                            ..sort((a, b) => (_item.reactionCounts[b] ?? 0).compareTo(_item.reactionCounts[a] ?? 0)))
                          .take(3)
                          .map((k) => wallReactionTypes[k]!.$1)
                          .join(),
                      style: const TextStyle(fontSize: 13),
                    ),
                    const Spacer(),
                    if (_item.viewsCount > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          children: [
                            Icon(Icons.visibility_outlined, size: 17, color: Colors.grey.shade600),
                            const SizedBox(width: 3),
                            Text(_compactCount(_item.viewsCount), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                          ],
                        ),
                      ),
                    InkWell(
                      onTap: _openComments,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Row(
                          children: [
                            Icon(Icons.mode_comment_outlined, size: 18, color: Colors.grey.shade600),
                            if (_item.commentsCount > 0) ...[
                              const SizedBox(width: 4),
                              Text('${_item.commentsCount}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                            ],
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _saving ? null : _toggleSave,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          _item.isSaved ? Icons.bookmark : Icons.bookmark_border,
                          size: 18,
                          color: _item.isSaved ? const Color(0xFFB8962E) : Colors.grey.shade600,
                        ),
                      ),
                    ),
                    if (_item.type == 'post' && _downloadableMedia.isNotEmpty)
                      InkWell(
                        onTap: () => downloadWallMedia(context, _downloadableMedia),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.download_rounded, size: 19, color: Colors.grey.shade600),
                        ),
                      ),
                    if (_item.shareUrl != null)
                      InkWell(
                        onTap: _share,
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.share_outlined, size: 18, color: Colors.grey.shade600),
                        ),
                      ),
                  ],
                ),
                // Newest comments right under the post (they used to be
                // reachable only through the comment icon).
                if (_item.latestComments.isNotEmpty) ...[
                  const Divider(height: 16),
                  for (final c in _item.latestComments)
                    InkWell(
                      onTap: _openComments,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: '${c.author?.name ?? AppLocalizations.of(context)!.wallCommentAnonymousName}  ',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: c.body),
                          ]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  if (_item.commentsCount > _item.latestComments.length)
                    InkWell(
                      onTap: _openComments,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          AppLocalizations.of(context)!.wallViewAllComments(_item.commentsCount),
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Facebook/Instagram-style poll — before a vote, plain tappable option
// rows; after voting (or if already voted on a previous visit), every
// option shows its live fill bar + percentage, and tapping a different
// option changes the vote rather than being locked out.
class _PollWidget extends StatelessWidget {
  final List<PollOption> options;
  final int? myVote;
  final bool busy;
  final ValueChanged<int> onVote;
  const _PollWidget({required this.options, required this.myVote, required this.busy, required this.onVote});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasVoted = myVote != null;
    final total = options.fold<int>(0, (sum, o) => sum + o.votes);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final option in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: busy ? null : () => onVote(option.index),
              borderRadius: BorderRadius.circular(10),
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: myVote == option.index ? const Color(0xFF0D6B6B) : Colors.grey.shade300),
                      ),
                    ),
                    if (hasVoted)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 38,
                        width: constraints.maxWidth * (option.percentage / 100),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D6B6B).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Expanded(child: Text(option.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                            if (hasVoted)
                              Text('${option.percentage}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade700)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Text(
          l10n.voteCountLabel(total),
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
      ],
    );
  }
}

class _ReactionChip extends StatelessWidget {
  final String emoji;
  final String? label;
  final int count;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const _ReactionChip({required this.emoji, this.label, required this.count, required this.active, required this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0D6B6B).withValues(alpha: 0.12) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: active ? Border.all(color: const Color(0xFF0D6B6B)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(label!, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey.shade700)),
            ],
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text('$count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? const Color(0xFF0D6B6B) : Colors.grey.shade700)),
            ],
          ],
        ),
      ),
    );
  }
}

// 950 -> "950", 1200 -> "1.2K", 3400000 -> "3.4M".
String _compactCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
  return '$n';
}
