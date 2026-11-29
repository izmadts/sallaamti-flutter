import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/generated/app_localizations.dart';

// Audio-book player for a Library item (owner, 29 Nov 2026). video_player
// plays plain audio URLs too (ExoPlayer / AVPlayer), so no extra audio
// package is needed: play/pause, a seek bar, ±15 s and the time.
class LibraryAudioPlayer extends StatefulWidget {
  final String url;
  final Color color;
  const LibraryAudioPlayer({super.key, required this.url, required this.color});

  @override
  State<LibraryAudioPlayer> createState() => _LibraryAudioPlayerState();
}

class _LibraryAudioPlayerState extends State<LibraryAudioPlayer> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  // Loaded on the first tap, not when the page opens — an audio book can be
  // tens of MB and most visitors may only want the PDF.
  Future<void> _start() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await controller.initialize();
      controller.addListener(() {
        if (mounted) setState(() {});
      });
      await controller.play();
      setState(() => _controller = controller);
    } catch (_) {
      await controller.dispose();
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _seekBy(int seconds) {
    final c = _controller;
    if (c == null) return;
    final target = c.value.position + Duration(seconds: seconds);
    c.seekTo(target < Duration.zero ? Duration.zero : (target > c.value.duration ? c.value.duration : target));
  }

  static String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = _controller;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.headphones_rounded, color: widget.color),
              const SizedBox(width: 8),
              Text(l10n.libraryListenAudioBook, style: TextStyle(fontWeight: FontWeight.w800, color: widget.color)),
            ],
          ),
          const SizedBox(height: 10),
          if (c == null)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: widget.color, minimumSize: const Size.fromHeight(48)),
              icon: _loading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(_failed ? l10n.libraryAudioRetry : l10n.libraryAudioPlay),
              onPressed: _loading ? null : _start,
            )
          else ...[
            Slider(
              activeColor: widget.color,
              min: 0,
              max: c.value.duration.inMilliseconds.toDouble().clamp(1, double.infinity),
              value: c.value.position.inMilliseconds.toDouble().clamp(0, c.value.duration.inMilliseconds.toDouble().clamp(1, double.infinity)),
              onChanged: (v) => c.seekTo(Duration(milliseconds: v.round())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmt(c.value.position), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  Text(_fmt(c.value.duration), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(iconSize: 30, icon: const Icon(Icons.replay_10_rounded), onPressed: () => _seekBy(-15)),
                const SizedBox(width: 8),
                IconButton.filled(
                  iconSize: 36,
                  style: IconButton.styleFrom(backgroundColor: widget.color),
                  icon: Icon(c.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                  onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
                ),
                const SizedBox(width: 8),
                IconButton(iconSize: 30, icon: const Icon(Icons.forward_10_rounded), onPressed: () => _seekBy(15)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
