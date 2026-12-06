import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/journey_repository.dart';
import '../domain/journey.dart';

// Today's verse or hadith on its own screen (owner, 6 Dec 2026): read it,
// copy it, share it, and mark the daily task "read" (+2 stars). The shared
// text carries the member's invite link, so people who open it count for
// share stars.
class DailyContentScreen extends ConsumerStatefulWidget {
  const DailyContentScreen({super.key});

  @override
  ConsumerState<DailyContentScreen> createState() => _DailyContentScreenState();
}

class _DailyContentScreenState extends ConsumerState<DailyContentScreen> {
  bool _busy = false;

  String _text(BuildContext context, DailyContentItem c, Journey j) {
    final l10n = AppLocalizations.of(context)!;
    final link = j.referral?.link ?? 'https://www.sallaamti.com';
    return [
      c.type == 'hadith' ? l10n.dailyHadith : l10n.dailyVerse,
      if ((c.arabic ?? '').isNotEmpty) c.arabic!,
      c.translation,
      if ((c.reference ?? '').isNotEmpty) '(${c.reference})',
      '',
      l10n.dailyShareFooter(link),
    ].join('\n');
  }

  Future<void> _markRead() async {
    setState(() => _busy = true);
    try {
      await ref.read(journeyRepositoryProvider).markRead();
      ref.invalidate(journeyProvider);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.dailyTasksTryAgain)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final j = ref.watch(journeyProvider).valueOrNull;
    final c = j?.daily?.content;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyContentTitle)),
      body: j == null
          ? const Center(child: CircularProgressIndicator())
          : c == null
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(l10n.dailyNoContent, textAlign: TextAlign.center)))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF0D48A)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(c.type == 'hadith' ? '📜 ${l10n.dailyHadith}' : '📖 ${l10n.dailyVerse}',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF8A6D1C))),
                          if ((c.arabic ?? '').isNotEmpty) ...[
                            const SizedBox(height: 14),
                            SelectableText(c.arabic!, textDirection: TextDirection.rtl, textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 26, height: 2, color: Color(0xFF064E3B))),
                          ],
                          const SizedBox(height: 14),
                          SelectableText(c.translation, style: TextStyle(fontSize: 17, height: 1.8, color: Colors.grey.shade900)),
                          if ((c.reference ?? '').isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(c.reference!, style: const TextStyle(fontSize: 13, color: Color(0xFF8A6D1C), fontWeight: FontWeight.w600)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.copy),
                          label: Text(l10n.dailyCopy),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: _text(context, c, j)));
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.dailyCopied), duration: const Duration(seconds: 1)));
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.share),
                          label: Text(l10n.dailyShare),
                          onPressed: () => SharePlus.instance.share(ShareParams(text: _text(context, c, j))),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    j.daily!.readDone
                        ? Center(child: Text(l10n.dailyReadDone, style: const TextStyle(color: Color(0xFF059669), fontWeight: FontWeight.w800, fontSize: 16)))
                        : FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF065F46), minimumSize: const Size.fromHeight(48)),
                            onPressed: _busy ? null : _markRead,
                            child: Text(l10n.dailyReadButton),
                          ),
                  ],
                ),
    );
  }
}
