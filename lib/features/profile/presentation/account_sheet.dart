import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../auth/state/auth_controller.dart';
import '../../journey/data/journey_repository.dart';
import '../../journey/presentation/level_avatar.dart';
import '../../donation/presentation/donation_history_screen.dart';
import 'change_password_screen.dart';
import 'delete_account_screen.dart';
import 'edit_profile_screen.dart';

class AccountSheet extends ConsumerWidget {
  const AccountSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authControllerProvider).user;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                LevelAvatar(
                  url: user?.avatarUrl,
                  radius: 28,
                  backgroundColor: Colors.teal.withValues(alpha: 0.1),
                  fallback: const Icon(Icons.person),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      if ((user?.email ?? '').isNotEmpty)
                        Text(user!.email!, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                      // Level line under the name; opens the journey.
                      if (ref.watch(journeyProvider).valueOrNull case final j?)
                        InkWell(
                          onTap: () {
                            Navigator.of(context).pop();
                            context.push('/journey');
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${l10n.journeyLevel} ${j.level.number} · ${j.level.nameUr} · ⭐ ${j.stars} ${l10n.journeyStars}',
                              style: const TextStyle(color: Color(0xFF8A6D1C), fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            _MenuTile(
              icon: Icons.star_rounded,
              label: l10n.journeyTitle,
              color: const Color(0xFF8A6D1C),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/journey');
              },
            ),
            _MenuTile(
              icon: Icons.person_outline,
              label: l10n.editProfileLabel,
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen()));
              },
            ),
            _MenuTile(
              icon: Icons.password,
              label: l10n.changePasswordLabel,
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
              },
            ),
            _MenuTile(
              icon: Icons.volunteer_activism_outlined,
              label: l10n.myDonationsLabel,
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DonationHistoryScreen()));
              },
            ),
            if (!(user?.isChildAccount ?? false) && !ref.watch(authControllerProvider).managingChild)
              _MenuTile(
                icon: Icons.family_restroom,
                label: l10n.familyTitle,
                color: const Color(0xFFB8455A),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/family');
                },
              ),
            if (user?.hasNikahProfile ?? false) ...[
              _MenuTile(
                icon: Icons.favorite_border,
                label: l10n.myInterestsLabel,
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/nikah/interests');
                },
              ),
              _MenuTile(
                icon: Icons.star_border,
                label: l10n.savedProfilesLabel,
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/nikah/saved');
                },
              ),
            ],
            const Divider(height: 1),
            // Google Play account deletion policy (1 Jan 2027).
            _MenuTile(
              icon: Icons.delete_outline,
              label: l10n.deleteAccountTitle,
              color: Colors.grey.shade700,
              onTap: () {
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(MaterialPageRoute(builder: (_) => const DeleteAccountScreen()));
              },
            ),
            _MenuTile(
              icon: Icons.logout,
              label: l10n.logOutLabel,
              color: Colors.red.shade600,
              onTap: () {
                Navigator.of(context).pop();
                ref.read(authControllerProvider.notifier).logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;
  const _MenuTile({required this.icon, required this.label, this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      onTap: onTap,
    );
  }
}
