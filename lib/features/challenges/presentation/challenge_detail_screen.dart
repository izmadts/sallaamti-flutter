import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/state/locale_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/whatsapp_channel_action.dart';
import '../data/challenges_repository.dart';
import '../domain/challenge.dart';
import 'challenges_screen.dart';

final challengeDetailProvider = FutureProvider.autoDispose.family<Challenge, String>((ref, slug) {
  ref.watch(localeControllerProvider); // refetch in the new language
  return ref.watch(challengesRepositoryProvider).show(slug);
});

class ChallengeDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  const ChallengeDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends ConsumerState<ChallengeDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<({Challenge item, String message})> Function() action) async {
    setState(() => _busy = true);
    try {
      final r = await action();
      if (mounted && r.message.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.message)));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    } finally {
      ref.invalidate(challengeDetailProvider(widget.slug));
      ref.invalidate(challengesListProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(challengeDetailProvider(widget.slug));
    final repo = ref.read(challengesRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.challengesTitle)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => RetryErrorView(
          message: e is ApiException ? e.message : l10n.errorGeneric,
          onRetry: () => ref.invalidate(challengeDetailProvider(widget.slug)),
        ),
        data: (c) => RefreshIndicator(
          onRefresh: () => ref.refresh(challengeDetailProvider(widget.slug).future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              if (c.coverUrl != null)
                AspectRatio(aspectRatio: 16 / 9, child: Image.network(c.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())),
              Container(
                color: kChallengeEmerald,
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Stat(value: '${c.joinedCount}', label: l10n.challengeJoinedCount),
                    _Stat(value: '${c.todayCount}', label: l10n.challengeTodayCount),
                    _Stat(value: '${c.targetDays}', label: l10n.challengeTargetDays),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(c.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF065F46), height: 1.6)),
                    if (c.description != null) ...[
                      const SizedBox(height: 8),
                      Text(c.description!, style: TextStyle(color: Colors.grey.shade800, height: 1.8)),
                    ],
                    if (c.whyText != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: const Color(0xFFFFF8E6), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF0D48A))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('«${c.whyText}»', style: const TextStyle(fontSize: 17, height: 1.8)),
                            if (c.whyRef != null) Text(c.whyRef!, style: const TextStyle(fontSize: 12, color: Color(0xFF8A6D1C))),
                          ],
                        ),
                      ),
                    ],
                    if (c.window.labelUr != null) ...[
                      const SizedBox(height: 12),
                      Text('⏰ ${l10n.challengeWindow}: ${c.window.labelUr}', style: const TextStyle(color: Color(0xFF065F46))),
                    ],
                    const SizedBox(height: 18),
                    if (!c.me.joined) ...[
                      Text(l10n.challengeNiyyah, style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 8),
                      _BigButton(
                        label: l10n.challengeJoin,
                        color: const Color(0xFF065F46),
                        textColor: Colors.white,
                        busy: _busy,
                        onTap: () => _run(() => repo.join(c.slug)),
                      ),
                    ] else ...[
                      _Progress(c: c),
                      const SizedBox(height: 12),
                      if (c.me.checkedInToday)
                        _Note(text: '✓ ${l10n.challengeTodayDone}')
                      else if (c.window.openNow) ...[
                        _BigButton(label: c.checkinLabel, color: kChallengeGold, textColor: const Color(0xFF1F2A1F), busy: _busy, onTap: () => _run(() => repo.checkin(c.slug))),
                        const SizedBox(height: 6),
                        Text(l10n.challengeHonesty, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                      ] else
                        _Note(text: '${l10n.challengeWindow}: ${c.window.labelUr ?? ''}'),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48), backgroundColor: const Color(0xFF128C7E), foregroundColor: Colors.white),
                      icon: const Icon(Icons.groups_rounded),
                      label: Text(l10n.challengeJoinWhatsappGroup),
                      onPressed: () => _openLink(context, c.whatsappGroupUrl ?? officialWhatsappGroupUrl),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => SharePlus.instance.share(ShareParams(text: c.shareText ?? c.shareUrl)),
                      icon: const Icon(Icons.share),
                      label: Text(l10n.challengeInvite),
                    ),
                    // Rules in both languages, the app's own language first.
                    ...(Localizations.localeOf(context).languageCode == 'ur'
                            ? [
                                _RulesCard(title: 'چیلنج کے اصول', rules: c.rulesUr, rtl: true),
                                _RulesCard(title: 'Challenge rules', rules: c.rulesEn, rtl: false),
                              ]
                            : [
                                _RulesCard(title: 'Challenge rules', rules: c.rulesEn, rtl: false),
                                _RulesCard(title: 'چیلنج کے اصول', rules: c.rulesUr, rtl: true),
                              ])
                        .where((card) => card.rules.isNotEmpty),
                    const SizedBox(height: 16),
                    _CommunityCard(groupUrl: c.whatsappGroupUrl, social: c.social),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: const TextStyle(color: kChallengeGold, fontSize: 24, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(color: kChallengeCream, fontSize: 12)),
      ]);
}

