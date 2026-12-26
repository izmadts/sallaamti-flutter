import 'package:flutter/material.dart';
import '../../journey/presentation/level_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_controller.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';
import 'wall_item_card.dart';
import 'wall_saved_screen.dart';
import 'wall_submit_dua_sheet.dart';

class WallScreen extends ConsumerStatefulWidget {
  // Set when opening the Wall from a specific place — e.g. an Announcement
  // push notification should land straight on the Announcements tab, not
  // the generic "All" feed the member then has to find it in themselves.
  final String? initialTag;
  const WallScreen({super.key, this.initialTag});

  @override
  ConsumerState<WallScreen> createState() => _WallScreenState();
}

class _WallScreenState extends ConsumerState<WallScreen> {
  final List<WallItem> _items = [];
  final _scrollController = ScrollController();
  List<String> _availableTags = [];
  late String _activeTag;
  int _page = 1;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _activeTag = widget.initialTag ?? 'all';
    _load(reset: true);
    _scrollController.addListener(() {
      if (_scrollController.position.pixels > _scrollController.position.maxScrollExtent - 400) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 1;
        _items.clear();
      }
    });

    try {
      final repo = ref.read(wallRepositoryProvider);
      final result = await repo.feed(tag: _activeTag == 'all' ? null : _activeTag, page: _page);
      setState(() {
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        if (result.tags.isNotEmpty) _availableTags = result.tags;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } catch (_) {
      // Called from initState() — looked up after the await above rather
      // than hoisted, since Localizations isn't registered yet that early.
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;
    setState(() => _loadingMore = true);
    _page++;
    try {
      final repo = ref.read(wallRepositoryProvider);
      final result = await repo.feed(tag: _activeTag == 'all' ? null : _activeTag, page: _page);
      if (mounted) {
        setState(() {
          _items.addAll(result.items);
          _hasMore = result.hasMore;
        });
      }
    } catch (_) {
      _page--;
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _selectTag(String tag) {
    if (tag == _activeTag) return;
    setState(() => _activeTag = tag);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _load(reset: true);
  }

  Future<void> _openSubmitDua() async {
    final l10n = AppLocalizations.of(context)!;
    final status = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const WallSubmitDuaSheet(),
    );
    if (status != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'approved' ? l10n.wallPostLiveMessage : l10n.wallPostReviewMessage)),
      );
      if (status == 'approved') _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('wall'),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.sallaamtiWallTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.bookmark_outline),
              tooltip: l10n.savedLabel,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WallSavedScreen())),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: _composer(context)),
              _buildTagBar(context),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _load(reset: true),
                  child: _buildBody(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTagBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // 'Proposal'/'Announcement' are hardcoded in (not just left to
    // _availableTags) so the tabs always appear even before any such post
    // exists yet — same reasoning as 'dua'. De-duplicated since the
    // server's own tag list will also naturally include them once a
    // matching post exists. Unlike 'Proposal', an Announcement still shows
    // in "All" too — it's meant to be seen widely, not tucked away.
    // A #tag tapped in a post may not be in the server's list: show it too.
    final tags = {'all', 'following', 'dua', 'Proposal', 'Announcement', ..._availableTags, _activeTag}.toList();
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: tags.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final tag = tags[index];
          final selected = tag == _activeTag;
          final label = switch (tag) {
            'all' => l10n.wallTagAll,
            'following' => l10n.wallTagFollowing,
            'dua' => l10n.wallTagDuas,
            'Proposal' => l10n.wallTagProposals,
            'Announcement' => l10n.wallTagAnnouncements,
            _ => tag,
          };
          return ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => _selectTag(tag),
            selectedColor: Theme.of(context).colorScheme.primary,
            labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87, fontWeight: FontWeight.w600),
            backgroundColor: Colors.white,
            side: BorderSide(color: selected ? Colors.transparent : Colors.grey.shade300),
          );
        },
      ),
    );
  }

  // "What's on your mind?" at the top of the feed (levels plan).
  Widget _composer(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final me = ref.watch(authControllerProvider).user;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        elevation: 1,
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _openSubmitDua,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                LevelAvatar(url: me?.avatarUrl, radius: 18, fallback: const Icon(Icons.person, size: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(24)),
                    child: Text(l10n.wallComposerHint, style: TextStyle(color: Colors.grey.shade600)),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.photo_library_outlined, color: Colors.green.shade600),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading && _items.isEmpty) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const [_SkeletonCard(withMedia: true), _SkeletonCard(withMedia: false), _SkeletonCard(withMedia: true)],
      );
    }

    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: () => _load(reset: true), child: Text(l10n.retry)),
              ],
            ),
          ),
        ],
      );
    }

    if (_items.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(48),
            child: Column(
              children: [
                const Text('📣', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 12),
                Text(
                  _activeTag == 'following' ? l10n.wallFollowingEmpty : l10n.wallNothingHereYetMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      key: const PageStorageKey('wall-feed'),
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: _items.length + 1,
      itemBuilder: (context, index) {
        if (index == _items.length) {
          if (!_hasMore) return const SizedBox(height: 24);
          return const _SkeletonCard(withMedia: false);
        }
        return WallItemCard(
          key: ValueKey('${_items[index].type}-${_items[index].id}'),
          item: _items[index],
          // Kept in the list, so a reaction or save survives scrolling the
          // card away and back.
          onChanged: (updated) => _items[index] = updated,
          onTagTap: _selectTag,
        );
      },
    );
  }
}

// Grey placeholder in the shape of a post while the feed loads.
class _SkeletonCard extends StatefulWidget {
  final bool withMedia;
  const _SkeletonCard({required this.withMedia});

  @override
  State<_SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<_SkeletonCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(6)),
        );
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                CircleAvatar(radius: 19, backgroundColor: Colors.grey.shade300),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(120, 12), const SizedBox(height: 6), bar(60, 10)]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bar(double.infinity, 12),
                const SizedBox(height: 8),
                bar(220, 12),
              ]),
            ),
            if (widget.withMedia) AspectRatio(aspectRatio: 1.4, child: Container(color: Colors.grey.shade200)),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [bar(60, 12), bar(60, 12), bar(60, 12)]),
            ),
          ],
        ),
      ),
    );
  }
}
