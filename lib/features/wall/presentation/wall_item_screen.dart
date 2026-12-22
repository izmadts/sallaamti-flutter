import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';
import 'wall_comments_screen.dart';
import 'wall_item_card.dart';

// One Wall post or dua on its own screen: where a comment, reaction or
// new-post notification lands, so the member sees exactly that item and
// not the top of the whole feed (owner, 22 Dec 2026). A comment
// notification also opens the item's comments straight away.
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
  bool _loading = true;
  String? _error;
  bool _commentsOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final item = await ref.read(wallRepositoryProvider).item(widget.type, widget.id);
      if (!mounted) return;
      setState(() => _item = item);
      if (widget.openComments && !_commentsOpened) {
        _commentsOpened = true;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => WallCommentsScreen(item: item)));
      }
    } on ApiException catch (e) {
      // 404: the post was removed after the notification went out.
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('wall'),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.sallaamtiWallTitle)),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _buildBody(l10n),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_loading && _item == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_item == null) {
      return ListView(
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
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        WallItemCard(
          key: ValueKey('${_item!.type}-${_item!.id}'),
          item: _item!,
          onChanged: (updated) => _item = updated,
        ),
      ],
    );
  }
}
