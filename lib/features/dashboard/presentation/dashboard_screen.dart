import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/services/play_review_prompt.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/modules.dart';
import '../../journey/presentation/journey_action_icon.dart';
import '../../journey/presentation/level_avatar.dart';
import '../../../shared/widgets/language_switch_button.dart';
import '../../../shared/widgets/notification_bell.dart';
import '../../auth/state/auth_controller.dart';
import '../../profile/presentation/account_sheet.dart';
import '../../profile/presentation/edit_profile_screen.dart';
import '../data/dashboard_repository.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _bindNudgeDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePromptPasswordChange());
    // C4 (30 Dec 2026): Google Play's in-app review, for members who keep coming back.
    PlayReviewPrompt.dashboardOpened();
  }

  void _maybePromptPasswordChange() {
    final user = ref.read(authControllerProvider).user;
    if (user == null || !user.mustChangePassword || !mounted) return;
    final l10n = AppLocalizations.of(context)!;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.setYourOwnPasswordTitle),
        content: Text(
          user.hasRealPassword
              ? l10n.tempPasswordDashboardNoticeMessage
              : l10n.setPasswordNoticeMessage,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.ignoreLabel)),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.push('/change-password');
            },
            child: Text(l10n.changePasswordLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final metaAsync = ref.watch(dashboardMetaProvider);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Image.asset('assets/app-logo.png', height: 34),
        actions: [
          const NotificationBell(),
          const LanguageSwitchButton(),
          // Journey and today's tasks (owner, 6 Dec 2026), next to the DP.
          const JourneyActionIcon(),
          IconButton(
            // The member's picture with their journey level frame + medal.
            icon: LevelAvatar(
              url: user?.avatarUrl,
              radius: 15,
              backgroundColor: Colors.white24,
              fallback: const Icon(Icons.person, size: 18, color: Colors.white),
            ),
            tooltip: l10n.accountTooltip,
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => const AccountSheet(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.dashboardWelcome(user?.name ?? ''),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(l10n.modulesTitle, style: TextStyle(color: Colors.grey.shade600)),
              if (!_bindNudgeDismissed && user != null && (user.phone == null || user.email == null)) ...[
                const SizedBox(height: 16),
                _BindIdentifierBanner(
                  missingPhone: user.phone == null,
                  onDismiss: () => setState(() => _bindNudgeDismissed = true),
                ),
              ],
              const SizedBox(height: 20),
              Expanded(
                child: metaAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (error, _) {
                    final message = error is ApiException ? error.message : l10n.errorGeneric;
                    return Center(child: Text(message, textAlign: TextAlign.center));
                  },
                  // One scrolling surface for the banner and the module
                  // grid together — previously the banner sat in the
                  // outer, non-scrolling Column while only the grid below
                  // it scrolled, so the banner stayed pinned in place
                  // rather than scrolling away with the cards like any
                  // other card does.
                  data: (meta) => RefreshIndicator(
                    onRefresh: () => ref.refresh(dashboardMetaProvider.future),
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        const SliverToBoxAdapter(child: _ChallengesBanner()),
                        const SliverToBoxAdapter(child: SizedBox(height: 12)),
                        const SliverToBoxAdapter(child: _WallBanner()),
                        const SliverToBoxAdapter(child: SizedBox(height: 16)),
                        SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 1.05,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _ModuleTile(module: meta.modules[index]),
                            childCount: meta.modules.length,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// A phone-only or email-only account is how two separate accounts for the
// same person end up getting created later — e.g. registering with
// email+password once, then with phone+OTP another time, with no way for
// either to know about the other. Closing the gap right after signup is
// the real fix; dismissible per visit (resets next time the screen loads,
// same as the password-nudge dialog reappearing).
class _BindIdentifierBanner extends StatelessWidget {
  final bool missingPhone;
  final VoidCallback onDismiss;
  const _BindIdentifierBanner({required this.missingPhone, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: Colors.blue.shade50,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Text('🔗', style: TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    missingPhone ? l10n.addMobileNumberLabel : l10n.addEmailAddressLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.bindIdentifierMessage,
                    style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0)),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
                      child: Text(l10n.addNowButton),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              color: Colors.blueGrey,
              onPressed: onDismiss,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
      ),
    );
  }
}

// Trends & Challenges entry (owner, 2 Dec 2026): emerald + gold, above the
// Wall, so the trending challenge (Rijal al-Fajr) is the first thing seen.
class _ChallengesBanner extends StatelessWidget {
  const _ChallengesBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/challenges'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD4A017), width: 1.5),
            gradient: const LinearGradient(
              colors: [Color(0xFF065F46), Color(0xFF022C22)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              const Text('🏅', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.challengesTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFFF0D28C))),
                    const SizedBox(height: 2),
                    Text(l10n.challengesBannerSubtitle, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFF0D28C), size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

// Full-width and visually distinct from the 2-column module grid below it —
// the Wall is the app's social feed, not just another module tile.
class _WallBanner extends StatelessWidget {
  const _WallBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/wall'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFFB8962E), Color(0xFF8A6D1C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              Text(moduleEmoji['wall'] ?? '📣', style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  moduleLabel(context, 'wall'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  final String module;
  const _ModuleTile({required this.module});

  @override
  Widget build(BuildContext context) {
    final color = ModuleThemes.seedFor(module);
    final l10n = AppLocalizations.of(context)!;
    final route = moduleRoute(module);

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.4),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => route != null
            ? context.push(route)
            : ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.comingSoon))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(moduleEmoji[module] ?? '⭐', style: const TextStyle(fontSize: 36)),
              const SizedBox(height: 10),
              Text(
                moduleLabel(context, module),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