class _Progress extends StatelessWidget {
  final Challenge c;
  const _Progress({required this.c});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFA7F3D0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${c.me.daysDone} / ${c.targetDays} ${l10n.challengeDays} · ${l10n.challengeStreak}: ${c.me.currentStreak}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
          ),
          const SizedBox(height: 10),
          // Total days towards the target (they need not be in a row).
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: c.targetDays == 0 ? 0 : (c.me.daysDone / c.targetDays).clamp(0.0, 1.0),
              minHeight: 8,
              color: kChallengeGold,
              backgroundColor: const Color(0xFFD1FAE5),
            ),
          ),
          // Each day by its real date (owner, 7 Dec 2026): a missed day stays
          // missed; the dots used to fill by count.
          if (c.me.calendar.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final d in c.me.calendar)
                  Tooltip(
                    message: d.date,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: d.state.startsWith('today') && d.state != 'today_done'
                            ? Colors.white
                            : (d.state == 'missed' ? const Color(0xFFFEE2E2) : kChallengeGold),
                        border: Border.all(
                          color: d.state.startsWith('today') ? const Color(0xFF065F46) : Colors.grey.shade300,
                          width: d.state.startsWith('today') ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        d.state == 'missed' ? '✗' : (d.state == 'today' ? '' : '✓'),
                        style: TextStyle(fontSize: 11, color: d.state == 'missed' ? Colors.red.shade600 : const Color(0xFF1F2A1F)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l10n.challengeCalendarLegend, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ],
          if (c.me.completed) ...[
            const SizedBox(height: 8),
            Text(l10n.challengeCompleted, style: const TextStyle(color: Color(0xFF8A6D1C), fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  final bool busy;
  final VoidCallback onTap;
  const _BigButton({required this.label, required this.color, required this.textColor, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: textColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: busy ? null : onTap,
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;
  const _Note({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(14)),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF065F46))),
      );
}

Future<void> _openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.learningOpenLinkError)));
    }
  }
}

class _RulesCard extends StatelessWidget {
  final String title;
  final List<String> rules;
  final bool rtl;
  const _RulesCard({required this.title, required this.rules, required this.rtl});

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade300)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF065F46))),
              const SizedBox(height: 8),
              for (var i = 0; i < rules.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF065F46)))),
                      Expanded(child: Text(rules[i], style: TextStyle(height: rtl ? 1.9 : 1.5, color: Colors.grey.shade800))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

class _CommunityCard extends StatelessWidget {
  final String? groupUrl;
  final Map<String, String> social;
  const _CommunityCard({required this.groupUrl, required this.social});

  static const _icons = <String, (IconData, Color, String)>{
    'whatsapp_channel': (Icons.chat, Color(0xFF25D366), 'WhatsApp Channel'),
    'facebook': (Icons.facebook, Color(0xFF1877F2), 'Facebook'),
    'instagram': (Icons.camera_alt, Color(0xFFE1306C), 'Instagram'),
    'youtube': (Icons.smart_display, Color(0xFFFF0000), 'YouTube'),
    'tiktok': (Icons.music_note, Colors.black, 'TikTok'),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final links = social.entries.where((e) => _icons.containsKey(e.key) && e.value.isNotEmpty).toList();
    if (links.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF022C22), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (links.isNotEmpty) ...[
            Text(l10n.followUsLabel, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFDF6E3), fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                for (final e in links)
                  Tooltip(
                    message: _icons[e.key]!.$3,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _openLink(context, e.value),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: _icons[e.key]!.$2, shape: BoxShape.circle),
                        child: Icon(_icons[e.key]!.$1, color: Colors.white, size: 22),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
