import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/app_router.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../l10n/generated/app_localizations.dart';

/// Shown above the bottom nav while a parent is inside a son/daughter
/// account ("Make a profile for my son/daughter", 12 Dec 2026). It sits
/// outside the router's Navigator (see main.dart), so it navigates through
/// the router instance, the same way AppBottomNav does.
class ChildModeBanner extends ConsumerStatefulWidget {
  const ChildModeBanner({super.key});

  @override
  ConsumerState<ChildModeBanner> createState() => _ChildModeBannerState();
}

class _ChildModeBannerState extends ConsumerState<ChildModeBanner> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    if (auth.status != AuthStatus.authenticated || !auth.managingChild) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;

    return Material(
      color: const Color(0xFFC8962E),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            const Text('👨‍👩‍👧', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.familyManagingBanner(auth.user?.name ?? ''),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF8A6418),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      await ref.read(authControllerProvider.notifier).switchBack();
                      if (mounted) setState(() => _busy = false);
                      ref.read(routerProvider).go('/family');
                    },
              child: Text('↩ ${l10n.familySwitchBack}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
