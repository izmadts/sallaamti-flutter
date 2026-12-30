import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/html_text.dart';
import '../../journey/presentation/level_avatar.dart';
import '../data/wall_repository.dart';
import 'wall_comments_thread.dart';
import 'wall_media_carousel.dart';
import 'wall_media_download.dart';
import 'wall_report_sheet.dart';
import 'wall_text.dart';

// One Wall post or dua, the way the website's Wall v2 shows it (26 Dec
// 2026): header with level and badges, six lines of text then "Read more",
// full-width media, a reaction summary, an action bar, and the newest two
// comments. Used by the feed, the Saved screen and the post's own page.
class WallItemCard extends ConsumerStatefulWidget {
  final WallItem item;
  final ValueChanged<WallItem>? onChanged;
  // A #tag in the text or a tag chip: show that tag's feed.
  final ValueChanged<String>? onTagTap;
  // The post's own page: the whole text, no comment preview (the thread is
  // right below), and the comment button calls [onCommentTap].
  final bool fullView;
  final VoidCallback? onCommentTap;

  const WallItemCard({
    super.key,
    required this.item,
    this.onChanged,
    this.onTagTap,
    this.fullView = false,
    this.onCommentTap,
  });

  @override
  ConsumerState<WallItemCard> createState() => _WallItemCardState();
}

class _WallItemCardState extends ConsumerState<WallItemCard> with SingleTickerProviderStateMixin {
  late WallItem _item = widget.item;
  bool _reacting = false;
  bool _saving = false;
  bool _voting = false;
  final _reactKey = GlobalKey();
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  String _burstEmoji = '';

