import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';
import 'wall_media_viewer_screen.dart';

// A post's photos and videos, full width, like the website's Wall v2: swipe
// between them (dots + a "1/3" counter), each photo shown whole over a
// blurred copy of itself, tap for the full-screen zoom viewer. A video
// plays inline, muted, on tap.
class WallMediaCarousel extends StatefulWidget {
  final List<WallMediaItem> media;
  final bool allowDownload;
  // Double-tap a photo: the default reaction (Instagram style).
  final VoidCallback? onDoubleTap;
  const WallMediaCarousel({super.key, required this.media, this.allowDownload = false, this.onDoubleTap});

  @override
  State<WallMediaCarousel> createState() => _WallMediaCarouselState();
}

class _WallMediaCarouselState extends State<WallMediaCarousel> {
  final _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openViewer(BuildContext context, int index) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WallMediaViewerScreen(media: widget.media, initialIndex: index, allowDownload: widget.allowDownload),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.media.length;
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: count,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) {
              final item = widget.media[index];
              return item.isVideo
                  ? WallVideoPlayer(url: item.url, onExpand: () => _openViewer(context, index))
                  : WallBlurredImage(
                      url: item.url,
                      onTap: () => _openViewer(context, index),
                      onDoubleTap: widget.onDoubleTap,
                    );
            },
          ),
          if (count > 1) ...[
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                child: Text('${_page + 1}/$count', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    count,
                    (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: index == _page ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: index == _page ? Colors.white : Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// The whole photo (contain) over a blurred, cropped copy of itself, so a
// tall or wide photo is never cut and the empty space isn't plain black.
class WallBlurredImage extends StatelessWidget {
  final String url;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  const WallBlurredImage({super.key, required this.url, this.onTap, this.onDoubleTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(color: Colors.grey.shade200),
                errorWidget: (_, _, _) => Container(color: Colors.grey.shade200),
              ),
            ),
          ),
          Container(color: Colors.black.withValues(alpha: 0.12)),
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
            fadeInDuration: const Duration(milliseconds: 200),
            placeholder: (_, _) => Center(child: Icon(Icons.image_outlined, size: 40, color: Colors.grey.shade400)),
            errorWidget: (_, _, _) => Center(child: Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey.shade500)),
          ),
        ],
      ),
    );
  }
}

class WallVideoPlayer extends StatefulWidget {
  final String url;
  final VoidCallback onExpand;
  const WallVideoPlayer({super.key, required this.url, required this.onExpand});

  @override
  State<WallVideoPlayer> createState() => _WallVideoPlayerState();
}

class _WallVideoPlayerState extends State<WallVideoPlayer> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  // Without this, a video that fails to load (bad URL, unreachable host,
  // unsupported codec) left the page stuck on the loading spinner forever.
  bool _failed = false;
  // Inline videos start muted, like every social feed.
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _startLoading();
  }

  void _startLoading() {
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller.initialize().then((_) {
      _controller.setVolume(_muted ? 0 : 1);
      if (mounted) setState(() => _initialized = true);
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  Future<void> _retry() async {
    setState(() {
      _failed = false;
      _initialized = false;
    });
    await _controller.dispose();
    _startLoading();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _controller.value.isPlaying ? _controller.pause() : _controller.play());
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _controller.setVolume(_muted ? 0 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_failed) {
      return Container(
        color: Colors.black87,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.white70, size: 36),
              const SizedBox(height: 8),
              Text(l10n.wallVideoLoadError, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 8),
              TextButton(onPressed: _retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      );
    }

    if (!_initialized) {
      return Container(
        color: Colors.black87,
        child: const Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    return GestureDetector(
      onTap: _toggle,
      child: Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: VideoPlayer(_controller),
              ),
            ),
            if (!_controller.value.isPlaying)
              const Icon(Icons.play_circle_fill, color: Colors.white70, size: 56),
            Positioned(
              right: 8,
              top: 8,
              child: _RoundIcon(icon: Icons.fullscreen, tooltip: l10n.expandLabel, onPressed: widget.onExpand),
            ),
            Positioned(
              right: 8,
              bottom: 22,
              child: _RoundIcon(icon: _muted ? Icons.volume_off : Icons.volume_up, onPressed: _toggleMute),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback onPressed;
  const _RoundIcon({required this.icon, this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black45,
      shape: const CircleBorder(),
      child: IconButton(icon: Icon(icon, color: Colors.white, size: 20), tooltip: tooltip, onPressed: onPressed),
    );
  }
}
