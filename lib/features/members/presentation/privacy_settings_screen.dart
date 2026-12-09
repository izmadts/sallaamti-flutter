import 'package:flutter/material.dart';
import '../../journey/presentation/level_avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/state/auth_controller.dart';
import '../data/member_repository.dart';

// Profile and privacy (levels plan, Phase 2): who sees the profile and the
// photo, who may follow, what shows, automatic Wall posts, and follow
// requests waiting for an answer.
class PrivacySettingsScreen extends ConsumerStatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  ConsumerState<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends ConsumerState<PrivacySettingsScreen> {
  PrivacySettings? _s;
  List<MemberCard> _requests = const [];
  String? _error;
  bool _saving = false;
  final _bio = TextEditingController();

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(memberRepositoryProvider);
      final s = await repo.privacy();
      final r = await repo.followRequests();
      if (mounted) {
        _bio.text = s.bio ?? '';
        setState(() => (_s = s, _requests = r));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    }
  }

  Future<void> _update(Map<String, dynamic> change) async {
    setState(() => _saving = true);
    try {
      final s = await ref.read(memberRepositoryProvider).updatePrivacy(change);
      if (mounted) {
        setState(() => _s = s);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.privacySaved), duration: const Duration(seconds: 1)));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _answer(MemberCard m, bool accept) async {
    try {
      await ref.read(memberRepositoryProvider).answerRequest(m.id, accept);
      if (mounted) setState(() => _requests = _requests.where((r) => r.id != m.id).toList());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final me = ref.watch(authControllerProvider).user;
    final s = _s;
    final visibility = {'everyone': l10n.privacyEveryone, 'followers': l10n.privacyFollowersOnly, 'nobody': l10n.privacyNobody};

    Widget choice(String label, String field, String value, Map<String, String> options) => ListTile(
          title: Text(label),
          subtitle: DropdownButton<String>(
            isExpanded: true,
            value: value,
            items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: _saving ? null : (v) => v == null ? null : _update({field: v}),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.memberPrivacySettings)),
      body: _error != null
          ? RetryErrorView(message: _error!, onRetry: () {
              setState(() => _error = null);
              _load();
            })
          : s == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    if (me != null)
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(l10n.memberMyProfile),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/members/${me.id}'),
                      ),
                    // "About me" on the public profile (owner, 6 Dec 2026).
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: TextField(
                        controller: _bio,
                        maxLength: 300,
                        minLines: 2,
                        maxLines: 4,
                        decoration: InputDecoration(labelText: l10n.profileBioLabel, hintText: l10n.profileBioHint),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton(
                          onPressed: _saving ? null : () => _update({'public_bio': _bio.text.trim()}),
                          child: Text(l10n.profileBioSave),
                        ),
                      ),
                    ),
                    const Divider(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(l10n.privacyIntro, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                    ),
                    if (_requests.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text('${l10n.followRequestsTitle} (${_requests.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      for (final r in _requests)
                        ListTile(
                          leading: LevelAvatar.member(url: r.avatar, level: r.level, radius: 18, fallback: Text(r.name.isEmpty ? '?' : r.name.characters.first)),
                          title: Text(r.name),
                          onTap: () => context.push('/members/${r.id}'),
                          trailing: Wrap(spacing: 6, children: [
                            FilledButton(onPressed: () => _answer(r, true), child: Text(l10n.followAccept)),
                            OutlinedButton(onPressed: () => _answer(r, false), child: Text(l10n.followDecline)),
                          ]),
                        ),
                      const Divider(),
                    ],
                    choice(l10n.privacyProfileWho, 'profile_visibility', s.profileVisibility, visibility),
                    choice(l10n.privacyPhotoWho, 'photo_visibility', s.photoVisibility, visibility),
                    choice(l10n.privacyFollowWho, 'follow_policy', s.followPolicy, {'everyone': l10n.privacyAnyone, 'approval': l10n.privacyApproval}),
                    SwitchListTile(
                      title: Text(l10n.privacyShowAchievements),
                      value: s.showAchievements,
                      onChanged: _saving ? null : (v) => _update({'show_achievements': v}),
                    ),
                    SwitchListTile(
                      title: Text(l10n.privacyShowDonorBadges),
                      value: s.showDonorBadges,
                      onChanged: _saving ? null : (v) => _update({'show_donor_badges': v}),
                    ),
                    SwitchListTile(
                      title: Text(l10n.privacyShareMilestones),
                      value: s.shareMilestones,
                      onChanged: _saving ? null : (v) => _update({'share_milestones': v}),
                    ),
                  ],
                ),
    );
  }
}
