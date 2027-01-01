import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/play_payments.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/first_visit_tour.dart';
import '../../auth/state/auth_controller.dart';
import '../data/nikah_hire_repository.dart';
import '../domain/nikah_profile.dart';
import '../state/nikah_controller.dart';
import 'nikah_share_sheet.dart';
import 'nikah_browse_screen.dart';
import 'requirements_reminder.dart';

// "Continue Setup" opens the first wizard step that still misses a
// required field (NikahProfile.incompleteSteps), or Review when none does.
String _nextIncompleteStepRoute(NikahProfile profile) {
  final missing = profile.incompleteSteps;
  return missing.isEmpty ? '/nikah/wizard/review' : '/nikah/wizard/step${missing.first}';
}

// Shown once (per device, see FirstVisitTour) the first time a member
// reaches the fully-set-up Nikah hub — a common user's first real exposure
// to how the module actually works, which earlier audits this session
// found is exactly where less tech-savvy members get lost. Content mirrors
// the hub tiles' own order below.
List<TourStep> _nikahTourSteps(AppLocalizations l10n) => [
  TourStep(
    emoji: '💍',
    title: l10n.nikahTourStep1Title,
    description: l10n.nikahTourStep1Description,
  ),
  TourStep(
    emoji: '🔎',
    title: l10n.nikahBrowseMatchesTitle,
    description: l10n.nikahTourStep2Description,
  ),
  TourStep(
    emoji: '💌',
    title: l10n.nikahTourStep3Title,
    description: l10n.nikahTourStep3Description,
  ),
  TourStep(
    emoji: '⭐',
    title: l10n.nikahTourStep4Title,
    description: l10n.nikahTourStep4Description,
  ),
  TourStep(
    emoji: '⚙️',
    title: l10n.nikahTourStep5Title,
    description: l10n.nikahTourStep5Description,
  ),
];

class NikahHomeScreen extends ConsumerWidget {
  const NikahHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(nikahControllerProvider);

    if (state.status == NikahLoadStatus.loading) {
      return Theme(
        data: ModuleThemes.forModule('nikah'),
        child: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    // No profile yet — a teaser browse screen (own Scaffold/AppBar) rather
    // than this screen's own "create a profile" prompt, so a first-time
    // visitor sees real profiles (and the reason to sign up) immediately
    // instead of a bare button. See NikahBrowseRestriction's doc.
    if (state.error == null && state.profile == null) {
      final auth = ref.watch(authControllerProvider);
      return NikahBrowseScreen(
        restriction: NikahBrowseRestriction.noProfile(
          context,
          showFamilyLink: !auth.managingChild && !(auth.user?.isChildAccount ?? false),
        ),
      );
    }

    // A profile that exists but isn't payment/verification-complete yet
    // gets the same teaser treatment — browse freely, just gated on any
    // real action. An incomplete WIZARD (profile.isComplete == false), or
    // one paused for not paying within its 7-day window, is different:
    // both need the member's full attention on a dedicated status card
    // (_ProfileStatusView below), not a background banner over browsing.
    if (state.error == null &&
        state.profile != null &&
        state.profile!.isSetupDone &&
        !state.profile!.isPausedForNonPayment) {
      final restriction = _restrictionFor(context, state.profile!);
      if (restriction != null) {
        return NikahBrowseScreen(restriction: restriction);
      }
    }

    final theme = ModuleThemes.forModule('nikah');
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.nikahMatchmakingAppBarTitle),
          // Available to a pending member too, not just a verified one —
          // see NikahRepository.whoViewedMe()'s own comment.
          actions: [
            IconButton(
              tooltip: l10n.nikahWhoViewedMyProfileTitle,
              icon: const Text('👀', style: TextStyle(fontSize: 20)),
              onPressed: () => context.push('/nikah/who-viewed-me'),
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () =>
                ref.read(nikahControllerProvider.notifier).refresh(),
            child: state.error != null
                ? _ErrorView(
                    message: state.error!,
                    onRetry: () =>
                        ref.read(nikahControllerProvider.notifier).refresh(),
                  )
                : _ProfileStatusView(profile: state.profile!),
          ),
        ),
      ),
    );
  }

  NikahBrowseRestriction? _restrictionFor(BuildContext context, NikahProfile profile) {
    if (profile.paymentStatus == 'unpaid' || profile.paymentStatus == 'rejected') {
      return NikahBrowseRestriction.paymentPending(
        context,
        rejected: profile.paymentStatus == 'rejected',
        amount: profile.paymentAmount,
        daysRemaining: profile.paymentDeadlineDaysRemaining,
      );
    }
    if (profile.paymentStatus == 'submitted') {
      return NikahBrowseRestriction.paymentUnderReview(context);
    }
    if (profile.verificationStatus != 'verified') {
      return NikahBrowseRestriction.verificationPending(
        context,
        rejected: profile.verificationStatus == 'rejected',
        rejectionReason: profile.rejectionReason,
      );
    }
    return null;
  }
}

