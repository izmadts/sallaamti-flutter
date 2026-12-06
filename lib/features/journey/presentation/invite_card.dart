import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/journey_repository.dart';
import '../domain/journey.dart';

// Invite friends (levels plan, referral and share stars): the member's link
// to share, how many joined, and in the first week a box for the code of the
// friend who invited them.
class InviteCard extends ConsumerStatefulWidget {
  final JourneyReferral referral;
  final bool canEnterCode;
  const InviteCard({super.key, required this.referral, this.canEnterCode = false});

  @override
  ConsumerState<InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends ConsumerState<InviteCard> {
  final _code = TextEditingController();
  bool _sending = false;
  bool _added = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _addCode() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(journeyRepositoryProvider).addReferrer(code);
      if (!mounted) return;
      setState(() => _added = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.inviteCodeAdded)));
      ref.invalidate(journeyProvider);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final r = widget.referral;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('🤝 ${l10n.inviteTitle}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF065F46))),
            const SizedBox(height: 6),
            Text(l10n.inviteBody, style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.5)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF065F46)),
                icon: const Icon(Icons.share),
                label: Text(l10n.inviteShareButton),
                onPressed: () => SharePlus.instance.share(ShareParams(text: l10n.inviteShareText(r.link))),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.inviteCode(r.code), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(l10n.inviteStats(r.friends, r.opens), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            if (widget.canEnterCode && !_added) ...[
              const Divider(height: 24),
              Text(l10n.inviteEnterCodeTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(hintText: l10n.inviteEnterCodeHint, isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _sending ? null : _addCode, child: Text(l10n.inviteEnterCodeButton)),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
