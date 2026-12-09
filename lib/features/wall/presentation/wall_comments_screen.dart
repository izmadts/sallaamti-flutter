import 'package:flutter/material.dart';
import '../../journey/presentation/level_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';

class WallCommentsScreen extends ConsumerStatefulWidget {
  final WallItem item;
  const WallCommentsScreen({super.key, required this.item});

  @override
  ConsumerState<WallCommentsScreen> createState() => _WallCommentsScreenState();
}

class _WallCommentsScreenState extends ConsumerState<WallCommentsScreen> {
  final _textController = TextEditingController();
  List<WallComment> _comments = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  WallComment? _replyingTo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final comments = await ref.read(wallRepositoryProvider).comments(widget.item.type, widget.item.id);
      setState(() => _comments = comments);
    } catch (_) {
      // Called from initState() — looked up after the await above rather
      // than hoisted, since Localizations isn't registered yet that early.
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.wallLoadCommentsError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final text = _textController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref.read(wallRepositoryProvider).postComment(
            widget.item.type,
            widget.item.id,
            body: text,
            parentId: _replyingTo?.id,
          );
      _textController.clear();
      setState(() => _replyingTo = null);
      await _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wallPostCommentError)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('wall'),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.commentsTitle)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: RefreshIndicator(onRefresh: _load, child: _buildBody(context))),
              if (_replyingTo != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: Colors.grey.shade100,
                  child: Row(
                    children: [
                      Expanded(child: Text(l10n.replyingToLabel(_replyingTo!.author?.name ?? l10n.memberFallback), style: const TextStyle(fontSize: 12))),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => setState(() => _replyingTo = null),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          decoration: InputDecoration(hintText: l10n.writeACommentHint, isDense: true),
                          minLines: 1,
                          maxLines: 4,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: _sending
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send),
                        onPressed: _sending ? null : _send,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Each of these stays a ListView (not a Center) so RefreshIndicator's
    // pull gesture still has a scrollable to attach to even with nothing —
    // or the wrong thing — on screen yet.
    if (_error != null) {
      return ListView(
        children: [
          Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)),
        ],
      );
    }

    if (_comments.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l10n.wallNoCommentsYetMessage, style: TextStyle(color: Colors.grey.shade600), textAlign: TextAlign.center),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _comments.length,
      itemBuilder: (context, index) {
        final comment = _comments[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CommentTile(comment: comment, onReply: () => setState(() => _replyingTo = comment)),
              for (final reply in comment.replies)
                Padding(
                  padding: const EdgeInsets.only(left: 32, top: 10),
                  child: _CommentTile(comment: reply, onReply: null),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CommentTile extends StatelessWidget {
  final WallComment comment;
  final VoidCallback? onReply;
  const _CommentTile({required this.comment, required this.onReply});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LevelAvatar.member(
          url: comment.author?.avatar,
          level: comment.author?.level,
          radius: 14,
          backgroundColor: Colors.teal.withValues(alpha: 0.1),
          fallback: Text(comment.author?.name.characters.first ?? '?', style: const TextStyle(fontSize: 11)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(comment.author?.name ?? l10n.communityMemberFallback, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              const SizedBox(height: 2),
              Text(comment.body, style: const TextStyle(fontSize: 13)),
              if (onReply != null) ...[
                const SizedBox(height: 4),
                InkWell(
                  onTap: onReply,
                  child: Text(l10n.replyLabel, style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