class _ProfileStatusView extends StatelessWidget {
  final NikahProfile profile;
  const _ProfileStatusView({required this.profile});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // Checked ahead of !isComplete below — a paused member needs the
    // specific "extend or contact support" action, not the generic
    // "continue setup" card (this profile was already complete, or it
    // wouldn't have had a payment deadline running in the first place).
    if (profile.isPausedForNonPayment) {
      return _PausedForNonPaymentCard(profile: profile);
    }

    if (!profile.isSetupDone) {
      return _StatusCard(
        emoji: '📝',
        title: l10n.nikahFinishProfileTitle,
        message: l10n.nikahFinishProfileMessage(profile.completenessPercentage),
        actionLabel: l10n.nikahContinueSetup,
        onAction: () => context.push(_nextIncompleteStepRoute(profile)),
      );
    }

    // Payment/verification-pending states are handled by NikahHomeScreen
    // itself (restricted teaser browse) before this view is ever built —
    // reaching here with a complete profile means it's either still
    // mid-wizard (above) or fully verified and paid (below).

    // Fully verified and paid — the real hub.
    return _NikahHub(profile: profile);
  }
}

// A profile visibility switch — "hidden from search" isn't the same as
// admin suspension, see NikahSafetyController::toggleActive()'s own
// comment on that distinction; this just lets a member pause being
// discoverable without deleting anything.
// The 7-day-payment-window pause state — self-service "Extend 7 Days" (no
// admin approval, capped — see NikahProfile::MAX_PAYMENT_DEADLINE_EXTENSIONS
// on the backend) while extensions remain, then a WhatsApp support link
// once they're used up. Mirrors nikah/payment.blade.php's web version.
class _PausedForNonPaymentCard extends ConsumerStatefulWidget {
  final NikahProfile profile;
  const _PausedForNonPaymentCard({required this.profile});

  @override
  ConsumerState<_PausedForNonPaymentCard> createState() => _PausedForNonPaymentCardState();
}

class _PausedForNonPaymentCardState extends ConsumerState<_PausedForNonPaymentCard> {
  bool _busy = false;
  String? _error;

  Future<void> _extend() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(nikahControllerProvider.notifier).extendPaymentDeadline();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _contactSupport() async {
    final link = widget.profile.supportWhatsappLink;
    if (link == null) return;
    final uri = Uri.parse(link);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.nikahCouldNotOpenWhatsapp)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final remaining = widget.profile.maxPaymentDeadlineExtensions - widget.profile.paymentDeadlineExtensionsUsed;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 40),
        Center(
          child: CircleAvatar(
            radius: 44,
            backgroundColor: Colors.amber.withValues(alpha: 0.15),
            child: const Text('⏸️', style: TextStyle(fontSize: 40)),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.nikahPausedCardTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.nikahPausedCardMessage,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
        const SizedBox(height: 24),
        if (_error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
          ),
          const SizedBox(height: 16),
        ],
        if (widget.profile.canExtendPaymentDeadline) ...[
          ElevatedButton(
            onPressed: _busy ? null : _extend,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(l10n.nikahExtend7Days),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.nikahExtensionsLeft(remaining),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ] else ...[
          ElevatedButton.icon(
            onPressed: _contactSupport,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
            icon: const Icon(Icons.chat_bubble, color: Colors.white),
            label: Text(l10n.nikahContactSupportWhatsapp),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.nikahExtensionsUsedUpMessage,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ],
      ],
    );
  }
}

class _NikahHub extends ConsumerStatefulWidget {
  final NikahProfile profile;
  const _NikahHub({required this.profile});