  @override
  void didUpdateWidget(covariant WallItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.item, widget.item)) _item = widget.item;
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _publish(WallItem updated) {
    setState(() => _item = updated);
    widget.onChanged?.call(updated);
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Shown at once; the server's answer replaces it, a failure puts it back.
  Future<void> _react(String type) async {
    if (_reacting) return;
    final before = _item;
    _reacting = true;
    _publish(_item.toggledReaction(type));
    try {
      final updated = await ref.read(wallRepositoryProvider).react(before.type, before.id, type);
      if (mounted) _publish(updated);
    } catch (_) {
      if (mounted) {
        _publish(before);
        _snack(AppLocalizations.of(context)!.wallReactError);
      }
    } finally {
      _reacting = false;
    }
  }

  // Double-tap: the default reaction with a pop, only when I haven't
  // reacted yet (a second double-tap must not take it back).
  void _doubleTapReact() {
    _burstEmoji = wallReactionTypes[_item.myReaction ?? _item.defaultReaction]!.$1;
    _burst.forward(from: 0);
    if (_item.myReaction == null) _react(_item.defaultReaction);
  }

  Future<void> _toggleSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final isSaved = await ref.read(wallRepositoryProvider).toggleSave(_item.type, _item.id);
      if (mounted) _publish(_item.copyWith(isSaved: isSaved));
    } catch (_) {
      if (mounted) _snack(AppLocalizations.of(context)!.wallSaveError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _vote(int optionIndex) async {
    if (_voting) return;
    setState(() => _voting = true);
    try {
      final (results, myVote) = await ref.read(wallRepositoryProvider).vote(_item.type, _item.id, optionIndex);
      if (mounted) _publish(_item.copyWith(pollResults: results, myPollVote: myVote));
    } catch (_) {
      if (mounted) _snack(AppLocalizations.of(context)!.wallVoteError);
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  // Everything the post shows: its media list, or the single photo /
  // video fields older posts use.
  List<WallMediaItem> get _media {
    if (_item.media.isNotEmpty) return _item.media;
    return [
      if (_item.photoUrl != null) WallMediaItem(type: 'image', url: _item.photoUrl!),
      if (_item.videoUrl != null) WallMediaItem(type: 'video', url: _item.videoUrl!),
    ];
  }

  // Hold the reaction button: the five reactions in a bar above it.
  Future<void> _pickReaction() async {
    final box = _reactKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final origin = box.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    const barWidth = 300.0;
    final left = origin.dx.clamp(8.0, screen.width - barWidth - 8);
    final top = (origin.dy - 74).clamp(8.0, screen.height - 80);
    final l10n = AppLocalizations.of(context)!;

    final picked = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.cancel,
      barrierColor: Colors.black.withValues(alpha: 0.05),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (c, _, _) => Stack(children: [
        Positioned(
          left: left,
          top: top,
          width: barWidth,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(32),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final e in wallReactionTypes.entries)
                    Tooltip(
                      message: wallReactionName(l10n, e.key),
                      child: InkResponse(
                        onTap: () => Navigator.of(c).pop(e.key),
                        radius: 26,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: e.key == _item.myReaction
                              ? BoxDecoration(color: Colors.teal.withValues(alpha: 0.12), shape: BoxShape.circle)
                              : null,
                          child: Text(e.value.$1, style: const TextStyle(fontSize: 30)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ]),
      transitionBuilder: (c, anim, _, child) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        alignment: Alignment.bottomLeft,
        child: FadeTransition(opacity: anim, child: child),
      ),
    );
    if (picked != null) _react(picked);
  }

  void _openProfile() {
    final id = _item.author?.id;
    if (id != null) context.push('/members/$id');
  }

  // Fresh counts and newest comments after the member comes back.
  Future<void> _refresh() async {
    try {
      final fresh = await ref.read(wallRepositoryProvider).item(_item.type, _item.id);
      if (mounted) _publish(fresh);
    } catch (_) {
      // Keep what is shown; the next pull-to-refresh catches up.
    }
  }

  Future<void> _openPost() async {
    if (widget.fullView) return;
    await context.push('/wall/item/${_item.type}/${_item.id}');
    _refresh();
  }

  Future<void> _openComments({bool autofocus = false}) async {
    if (widget.fullView) {
      widget.onCommentTap?.call();
      return;
    }
    await showWallCommentsSheet(context, _item, autofocus: autofocus);
    _refresh();
  }

  String get _shareText {
    final caption = _item.title ?? stripHtmlToText(_item.body);
    final short = caption.length > 160 ? '${caption.substring(0, 157)}…' : caption;
    return '$short\n\n${_item.shareUrl}';
  }

  void _share() {
    if (_item.shareUrl == null) return;
    SharePlus.instance.share(ShareParams(text: _shareText));
  }

  Future<void> _shareWhatsapp() async {
    if (_item.shareUrl == null) return;
    final l10n = AppLocalizations.of(context)!;
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(_shareText)}'), mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) _snack(l10n.wallWhatsappOpenError);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final media = _media;

    // One kind of member post (27 Dec 2026): no separate purple dua card.
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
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
          Padding(padding: const EdgeInsets.fromLTRB(14, 12, 6, 0), child: _header(l10n)),
          Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 0), child: _body(l10n, hasMedia: media.isNotEmpty)),
          if (media.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  WallMediaCarousel(media: media, allowDownload: _item.type == 'post', onDoubleTap: _doubleTapReact),
                  _burstOverlay(),
                ],
              ),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 0), child: _summary(l10n)),
          const Divider(height: 14, indent: 10, endIndent: 10),
          _actions(l10n),
          if (!widget.fullView && _item.latestComments.isNotEmpty) _commentPreview(l10n),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _burstOverlay() => IgnorePointer(
        child: AnimatedBuilder(
          animation: _burst,
          builder: (context, _) {
            if (!_burst.isAnimating) return const SizedBox.shrink();
            final t = _burst.value;
            final scale = t < 0.35 ? Curves.easeOutBack.transform(t / 0.35) * 1.2 : 1.2 - (t - 0.35) * 0.3;
            final opacity = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
            return Opacity(
              opacity: opacity,
              child: Transform.scale(scale: scale, child: Text(_burstEmoji, style: const TextStyle(fontSize: 84))),
            );
          },
        ),
      );

  Widget _header(AppLocalizations l10n) {
    final isTeam = _item.type == 'post';
    final level = _item.author?.level;
    return Row(
      children: [
        GestureDetector(
          onTap: _openProfile,
          child: LevelAvatar.member(
            url: _item.author?.avatar,
            level: level,
            radius: 19,
            backgroundColor: Colors.teal.withValues(alpha: 0.1),
            fallback: Text(
              _item.isAnonymous ? '👤' : (_item.author?.name.characters.first ?? (isTeam ? 'س' : '?')),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  GestureDetector(
                    onTap: _openProfile,
                    child: Text(_item.author?.name ?? l10n.communityMemberFallback, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ),
                  if (isTeam) _Badge(label: l10n.wallTeamBadge, icon: Icons.verified, color: const Color(0xFF0D6B6B)),
                  if (level != null && level > 0) _Badge(label: l10n.wallLevelChip(level), color: const Color(0xFFB8962E)),
                  if (_item.isAnonymous)
                    Tooltip(message: l10n.wallAnonymousDuaHint, child: Icon(Icons.visibility_off_outlined, size: 15, color: Colors.grey.shade600)),
                ],
              ),
              GestureDetector(
                onTap: _openPost,
                child: Text(wallTimeAgo(l10n, _item.createdAt.toLocal()), style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
              ),
            ],
          ),
        ),
        if (_item.kind == 'milestone') const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('🏅', style: TextStyle(fontSize: 20))),
        if (_item.type == 'post' && _media.isNotEmpty)
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => downloadWallMedia(context, _media),
            icon: Icon(Icons.download_rounded, size: 21, color: Colors.grey.shade600),
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: l10n.savedLabel,
          onPressed: _saving ? null : _toggleSave,
          icon: Icon(
            _item.isSaved ? Icons.bookmark : Icons.bookmark_border,
            size: 21,
            color: _item.isSaved ? const Color(0xFFB8962E) : Colors.grey.shade600,
          ),
        ),
        // C4 (30 Dec 2026): Report, only on other people's posts.
        if (!_item.isMine)
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            icon: Icon(Icons.more_vert, size: 21, color: Colors.grey.shade600),
            onSelected: (_) => showWallReportSheet(context, type: _item.type, id: _item.id),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'report',
                child: Row(children: [
                  Icon(Icons.flag_outlined, size: 20, color: Colors.red.shade600),
                  const SizedBox(width: 10),
                  Text(l10n.wallReportAction),
                ]),
              ),
            ],
          ),
      ],
    );
  }

  Widget _body(AppLocalizations l10n, {required bool hasMedia}) {
    final text = stripHtmlToText(_item.body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((_item.title ?? '').isNotEmpty) ...[
          GestureDetector(
            onTap: _openPost,
            child: Text(_item.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          const SizedBox(height: 6),
        ],
        // A 'post' body can be HTML from the web admin panel: plain text here.
        // With no photo, a double-tap on the text gives the reaction instead.
        // A photo-only post has no text: nothing to show above the photo.
        if (text.trim().isNotEmpty || !hasMedia) Stack(
          clipBehavior: Clip.none,
          children: [
            WallPostText(
              text: text,
              collapsedLines: widget.fullView ? null : 6,
              onTagTap: widget.onTagTap,
              onTap: widget.fullView ? null : _openPost,
              onDoubleTap: hasMedia ? null : _doubleTapReact,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                color: Colors.black87,
              ),
            ),
            if (!hasMedia)
              Positioned.fill(
                // The pop may be taller than one line of text: let it spill.
                child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: 200, maxHeight: 200, child: _burstOverlay()),
              ),
          ],
        ),
        if (_item.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in _item.tags)
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: widget.onTagTap == null ? null : () => widget.onTagTap!(t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                    child: Text('#$t', style: const TextStyle(fontSize: 11.5, color: Colors.teal, fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ],
        if (_item.isPoll) ...[
          const SizedBox(height: 12),
          _PollWidget(options: _item.pollResults!, myVote: _item.myPollVote, busy: _voting, onVote: _vote),
        ],
      ],
    );
  }

  // 🤲👍❤️ 12 ............ 5 comments · 👁 1.2K
  Widget _summary(AppLocalizations l10n) {
    final total = _item.reactionTotal;
    final grey = TextStyle(fontSize: 12.5, color: Colors.grey.shade700);
    return Row(
      children: [
        if (total > 0) ...[
          Text(_item.topReactions.map((k) => wallReactionTypes[k]!.$1).join(), style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 5),
          Text(_compactCount(total), style: grey),
        ],
        const Spacer(),
        if (_item.commentsCount > 0)
          InkWell(
            onTap: widget.fullView ? widget.onCommentTap : _openPost,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(l10n.wallCommentsCountLabel(_item.commentsCount), style: grey),
            ),
          ),
        if (_item.viewsCount > 0) ...[
          const SizedBox(width: 10),
          Icon(Icons.visibility_outlined, size: 15, color: Colors.grey.shade600),
          const SizedBox(width: 3),
          Text(_compactCount(_item.viewsCount), style: grey),
        ],
      ],
    );
  }

  Widget _actions(AppLocalizations l10n) {
    final mine = _item.myReaction;
    final shown = mine ?? _item.defaultReaction;
    const active = Color(0xFF0D6B6B);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          // One tap: Ameen on a dua request, Like on anything else (or take
          // back my reaction); hold: all five.
          Expanded(
            child: Tooltip(
              message: l10n.wallReactHoldHint,
              child: _ActionButton(
                key: _reactKey,
                leading: Text(wallReactionTypes[shown]!.$1, style: const TextStyle(fontSize: 17)),
                label: wallReactionName(l10n, shown),
                color: mine != null ? active : Colors.grey.shade700,
                onTap: () => _react(mine ?? _item.defaultReaction),
                onLongPress: _pickReaction,
              ),
            ),
          ),
          Expanded(
            child: _ActionButton(
              leading: Icon(Icons.mode_comment_outlined, size: 19, color: Colors.grey.shade700),
              label: l10n.wallCommentAction,
              color: Colors.grey.shade700,
              onTap: () => _openComments(autofocus: true),
            ),
          ),
          if (_item.shareUrl != null) ...[
            Expanded(
              child: _ActionButton(
                leading: const Icon(Icons.chat, size: 19, color: Color(0xFF25D366)),
                label: l10n.wallShareWhatsapp,
                color: Colors.grey.shade700,
                onTap: _shareWhatsapp,
              ),
            ),
            Expanded(
              child: _ActionButton(
                leading: Icon(Icons.share_outlined, size: 19, color: Colors.grey.shade700),
                label: l10n.wallShareAction,
                color: Colors.grey.shade700,
                onTap: _share,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _commentPreview(AppLocalizations l10n) {
    final shown = _item.latestComments.take(2).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in shown)
            InkWell(
              onTap: () => _openComments(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LevelAvatar.member(
                      url: c.author?.avatar,
                      level: c.author?.level,
                      radius: 13,
                      backgroundColor: Colors.teal.withValues(alpha: 0.1),
                      fallback: Text(c.author?.name.characters.first ?? '?', style: const TextStyle(fontSize: 10)),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(14)),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${c.author?.name ?? l10n.wallCommentAnonymousName}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: c.body),
                            if (c.isEdited) TextSpan(text: '  ${l10n.wallEditedLabel}', style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5)),
                          ]),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_item.commentsCount > shown.length)
            InkWell(
              onTap: () => _openComments(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  l10n.wallViewAllComments(_item.commentsCount),
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  const _Badge({required this.label, this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 11, color: Colors.white), const SizedBox(width: 3)],
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final Widget leading;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const _ActionButton({super.key, required this.leading, required this.label, required this.color, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            leading,
            const SizedBox(width: 5),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

// Facebook/Instagram-style poll: before a vote, tappable option rows; after
// voting, every option shows its fill bar + percentage, and tapping another
// option changes the vote.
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
        Text(l10n.voteCountLabel(total), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      ],
    );
  }
}

// 950 -> "950", 1200 -> "1.2K", 3400000 -> "3.4M".
String _compactCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
  return '$n';
}
