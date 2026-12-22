import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/push/notification_route_resolver.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/state/auth_controller.dart';
import '../../profile/data/profile_repository.dart';
import '../data/notification_repository.dart';

// A real notification inbox, not a decorative placeholder — every
// member-relevant Nikah event (interest received/accepted/declined,
// payment confirmed, profile verified/rejected) already writes here via
// Laravel's `database` notification channel; this just surfaces that same
// history the FCM pushes come from.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(String? type) {
    return switch (type) {
      'interest_received' => Icons.mail_outline,
      'interest_accepted' => Icons.favorite,
      'interest_declined' => Icons.heart_broken_outlined,
      'guardian_message' => Icons.chat_bubble_outline,
      'payment_confirmed' => Icons.payments_outlined,
      'payment_rejected' => Icons.error_outline,
      'nikah_payment_reminder' => Icons.payments_outlined,
      'profile_verified' => Icons.verified_outlined,
      'profile_rejected' => Icons.error_outline,
      'quran_fee_due' => Icons.payments_outlined,
      'quran_class_today' => Icons.calendar_today_outlined,
      'quran_class_assigned' => Icons.groups_outlined,
      'quran_payment_confirmed' => Icons.check_circle_outline,
      'quran_class_link_posted' => Icons.videocam_outlined,
      'nikah_new_match' => Icons.person_search_outlined,
      'wall_comment' => Icons.mode_comment_outlined,
      'wall_reaction' => Icons.volunteer_activism_outlined,
      'question_answered' => Icons.question_answer_outlined,
      _ => Icons.notifications_outlined,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final primary = ModuleThemes.seedFor('nikah');
    final async = ref.watch(notificationsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        actions: [
          IconButton(
            tooltip: l10n.notificationSettingsTooltip,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => showModalBottomSheet(
              context: context,
              builder: (_) => const _NotificationSettingsSheet(),
            ),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(notificationRepositoryProvider).markAllRead();
              ref.invalidate(notificationsListProvider);
            },
            child: Text(l10n.notificationsMarkAllRead, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsListProvider.future),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => ListView(
            children: [
              const SizedBox(height: 80),
              Center(child: Text(l10n.errorGeneric)),
            ],
          ),
          data: (data) {
            if (data.notifications.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 120),
                  Icon(Icons.notifications_none, size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(l10n.notificationsEmpty, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: data.notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final n = data.notifications[index];
                return Card(
                  color: n.read ? null : primary.withValues(alpha: 0.06),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: n.read ? Colors.grey.shade100 : primary.withValues(alpha: 0.12),
                      child: Icon(_iconFor(n.type), color: n.read ? Colors.grey.shade600 : primary, size: 20),
                    ),
                    title: Text(n.message ?? '', style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
                    subtitle: Text(DateFormat('d MMM, h:mm a').format(n.createdAt.toLocal())),
                    trailing: n.read ? null : Icon(Icons.circle, size: 8, color: primary),
                    onTap: () async {
                      if (!n.read) {
                        await ref.read(notificationRepositoryProvider).markRead(n.id);
                        ref.invalidate(notificationsListProvider);
                      }
                      final route = resolveNotificationRoute(url: n.url, type: n.type, data: n.data);
                      if (route != null && context.mounted) context.push(route);
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// Every notification still arrives either way (database row, in-app badge,
// the push itself) — this only controls whether the device plays a sound/
// vibrates for it. See the backend's notification_sound_enabled migration
// comment for why it's framed as "silent", not "off".
class _NotificationSettingsSheet extends ConsumerStatefulWidget {
  const _NotificationSettingsSheet();

  @override
  ConsumerState<_NotificationSettingsSheet> createState() => _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends ConsumerState<_NotificationSettingsSheet> {
  bool _saving = false;

  Future<void> _toggle(bool value) async {
    setState(() => _saving = true);
    try {
      final updated = await ref.read(profileRepositoryProvider).updateNotificationPreferences(soundEnabled: value);
      ref.read(authControllerProvider.notifier).setUser(updated);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.notificationSaveError)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final soundEnabled = ref.watch(authControllerProvider).user?.notificationSoundEnabled ?? true;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.notificationSettingsTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              l10n.notificationSettingsSubtitle,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.notificationSoundLabel),
              subtitle: Text(soundEnabled ? l10n.soundVibrationOnLabel : l10n.silentNotificationsLabel),
              value: soundEnabled,
              onChanged: _saving ? null : _toggle,
            ),
          ],
        ),
      ),
    );
  }
}
