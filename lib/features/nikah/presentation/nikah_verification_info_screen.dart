import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../state/nikah_controller.dart';

/// Shown instead of the old fee / payment screen (Google Play Payments
/// policy, see core/config/play_payments.dart). No amounts, no accounts, no
/// receipt: it explains verification and that a Sallaamti Nikah Counselor
/// will contact the member to complete it.
class NikahVerificationInfoScreen extends ConsumerWidget {
  const NikahVerificationInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final profile = ref.watch(nikahControllerProvider).profile;
    final status = profile?.paymentStatus;
    final done = status == 'confirmed';
    final underReview = status == 'submitted';

    final (icon, color, title, message) = done
        ? ('✅', Colors.green.shade700, l10n.nikahVerifyStepDoneTitle, l10n.nikahVerifyStepDoneMessage)
        : underReview
            ? ('⏳', Colors.orange.shade800, l10n.nikahVerifyUnderReviewTitle, l10n.nikahVerifyUnderReviewMessage)
            : ('🤝', const Color(0xFFBE185D), l10n.nikahVerifyPendingTitle, l10n.nikahVerifyPendingMessage);

    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.nikahVerifyInfoTitle)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(icon, style: const TextStyle(fontSize: 34)),
                  const SizedBox(height: 8),
                  Text(title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: color)),
                  const SizedBox(height: 6),
                  Text(message, style: const TextStyle(fontSize: 15, height: 1.5)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(l10n.nikahVerifyWhyTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            _point('🛡️', l10n.nikahVerifyWhy1),
            _point('👨‍👩‍👧', l10n.nikahVerifyWhy2),
            _point('💍', l10n.nikahVerifyWhy3),
            if (!done) ...[
              const SizedBox(height: 20),
              Text(l10n.nikahVerifyHowTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              _point('1️⃣', l10n.nikahVerifyHow1),
              _point('2️⃣', l10n.nikahVerifyHow2),
              _point('3️⃣', l10n.nikahVerifyHow3),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFBE185D),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => context.push('/nikah/counselor/pick'),
                icon: const Icon(Icons.support_agent_rounded),
                label: Text(l10n.nikahVerifyTalkToCounselor, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/nikah'),
              child: Text(l10n.nikahBackToNikah),
            ),
          ],
        ),
      ),
    );
  }

  Widget _point(String emoji, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.5))),
          ],
        ),
      );
}