  @override
  ConsumerState<_NikahHub> createState() => _NikahHubState();
}

class _NikahHubState extends ConsumerState<_NikahHub> {
  // One load for both counselor spots (active card on top, invitation at the bottom).
  late final Future<HiredLead?> _leadFuture = ref
      .read(nikahHireRepositoryProvider)
      .myLead()
      .then<HiredLead?>((lead) => lead, onError: (_) => null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FirstVisitTour.showIfNeeded(context, storageKey: 'nikah_hub_tour_seen', steps: _nikahTourSteps(AppLocalizations.of(context)!));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profile = widget.profile;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RequirementsReminder(profile: profile),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Text('✅', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.nikahProfileLiveMessage(profile.id),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => FirstVisitTour.show(context, steps: _nikahTourSteps(l10n)),
            icon: const Text('❓'),
            label: Text(l10n.nikahHowDoesThisWork),
          ),
        ),
        const SizedBox(height: 8),
        // Owner, 27 Dec 2026: the "Nikah Counselor help?" invitation sits at the
        // very bottom so ordinary members don't mistake it for the main path;
        // an already assigned counselor's card stays here on top.
        _CounselorSection(lead: _leadFuture, invite: false),
        const SizedBox(height: 20),
        _HubTile(
          emoji: '🔎',
          title: l10n.nikahBrowseMatchesTitle,
          subtitle: l10n.nikahBrowseMatchesSubtitle,
          onTap: () => context.push('/nikah/browse'),
        ),
        _HubTile(
          emoji: '💌',
          title: l10n.nikahMyInterestsTitle,
          subtitle: l10n.nikahMyInterestsSubtitle,
          onTap: () => context.push('/nikah/interests'),
        ),
        _HubTile(
          emoji: '⭐',
          title: l10n.nikahSavedProfilesTitle,
          subtitle: l10n.nikahSavedProfilesSubtitle,
          onTap: () => context.push('/nikah/saved'),
        ),
        _HubTile(
          emoji: '👀',
          title: l10n.nikahWhoViewedMyProfileTitle,
          subtitle: l10n.nikahWhoViewedMyProfileSubtitle,
          onTap: () => context.push('/nikah/who-viewed-me'),
        ),
        if ((profile.shareText ?? '').isNotEmpty)
          _HubTile(
            emoji: '📤',
            title: l10n.nikahShareMyProfile,
            subtitle: l10n.nikahShareMyProfileHint,
            onTap: () => showNikahShareSheet(
              context,
              text: profile.shareText!,
              title: l10n.nikahShareMyProfile,
              hint: l10n.nikahShareMyProfileHint,
            ),
          ),
        _HubTile(
          emoji: '⚙️',
          title: l10n.nikahEditProfileTitle,
          subtitle: l10n.nikahEditProfileSubtitle,
          onTap: () => context.push('/nikah/wizard/step1'),
        ),
        _HubTile(
          emoji: '🚫',
          title: l10n.nikahBlockedProfilesTitle,
          subtitle: l10n.nikahBlockedProfilesSubtitle,
          onTap: () => context.push('/nikah/blocked'),
        ),
        _ActiveToggleTile(isActive: profile.isActive),
        _HubTile(
          emoji: '❓',
          title: l10n.faqTitle,
          subtitle: l10n.nikahFaqsSubtitle,
          onTap: () => context.push('/faq/nikah'),
        ),
        const SizedBox(height: 12),
        // Owner, 29 Dec 2026: a Nikah Counselor is the next step after
        // verification, so only verified members are invited.
        if (profile.verificationStatus == 'verified')
          _CounselorSection(lead: _leadFuture, invite: true),
      ],
    );
  }
}

class _ActiveToggleTile extends ConsumerStatefulWidget {
  final bool isActive;
  const _ActiveToggleTile({required this.isActive});

  @override
  ConsumerState<_ActiveToggleTile> createState() => _ActiveToggleTileState();
}

class _ActiveToggleTileState extends ConsumerState<_ActiveToggleTile> {
  bool _busy = false;

