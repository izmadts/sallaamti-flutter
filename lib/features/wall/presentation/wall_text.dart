import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';

String wallTimeAgo(AppLocalizations l10n, DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return l10n.justNowLabel;
  if (diff.inMinutes < 60) return l10n.minutesAgoLabel(diff.inMinutes);
  if (diff.inHours < 24) return l10n.hoursAgoLabel(diff.inHours);
  if (diff.inDays < 7) return l10n.daysAgoLabel(diff.inDays);
  final months = [
    l10n.monthAbbrevJan, l10n.monthAbbrevFeb, l10n.monthAbbrevMar, l10n.monthAbbrevApr,
    l10n.monthAbbrevMay, l10n.monthAbbrevJun, l10n.monthAbbrevJul, l10n.monthAbbrevAug,
    l10n.monthAbbrevSep, l10n.monthAbbrevOct, l10n.monthAbbrevNov, l10n.monthAbbrevDec,
  ];
  return '${date.day} ${months[date.month - 1]}';
}

String wallReactionName(AppLocalizations l10n, String type) => switch (type) {
      'ameen' => l10n.wallReactAmeen,
      'love' => l10n.wallReactLove,
      'jazakallah' => l10n.wallReactJazakallah,
      'mashaallah' => l10n.wallReactMashaallah,
      'like' => l10n.wallReactLike,
      _ => wallReactionTypes[type]?.$2 ?? type,
    };

enum WallTextKind { text, url, tag }

class WallTextSegment {
  final WallTextKind kind;
  final String text;
  const WallTextSegment(this.kind, this.text);

  @override
  bool operator ==(Object other) => other is WallTextSegment && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => '$kind($text)';
}

final _tokenPattern = RegExp(r'(https?://\S+|www\.\S+)|(#[\p{L}\p{N}_]+)', unicode: true);
// Punctuation that ends a sentence rather than belonging to the link.
final _trailingPunctuation = RegExp(r'[.,!?;:)\]}"۔،؟]+$');

// Splits a post's plain text into text, links and #tags.
List<WallTextSegment> wallTextSegments(String text) {
  final segments = <WallTextSegment>[];
  var last = 0;
  for (final match in _tokenPattern.allMatches(text)) {
    if (match.start > last) segments.add(WallTextSegment(WallTextKind.text, text.substring(last, match.start)));
    final url = match.group(1);
    if (url != null) {
      final trailing = _trailingPunctuation.firstMatch(url)?.group(0) ?? '';
      final clean = url.substring(0, url.length - trailing.length);
      segments.add(WallTextSegment(WallTextKind.url, clean));
      if (trailing.isNotEmpty) segments.add(WallTextSegment(WallTextKind.text, trailing));
    } else {
      segments.add(WallTextSegment(WallTextKind.tag, match.group(2)!));
    }
    last = match.end;
  }
  if (last < text.length) segments.add(WallTextSegment(WallTextKind.text, text.substring(last)));
  // Two text pieces in a row (e.g. a link's trailing full stop and the
  // words after it) read better as one.
  final merged = <WallTextSegment>[];
  for (final s in segments) {
    if (merged.isNotEmpty && merged.last.kind == WallTextKind.text && s.kind == WallTextKind.text) {
      merged[merged.length - 1] = WallTextSegment(WallTextKind.text, merged.last.text + s.text);
    } else {
      merged.add(s);
    }
  }
  return merged;
}

// "https://www.youtube.com/watch?v=abc123xyz" -> "youtube.com/watch?v=abc…"
String wallShortLink(String url) {
  var s = url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'^www\.'), '');
  if (s.endsWith('/')) s = s.substring(0, s.length - 1);
  return s.length > 28 ? '${s.substring(0, 27)}…' : s;
}

Uri wallLinkUri(String url) => Uri.parse(url.startsWith('http') ? url : 'https://$url');

// A post's text the way the website shows it: six lines and "Read more",
// a link as a short chip, a #tag opens that tag's feed. Long-press copies.
class WallPostText extends StatefulWidget {
  final String text;
  final TextStyle style;
  // null: the whole text, no "Read more" (the post's own page).
  final int? collapsedLines;
  final ValueChanged<String>? onTagTap;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  const WallPostText({
    super.key,
    required this.text,
    required this.style,
    this.collapsedLines = 6,
    this.onTagTap,
    this.onTap,
    this.onDoubleTap,
  });

  @override
  State<WallPostText> createState() => _WallPostTextState();
}

class _WallPostTextState extends State<WallPostText> {
  bool _expanded = false;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  Future<void> _openLink(String url) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(wallLinkUri(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(l10n.wallOpenLinkError)));
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.wallTextCopied)));
  }

  TextSpan _span(Color linkColor) {
    _disposeRecognizers();
    final children = <InlineSpan>[];
    for (final s in wallTextSegments(widget.text)) {
      switch (s.kind) {
        case WallTextKind.text:
          children.add(TextSpan(text: s.text));
        case WallTextKind.url:
          final r = TapGestureRecognizer()..onTap = () => _openLink(s.text);
          _recognizers.add(r);
          children.add(TextSpan(
            text: '\u{1F517} ${wallShortLink(s.text)}',
            style: TextStyle(color: linkColor, fontWeight: FontWeight.w600, backgroundColor: linkColor.withValues(alpha: 0.08)),
            recognizer: r,
          ));
        case WallTextKind.tag:
          final onTagTap = widget.onTagTap;
          TapGestureRecognizer? r;
          if (onTagTap != null) {
            r = TapGestureRecognizer()..onTap = () => onTagTap(s.text.substring(1));
            _recognizers.add(r);
          }
          children.add(TextSpan(text: s.text, style: TextStyle(color: linkColor, fontWeight: FontWeight.w700), recognizer: r));
      }
    }
    return TextSpan(style: widget.style, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final linkColor = Theme.of(context).colorScheme.primary;
    final span = _span(linkColor);
    final lines = widget.collapsedLines;

    return LayoutBuilder(builder: (context, constraints) {
      var overflows = false;
      if (lines != null) {
        final painter = TextPainter(
          text: span,
          maxLines: lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        overflows = painter.didExceedMaxLines;
        painter.dispose();
      }
      final clamp = lines != null && overflows && !_expanded;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onDoubleTap: widget.onDoubleTap,
            onLongPress: _copy,
            child: Text.rich(
              span,
              maxLines: clamp ? lines : null,
              overflow: clamp ? TextOverflow.ellipsis : TextOverflow.clip,
            ),
          ),
          if (overflows)
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  _expanded ? l10n.wallShowLess : l10n.wallReadMore,
                  style: TextStyle(color: linkColor, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ),
        ],
      );
    });
  }
}
