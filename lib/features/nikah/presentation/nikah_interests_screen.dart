import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/nikah_avatar.dart';
import '../domain/nikah_interest.dart';
import '../domain/nikah_labels.dart';
import '../state/nikah_controller.dart';

class NikahInterestsScreen extends ConsumerStatefulWidget {
  // Set when a push notification should land straight on "Sent" — e.g.
  // NikahInterestAccepted means one of MY sent interests was accepted, so
  // the default "Received" tab would show the wrong list.
  final int initialTabIndex;
  const NikahInterestsScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<NikahInterestsScreen> createState() => _NikahInterestsScreenState();
}

class _NikahInterestsScreenState extends ConsumerState<NikahInterestsScreen> {
  List<NikahInterest> _received = [];
  List<NikahInterest> _sent = [];
  bool _loading = true;
  String? _error;
  // Owner, 1 Jan 2027: received interests in two parts, those who meet my
  // requirements first (0) and the rest (1).
  int _receivedPart = 0;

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
      final repo = ref.read(nikahRepositoryProvider);
      final result = await repo.listInterests();
      setState(() {
        _received = result.received;
        _sent = result.sent;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respond(int interestId, bool accept) async {
    // Accepting reveals the guardian's real name/contact number to the
    // other side immediately, with no further review step — worth a pause,
    // since this is exactly the moment a fake-matchmaker/scam profile would
    // be counting on a quick tap. Declining shares nothing, so it skips
    // straight through.
    if (accept) {
      final l10n = AppLocalizations.of(context)!;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.nikahAcceptInterestDialogTitle),
          content: Text(
            l10n.nikahAcceptInterestDialogMessage,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.acceptLabel)),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final repo = ref.read(nikahRepositoryProvider);
    try {
      if (accept) {
        await repo.acceptInterest(interestId);
      } else {
        await repo.declineInterest(interestId);
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    }
  }

  // Accept/decline can also happen on the profile screen, so refresh the
  // list when coming back from it.
  Future<void> _openProfile(int? profileId) async {
    if (profileId == null) return;
    await context.push('/nikah/profile/$profileId');
    if (mounted) _load();
  }

  Future<void> _cancel(int interestId) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.nikahCancelInterestDialogTitle),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.noLabel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.nikahYesCancelLabel)),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(nikahRepositoryProvider).cancelInterest(interestId);
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    }
  }

  Future<void> _report(NikahInterest interest) async {
    final l10n = AppLocalizations.of(context)!;
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.nikahReportRequirementsTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.nikahReportRequirementsMessage),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLength: 500,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.nikahReportNoteOptional),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.nikahReportButton),
          ),
        ],
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed != true || !mounted) return;

    try {
      final message = await ref.read(nikahRepositoryProvider).reportInterest(interest.interestId, note: note);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: Colors.green.shade700,
          content: Text(message ?? l10n.nikahReportDone),
        ));
      }
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }

  Widget _receivedTab() {
    final l10n = AppLocalizations.of(context)!;
    final meets = _received.where((i) => i.meetsRequirements).toList();
    final others = _received.where((i) => !i.meetsRequirements).toList();
    // Nobody outside my requirements (or an older server): one plain list.
    if (others.isEmpty) return _list(_received, showActions: true);

    final color = Theme.of(context).colorScheme.primary;
    Widget chip(int part, String label, int count, IconData icon) => ChoiceChip(
          avatar: Icon(icon, size: 18, color: _receivedPart == part ? Colors.white : color),
          label: Text('$label ($count)'),
          selected: _receivedPart == part,
          showCheckmark: false,
          selectedColor: color,
          labelStyle: TextStyle(color: _receivedPart == part ? Colors.white : color, fontWeight: FontWeight.w700),
          onSelected: (_) => setState(() => _receivedPart = part),
        );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              chip(0, l10n.nikahMeetsMyRequirementsTab, meets.length, Icons.verified_outlined),
              chip(1, l10n.nikahOthersTab, others.length, Icons.inbox_outlined),
            ],
          ),
        ),
        if (_receivedPart == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(l10n.nikahOthersTabHint, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ),
        Expanded(child: _list(_receivedPart == 0 ? meets : others, showActions: true)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: DefaultTabController(
        length: 2,
        initialIndex: widget.initialTabIndex,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.nikahInterestsTitle),
            bottom: TabBar(
              // Explicit colors — the default TabBarTheme resolves both label
              // colors close to the module's own AppBar background, making
              // the selected tab's text disappear entirely and the
              // unselected one nearly unreadable.
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              tabs: [Tab(text: l10n.receivedLabel), Tab(text: l10n.sentLabel)],
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                  : TabBarView(
                      children: [
                        _receivedTab(),
                        _list(_sent, showActions: false, allowCancel: true),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _list(List<NikahInterest> items, {required bool showActions, bool allowCancel = false}) {
    final l10n = AppLocalizations.of(context)!;
    if (items.isEmpty) {
      return Center(child: Text(l10n.nikahNothingHereYet));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final interest = items[index];
          final inactive = interest.isInactive;
          final pendingAndActive = interest.status == 'pending' && !inactive;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: inactive ? Colors.grey.shade100 : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: inactive ? null : () => _openProfile(interest.profileId),
              child: Opacity(
                opacity: inactive ? 0.6 : 1,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          interest.unavailable || interest.blocked
                              ? CircleAvatar(
                                  radius: 26,
                                  backgroundColor: Colors.grey.shade300,
                                  child: Icon(Icons.person_off_outlined, color: Colors.grey.shade600, size: 24),
                                )
                              : NikahAvatar(photoUrl: interest.photoUrl, radius: 26),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  interest.unavailable || interest.blocked
                                      ? l10n.nikahProfileUnavailableMessage
                                      : (interest.name ??
                                          [
                                            if (interest.age != null) l10n.nikahAgeYearsOld(interest.age!),
                                            if ((interest.city ?? '').isNotEmpty) interest.city!,
                                          ].join(' • ')),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                if (!interest.unavailable && !interest.blocked && interest.profession != null)
                                  Text(interest.profession!, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                                const SizedBox(height: 4),
                                _StatusPill(status: interest.status, blocked: interest.blocked),
                                if (showActions && !interest.meetsRequirements && interest.requirementsFailedLabels.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '⚠️ ${l10n.nikahDoesNotMeetYourRequirements}: ${interest.requirementsFailedLabels.join('، ')}',
                                    style: TextStyle(color: Colors.orange.shade800, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!inactive && interest.profileId != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _openProfile(interest.profileId),
                            icon: const Icon(Icons.person_search, size: 18),
                            label: Text(l10n.nikahViewFullProfileButton),
                          ),
                        ),
                      ],
                      if (showActions && pendingAndActive) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _respond(interest.interestId, true),
                                icon: const Icon(Icons.check, size: 18),
                                label: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.acceptLabel, maxLines: 1)),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade600),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _respond(interest.interestId, false),
                                icon: const Icon(Icons.close, size: 18),
                                label: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.declineLabel, maxLines: 1)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red.shade700,
                                  side: BorderSide(color: Colors.red.shade200),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!interest.meetsRequirements && !interest.reported)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: () => _report(interest),
                              icon: Icon(Icons.flag_outlined, size: 18, color: Colors.red.shade700),
                              label: Text(l10n.nikahReportRequirementsButton, style: TextStyle(color: Colors.red.shade700)),
                            ),
                          ),
                      ],
                      if (allowCancel && pendingAndActive) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _cancel(interest.interestId),
                            icon: const Icon(Icons.close, size: 18),
                            label: Text(l10n.nikahCancelRequestButton),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              side: BorderSide(color: Colors.red.shade200),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;
  final bool blocked;
  const _StatusPill({required this.status, this.blocked = false});

  @override
  Widget build(BuildContext context) {
    final label = interestStatusLabel(AppLocalizations.of(context)!, blocked ? 'blocked' : status);
    final color = blocked
        ? Colors.grey.shade700
        : switch (status) {
            'accepted' => Colors.green,
            'declined' => Colors.red,
            _ => Colors.orange,
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
