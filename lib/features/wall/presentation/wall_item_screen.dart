import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';
import 'wall_comments_thread.dart';
import 'wall_item_card.dart';

// One Wall post or dua on its own page, Facebook style (Wall v2, 26 Dec
// 2026): the whole post, every comment open under it with a box to write
// one, then a few more posts. Tapping a post's text, time or comment count
// opens this, and so does a comment/reaction/new-post notification
// (?comments=1 puts the cursor in the comment box).
class WallItemScreen extends ConsumerStatefulWidget {
  final String type; // 'dua' or 'post'
  final int id;
  final bool openComments;
  const WallItemScreen({super.key, required this.type, required this.id, this.openComments = false});

  @override
  ConsumerState<WallItemScreen> createState() => _WallItemScreenState();
}

class _WallItemScreenState extends ConsumerState<WallItemScreen> {
  WallItem? _item;
  List<WallItem> _more = [];
  bool _loading = true;
  String? _error;
  // Bumped to put the cursor in the comment box again.
  int _focusRequest = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadMore();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final item = await ref.read(wallRepositoryProvider).item(widget.type, widget.id);
      if (mounted) setState(() => _item = item);
    } on ApiException catch (e) {
      // 404: the post was removed after the notification went out.
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // A few more posts under this one; nothing shown if they don't load.
  Future<void> _loadMore() async {
    try {
      final page = await ref.read(wallRepositoryProvider).feed();
      if (!mounted) return;
      setState(() {
        _more = page.items.where((i) => !(i.type == widget.type && i.id == widget.id)).take(4).toList();
      });
    } catch (_) {
      // Optional extra; the post itself is what matters here.
    }
  }

  // Counts and the newest comments again, after the thread changed.
  Future<void> _refreshItem() async {
    try {
      final item = await ref.read(wallRepositoryProvider).item(widget.type, widget.id);
      if (mounted) setState(() => _item = item);
    } catch (_) {}
  }

  void _openTag(String tag) => context.push('/wall?tag=${Uri.encodeQueryComponent(tag)}');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('wall'),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.sallaamtiWallTitle)),
        body: SafeArea(child: _buildBody(l10n)),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_loading && _item == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final item = _item;
    if (item == null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 60),
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(_error ?? l10n.errorGeneric, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Center(
              child: Wrap(
                spacing: 12,
                children: [
                  FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(l10n.retry)),
                  OutlinedButton(onPressed: () => context.go('/wall'), child: Text(l10n.sallaamtiWallTitle)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return WallCommentsThread(
      item: item,
      autofocus: widget.openComments,
      focusRequest: _focusRequest,
      onChanged: _refreshItem,
      headerSlivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          sliver: SliverToBoxAdapter(
            child: WallItemCard(
              item: item,
              fullView: true,
              onTagTap: _openTag,
              onChanged: (updated) => _item = updated,
              onCommentTap: () => setState(() => _focusRequest++),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(l10n.commentsTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ),
      ],
      footerSlivers: [
        if (_more.isNotEmpty) ...[
          const SliverToBoxAdapter(child: Divider(height: 28, thickness: 6, color: Color(0xFFF0F0F0))),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(l10n.wallMorePostsTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverList.builder(
              itemCount: _more.length,
              itemBuilder: (context, index) => WallItemCard(
                key: ValueKey('more-${_more[index].type}-${_more[index].id}'),
                item: _more[index],
                onTagTap: _openTag,
                onChanged: (updated) => _more[index] = updated,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
