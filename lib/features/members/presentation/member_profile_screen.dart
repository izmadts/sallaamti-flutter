import 'package:flutter/material.dart';
import '../../journey/presentation/level_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/authed_avatar.dart';
import '../../../shared/widgets/state_views.dart';
import '../data/member_repository.dart';

const _emerald = Color(0xFF065F46);

Color _hex(String? hex, Color fallback) {
  final h = (hex ?? '').replaceFirst('#', '');
  final v = int.tryParse(h, radix: 16);
  return (h.length == 6 && v != null) ? Color(0xFF000000 | v) : fallback;
}

// A member's public profile (levels plan, Phase 2): photo, level, followers,
// badges from the administration, certificates, activities and posts, with
// Follow, Mute and Block. What shows follows the member's privacy settings.
class MemberProfileScreen extends ConsumerStatefulWidget {
  final int memberId;
  const MemberProfileScreen({super.key, required this.memberId});

  @override
  ConsumerState<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends ConsumerState<MemberProfileScreen> {
  MemberProfile? _p;
  String? _error;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_p == null && _error == null) _load();
  }

  bool get _english => Localizations.localeOf(context).languageCode == 'en';

  Future<void> _load() async {
    try {
      final p = await ref.read(memberRepositoryProvider).profile(widget.memberId, english: _english);
      if (mounted) setState(() => _p = p);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmBlock() async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l10n.memberBlockConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(MaterialLocalizations.of(c).cancelButtonLabel)),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.memberBlock, style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) _run(() => ref.read(memberRepositoryProvider).toggleBlock(widget.memberId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = _p;
    return Scaffold(
      appBar: AppBar(
        title: Text(p?.name ?? ''),
        actions: [
          if (p != null && p.isMe)
            IconButton(icon: const Icon(Icons.lock_outline), tooltip: l10n.memberPrivacySettings, onPressed: () => context.push('/settings/privacy')),
          if (p != null && !p.isMe)
            PopupMenuButton<String>(
              onSelected: (v) {
                final repo = ref.read(memberRepositoryProvider);
                if (v == 'mute') _run(() => repo.toggleMute(widget.memberId));
                if (v == 'block') p.isBlocked ? _run(() => repo.toggleBlock(widget.memberId)) : _confirmBlock();
              },
              itemBuilder: (_) => [
                if (!p.isBlocked) PopupMenuItem(value: 'mute', child: Text(p.isMuted ? l10n.memberUnmute : l10n.memberMute)),
                PopupMenuItem(value: 'block', child: Text(p.isBlocked ? l10n.memberUnblock : l10n.memberBlock)),
              ],
            ),
        ],
      ),
      body: _error != null
          ? RetryErrorView(message: _error!, onRetry: () {
              setState(() => _error = null);
              _load();
            })
          : p == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _header(context, p),
                      if (!p.canView)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('🔒 ${l10n.memberPrivate}', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
                        )
                      else
                        ..._body(context, p),
                    ],
                  ),
                ),
    );
  }

  Widget _header(BuildContext context, MemberProfile p) {
    final l10n = AppLocalizations.of(context)!;
    final ring = _hex(p.levelColor, Colors.grey.shade300);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (p.levelNumber != null)
              LevelAvatar.member(url: p.avatar, level: p.levelNumber, radius: 44, fallback: Text(p.name.isEmpty ? '?' : p.name.characters.first, style: const TextStyle(fontSize: 28)))
            else
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: 4)),
                child: AuthedAvatar(url: p.avatar, radius: 44, fallback: Text(p.name.isEmpty ? '?' : p.name.characters.first, style: const TextStyle(fontSize: 28))),
              ),
            const SizedBox(height: 10),
            Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            if (p.levelNumber != null)
              Text(l10n.memberLevel(p.levelNumber!, p.levelMax ?? 100, p.levelName ?? ''), style: const TextStyle(color: _emerald, fontWeight: FontWeight.w600)),
            if (p.city != null) Text('📍 ${p.city}', style: TextStyle(color: Colors.grey.shade600)),
            if (p.memberSince != null)
              Text(l10n.memberSince(p.memberSince!.substring(0, 7)), style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
            const SizedBox(height: 6),
            Text('${l10n.memberFollowers(p.followers)} · ${l10n.memberFollowingCount(p.following)}', style: const TextStyle(fontSize: 13)),
            if (p.bio != null) ...[const SizedBox(height: 8), Text(p.bio!, textAlign: TextAlign.center)],
            const SizedBox(height: 12),
            if (!p.isMe && !p.isBlocked) _followButton(context, p),
            if (p.isBlocked)
              OutlinedButton(onPressed: _busy ? null : () => _run(() => ref.read(memberRepositoryProvider).toggleBlock(p.id)), child: Text(l10n.memberUnblock)),
          ],
        ),
      ),
    );
  }

  Widget _followButton(BuildContext context, MemberProfile p) {
    final l10n = AppLocalizations.of(context)!;
    final repo = ref.read(memberRepositoryProvider);
    if (p.followStatus == 'none') {
      return FilledButton(
        style: FilledButton.styleFrom(backgroundColor: _emerald),
        onPressed: _busy ? null : () => _run(() => repo.follow(p.id)),
        child: Text(p.followNeedsApproval ? l10n.memberAskToFollow : l10n.memberFollow),
      );
    }
    return OutlinedButton(
      onPressed: _busy ? null : () => _run(() => repo.unfollow(p.id)),
      child: Text(p.followStatus == 'pending' ? l10n.memberRequested : l10n.memberFollowingButton),
    );
  }

  List<Widget> _body(BuildContext context, MemberProfile p) {
    final l10n = AppLocalizations.of(context)!;
    Widget title(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)));
    return [
      if (p.adminBadges.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF064E3B), _emerald])),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.memberAdminBadges, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              for (final b in p.adminBadges) ...[
                const SizedBox(height: 6),
                Text('🎖️ ${b.title}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                if ((b.reason ?? '').isNotEmpty) Text(b.reason!, style: const TextStyle(color: Colors.white70)),
              ],
            ],
          ),
        ),
      if (p.donorBadges.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF3F2D14), Color(0xFF8A6D1C)])),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.memberDonorBadges, style: const TextStyle(color: Color(0xFFFDF6E3), fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in p.donorBadges)
                  Chip(
                    label: Text('🏺 ${b.title}', style: const TextStyle(color: Color(0xFFFDE68A), fontWeight: FontWeight.w700)),
                    backgroundColor: Colors.black26,
                    side: const BorderSide(color: Color(0xFFD4A017)),
                  ),
              ]),
            ],
          ),
        ),
      if (p.modules.isNotEmpty) ...[
        title(l10n.memberActivities),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final m in p.modules) Chip(label: Text(m))]),
      ],
      if (p.certificates.isNotEmpty) ...[
        title('🎓 ${l10n.memberCertificates}'),
        for (final c in p.certificates)
          Card(
            child: ListTile(
              title: Text(c.title),
              trailing: TextButton(
                onPressed: () => launchUrl(Uri.parse(c.verifyUrl), mode: LaunchMode.externalApplication),
                child: Text(l10n.memberVerify),
              ),
            ),
          ),
      ],
      if (p.badges.isNotEmpty) ...[
        title('🏅 ${l10n.memberBadges}'),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final b in p.badges) Chip(label: Text(b.title), backgroundColor: const Color(0xFFFEF3C7))]),
      ],
      title(l10n.memberPosts),
      if (p.posts.isEmpty)
        Text(l10n.memberNoPosts, style: TextStyle(color: Colors.grey.shade600))
      else
        for (final post in p.posts)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (post.photoUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(post.photoUrl!, fit: BoxFit.fitWidth, width: double.infinity)),
                    ),
                  Text(post.body),
                  const SizedBox(height: 6),
                  Text('❤️ ${post.reactions}   💬 ${post.comments}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
          ),
      const SizedBox(height: 24),
    ];
  }
}
