import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/state/locale_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../data/challenges_repository.dart';
import '../domain/challenge.dart';

const kChallengeEmerald = Color(0xFF022C22);
const kChallengeGold = Color(0xFFD4A017);
const kChallengeCream = Color(0xFFFDF6E3);

final challengesListProvider = FutureProvider.autoDispose<List<Challenge>>((ref) {
  ref.watch(localeControllerProvider); // refetch in the new language
  return ref.watch(challengesRepositoryProvider).index();
});

// Trends & Challenges tab (owner, 2 Dec 2026): the live challenges, each with
// community totals and the member's own progress at a glance.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(challengesListProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.challengesTitle)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => RetryErrorView(
          message: e is ApiException ? e.message : l10n.errorGeneric,
          onRetry: () => ref.invalidate(challengesListProvider),
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () => ref.refresh(challengesListProvider.future),
          child: items.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 80),
                  EmptyStateView(emoji: '🏅', title: l10n.challengesTitle, subtitle: l10n.challengesEmpty),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Text(l10n.challengesIntro, style: TextStyle(color: Colors.grey.shade700, height: 1.6));
                    }
                    return ChallengeCard(item: items[i - 1]);
                  },
                ),
        ),
      ),
    );
  }
}

class ChallengeCard extends StatelessWidget {
  final Challenge item;
  const ChallengeCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final progress = item.targetDays == 0 ? 0.0 : (item.me.daysDone / item.targetDays).clamp(0.0, 1.0);
    return Material(
      color: kChallengeEmerald,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/challenges/${item.slug}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.coverUrl != null)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(item.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: const TextStyle(color: kChallengeGold, fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  const SizedBox(height: 6),
                  Text(
                    '${l10n.challengeJoinedCount}: ${item.joinedCount} · ${l10n.challengeTodayCount}: ${item.todayCount}',
                    style: const TextStyle(color: kChallengeCream, fontSize: 13),
                  ),
                  if (item.me.joined) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(value: progress, minHeight: 8, color: kChallengeGold, backgroundColor: Colors.white24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${item.me.daysDone} / ${item.targetDays} ${l10n.challengeDays}'
                      '${item.me.checkedInToday ? '  ✓ ${l10n.challengeTodayDone}' : ''}',
                      style: const TextStyle(color: kChallengeCream, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
