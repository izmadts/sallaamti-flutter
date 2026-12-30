import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../journey/presentation/level_avatar.dart';
import '../data/wall_repository.dart';
import 'wall_report_sheet.dart';
import 'wall_text.dart';

// A post's whole comment thread with the "Write a comment" box under it:
// reply, and edit or delete your own comment in place (Wall v2, 26 Dec
// 2026). The bottom sheet and the post's own page both use it; slivers
// above (the post itself) and below (more posts) scroll with the comments.
class WallCommentsThread extends ConsumerStatefulWidget {
  final WallItem item;
  final List<Widget> headerSlivers;
  final List<Widget> footerSlivers;
  final ScrollController? scrollController;
  final bool autofocus;
  // Raise it to put the cursor in the comment box (the post's Comment button).
  final int focusRequest;
  // Called after a comment is added, changed or removed.
  final VoidCallback? onChanged;

  const WallCommentsThread({
    super.key,
    required this.item,
    this.headerSlivers = const [],
    this.footerSlivers = const [],
    this.scrollController,
    this.autofocus = false,
    this.focusRequest = 0,
    this.onChanged,
  });

  @override
  ConsumerState<WallCommentsThread> createState() => _WallCommentsThreadState();
}

class _WallCommentsThreadState extends ConsumerState<WallCommentsThread> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  final _editController = TextEditingController();
  List<WallComment> _comments = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  WallComment? _replyingTo;
  int? _editingId;
  bool _savingEdit = false;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant WallCommentsThread oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusRequest != oldWidget.focusRequest) _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _textController.dispose();
    _editController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _comments.isEmpty;
      _error = null;
    });
    try {
      final comments = await ref.read(wallRepositoryProvider).comments(widget.item.type, widget.item.id);
      if (mounted) setState(() => _comments = comments);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.wallLoadCommentsError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _errorText(Object e, String fallback) => e is ApiException ? e.displayMessage : fallback;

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
      widget.onChanged?.call();
    } catch (e) {
      _snack(_errorText(e, l10n.wallPostCommentError));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startEdit(WallComment comment) {
    _editController.text = comment.body;
    setState(() => _editingId = comment.id);
  }

  WallComment _replace(WallComment c, WallComment updated) {
    if (c.id == updated.id) return c.copyWith(body: updated.body, isEdited: updated.isEdited);
    return c.copyWith(replies: c.replies.map((r) => _replace(r, updated)).toList());
  }

  Future<void> _saveEdit(WallComment comment) async {
    final l10n = AppLocalizations.of(context)!;
    final text = _editController.text.trim();
    if (text.isEmpty || _savingEdit) return;
    if (text == comment.body) {
      setState(() => _editingId = null);
      return;
    }
    setState(() => _savingEdit = true);
    try {
      final updated = await ref.read(wallRepositoryProvider).updateComment(comment.id, text);
      if (!mounted) return;
      setState(() {
        // The server says whether it counts as edited; an edit is always
        // shown as one here, whatever its timing.
        final shown = updated.copyWith(isEdited: true);
        _comments = _comments.map((c) => _replace(c, shown)).toList();
        _editingId = null;
      });
      _snack(l10n.wallCommentSaved);
      widget.onChanged?.call();
    } catch (e) {
      _snack(_errorText(e, l10n.wallEditCommentError));
    } finally {
      if (mounted) setState(() => _savingEdit = false);
    }
  }

  Future<void> _delete(WallComment comment) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.wallDeleteCommentTitle),
        content: Text(comment.body, maxLines: 3, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l10n.deleteButton),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(wallRepositoryProvider).deleteComment(comment.id);
      _snack(l10n.wallCommentDeleted);
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      _snack(_errorText(e, l10n.wallDeleteCommentError));
    }
  }

  void _reply(WallComment comment) {
    setState(() => _replyingTo = comment);
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
              controller: widget.scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                ...widget.headerSlivers,
                ..._commentSlivers(l10n),
                ...widget.footerSlivers,
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
              ],
            ),
          ),
        ),
        if (_replyingTo != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: Colors.grey.shade100,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.replyingToLabel(_replyingTo!.author?.name ?? l10n.memberFallback),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () => setState(() => _replyingTo = null),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),
          ),
        Material(
          elevation: 6,
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: l10n.writeACommentHint,
                        isDense: true,
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                      ),
                      minLines: 1,
                      maxLines: 4,
                    ),
                  ),
                  const SizedBox(width: 6),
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
        ),
      ],
    );
  }

  List<Widget> _commentSlivers(AppLocalizations l10n) {
    if (_loading) {
      return const [
        SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))),
      ];
    }
    if (_error != null && _comments.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.red.shade700)),
              const SizedBox(height: 8),
              TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(l10n.retry)),
            ]),
          ),
        ),
      ];
    }
    if (_comments.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Text(l10n.wallNoCommentsYetMessage, style: TextStyle(color: Colors.grey.shade600), textAlign: TextAlign.center),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverList.builder(
          itemCount: _comments.length,
          itemBuilder: (context, index) {
            final comment = _comments[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tile(comment, canReply: true),
                  for (final reply in comment.replies)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 38, top: 10),
                      child: _tile(reply, canReply: false),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _tile(WallComment comment, {required bool canReply}) {
    final editing = _editingId == comment.id;
    return WallCommentTile(
      comment: comment,
      editing: editing,
      editController: editing ? _editController : null,
      savingEdit: _savingEdit,
      onReply: canReply ? () => _reply(comment) : null,
      onEdit: comment.canEdit ? () => _startEdit(comment) : null,
      onDelete: comment.canEdit ? () => _delete(comment) : null,
      onReport: comment.canEdit ? null : () => showWallReportSheet(context, type: 'comment', id: comment.id),
      onSaveEdit: () => _saveEdit(comment),
      onCancelEdit: () => setState(() => _editingId = null),
    );
  }
}

class WallCommentTile extends StatelessWidget {
  final WallComment comment;
  final bool editing;
  final TextEditingController? editController;
  final bool savingEdit;
  final VoidCallback? onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  // C4 (30 Dec 2026): someone else's comment.
  final VoidCallback? onReport;
  final VoidCallback? onSaveEdit;
  final VoidCallback? onCancelEdit;

  const WallCommentTile({
    super.key,
    required this.comment,
    this.editing = false,
    this.editController,
    this.savingEdit = false,
    this.onReply,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.onSaveEdit,
    this.onCancelEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final primary = Theme.of(context).colorScheme.primary;
    final meta = TextStyle(fontSize: 11.5, color: Colors.grey.shade600, fontWeight: FontWeight.w600);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LevelAvatar.member(
          url: comment.author?.avatar,
          level: comment.author?.level,
          radius: 15,
          backgroundColor: Colors.teal.withValues(alpha: 0.1),
          fallback: Text(comment.author?.name.characters.first ?? '?', style: const TextStyle(fontSize: 11)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: editing ? double.infinity : null,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(comment.author?.name ?? l10n.communityMemberFallback, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(height: 2),
                    if (editing)
                      TextField(
                        controller: editController,
                        autofocus: true,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 1000,
                        decoration: const InputDecoration(isDense: true, counterText: ''),
                        style: const TextStyle(fontSize: 13.5),
                      )
                    else
                      Text(comment.body, style: const TextStyle(fontSize: 13.5, height: 1.35)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 6, right: 6),
                child: editing
                    ? Row(children: [
                        TextButton(onPressed: savingEdit ? null : onCancelEdit, child: Text(l10n.cancel)),
                        FilledButton(
                          onPressed: savingEdit ? null : onSaveEdit,
                          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                          child: savingEdit
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Text(l10n.saveChangesButton),
                        ),
                      ])
                    : Wrap(
                        spacing: 14,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(wallTimeAgo(l10n, comment.createdAt.toLocal()), style: meta.copyWith(fontWeight: FontWeight.w500)),
                          if (comment.isEdited) Text(l10n.wallEditedLabel, style: meta.copyWith(fontWeight: FontWeight.w500, fontStyle: FontStyle.italic)),
                          if (onReply != null) _MetaAction(label: l10n.replyLabel, style: meta, onTap: onReply!),
                          if (onEdit != null) _MetaAction(label: l10n.editButton, style: meta.copyWith(color: primary), onTap: onEdit!),
                          if (onDelete != null) _MetaAction(label: l10n.deleteButton, style: meta.copyWith(color: Colors.red.shade600), onTap: onDelete!),
                          if (onReport != null) _MetaAction(label: l10n.wallReportAction, style: meta.copyWith(color: Colors.grey.shade500), onTap: onReport!),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetaAction extends StatelessWidget {
  final String label;
  final TextStyle style;
  final VoidCallback onTap;
  const _MetaAction({required this.label, required this.style, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2), child: Text(label, style: style)),
    );
  }
}

// "View all N comments": the thread in a bottom sheet over the feed.
Future<void> showWallCommentsSheet(BuildContext context, WallItem item, {bool autofocus = false}) {
  final l10n = AppLocalizations.of(context)!;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheetContext) => Theme(
      data: ModuleThemes.forModule('wall'),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (context, scrollController) => WallCommentsThread(
            item: item,
            scrollController: scrollController,
            autofocus: autofocus,
            headerSlivers: [
              SliverToBoxAdapter(
                child: Column(children: [
                  const SizedBox(height: 8),
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(l10n.commentsTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  const Divider(height: 1),
                ]),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