  Future<void> _toggle() async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(nikahRepositoryProvider);
      await repo.toggleActive();
      await ref.read(nikahControllerProvider.notifier).refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.nikahCouldNotUpdateVisibility),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: primary.withValues(alpha: 0.12),
          child: Text(
            widget.isActive ? '👁️' : '🙈',
            style: const TextStyle(fontSize: 20),
          ),
        ),
        title: Text(
          widget.isActive ? l10n.nikahVisibleInSearch : l10n.nikahHiddenFromSearch,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          widget.isActive
              ? l10n.nikahVisibleInSearchSubtitle
              : l10n.nikahProfilePausedSubtitle,
        ),
        trailing: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Switch(value: widget.isActive, onChanged: (_) => _toggle()),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _HubTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: primary.withValues(alpha: 0.12),
          child: Text(emoji, style: const TextStyle(fontSize: 22)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String emoji;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StatusCard({
    required this.emoji,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 40),
        Center(
          child: CircleAvatar(
            radius: 44,
            backgroundColor: primary.withValues(alpha: 0.12),
            child: Text(emoji, style: const TextStyle(fontSize: 40)),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 24),
          ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // ListView (not Center) so RefreshIndicator's pull-to-refresh gesture
    // still has something scrollable to grab, even on this error state.
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const SizedBox(height: 40),
              const Text('⚠️', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onRetry,
                child: Text(l10n.nikahTryAgain),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Entirely optional bridge into the counselor-assisted flow — shows a
// "bring in a counselor" invitation until hired, then swaps to a status
// card once a Lead exists. Self-contained (own load/error state) so it
// doesn't complicate NikahHomeScreen's own profile-status loading above.
class _CounselorSection extends ConsumerStatefulWidget {
  const _CounselorSection({required this.lead, required this.invite});

  final Future<HiredLead?> lead;

  /// true: only the "Nikah Counselor help?" invitation (no lead yet);
  /// false: only the assigned counselor's card (lead exists).
  final bool invite;

  @override
  ConsumerState<_CounselorSection> createState() => _CounselorSectionState();
}

class _CounselorSectionState extends ConsumerState<_CounselorSection> {
  HiredLead? _lead;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lead = await widget.lead;
      if (mounted) setState(() => _lead = lead);
    } catch (_) {
      // Non-fatal — the invitation card just shows as a fallback, same as
      // "not hired yet".
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final primary = Theme.of(context).colorScheme.primary;
    final lead = _lead;

    if (lead == null) {
      if (!widget.invite) return const SizedBox.shrink();
      return Card(
        color: primary.withValues(alpha: 0.06),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: CircleAvatar(
            radius: 22,
            backgroundColor: primary.withValues(alpha: 0.15),
            child: const Text('🤝', style: TextStyle(fontSize: 20)),
          ),
          title: Text(
            l10n.nikahWantHandsOnHelp,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(l10n.nikahBringInCounselorSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/nikah/counselor/pick'),
        ),
      );
    }

    if (widget.invite) return const SizedBox.shrink();

    final counselor = lead.counselor;
    final status = switch (lead.packagePaymentStatus) {
      null => kInAppPayments ? l10n.nikahChoosePackageToGetStarted : l10n.nikahCounselorActive,
      'submitted' => l10n.nikahPaymentUnderReview,
      'rejected' =>
        lead.packagePaymentRejectionReason ?? l10n.nikahPaymentNeedsAttention,
      _ => l10n.nikahCounselorActive,
    };

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: primary.withValues(alpha: 0.12),
          backgroundImage: (counselor?.avatar ?? '').isNotEmpty
              ? NetworkImage(counselor!.avatar!)
              : null,
          child: (counselor?.avatar ?? '').isEmpty
              ? const Icon(Icons.person)
              : null,
        ),
        title: Text(
          counselor?.name ?? l10n.nikahYourCounselorFallback,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(status),
        trailing: IconButton(
          icon: Badge(
            isLabelVisible: lead.unreadMessageCount > 0,
            label: Text('${lead.unreadMessageCount}'),
            child: const Icon(Icons.chat_bubble_outline),
          ),
          tooltip: l10n.nikahMessageTooltip,
          onPressed: () => context.push('/nikah/counselor/chat/${lead.id}'),
        ),
        onTap: lead.packagePaymentStatus == null && kInAppPayments
            ? () => context.push('/nikah/counselor/package')
            // Once engaged, tapping the card goes straight to the
            // counselor's proposed matches/consent requests — see
            // nikah_matchmaking_screen.dart.
            : () => context.push('/nikah/matchmaking'),
      ),
    );
  }
}
