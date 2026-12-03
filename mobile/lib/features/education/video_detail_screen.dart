import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/url_launcher_utils.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import 'video_helpers.dart';

class VideoDetailScreen extends StatelessWidget {
  const VideoDetailScreen({super.key, required this.id, required this.data});
  final String id;
  final Map<String, dynamic> data;

  String get _url => (data['video_url'] ?? '').toString();
  String get _title => (data['title'] ?? 'ویدیوی آموزشی').toString();
  String get _category => (data['category'] ?? '').toString();
  String get _description => (data['description'] ?? '').toString();
  int get _duration => (data['duration'] as num?)?.toInt() ?? 0;
  String? get _cover => data['cover']?.toString();
  bool get _isSample => isSampleVideoUrl(_url);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SimplePageScaffold(
      title: 'ویدیوی آموزشی',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          _VideoPlayerCard(
            url: _url,
            cover: _cover,
            isSample: _isSample,
          ),
          const SizedBox(height: 16),
          Text(_title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              TagPill(
                label: _isSample ? 'نمونه ۲ ثانیه' : durationFa(_duration),
                icon: Icons.schedule_rounded,
                color: _isSample ? c.success : null,
              ),
              if (_category.isNotEmpty)
                TagPill(
                    label: _category,
                    icon: Icons.category_outlined,
                    color: c.accentBlue),
              TagPill(
                  label: 'ویدیو',
                  icon: Icons.videocam_outlined,
                  color: c.accentBlue),
            ],
          ),
          const SizedBox(height: 20),
          Text('درباره این ویدیو',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 7),
          Text(
            _description.isEmpty ? 'توضیحی ثبت نشده است.' : _description,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          if (_isSample)
            const InlineMessage(
              type: InlineMessageType.info,
              message:
                  'این ویدیو نمونه ۲ ثانیه‌ای برای تست پخش است؛ پس از اتصال کتابخانه رسانه، محتوای اصلی جایگزین می‌شود.',
            ),
          if (_url.isEmpty)
            const InlineMessage(
              type: InlineMessageType.warning,
              message:
                  'فایل ویدیویی این محتوا ثبت نشده است. پس از بارگذاری رسانه، پخش در همین صفحه فعال می‌شود.',
            ),
        ],
      ),
    );
  }
}

class _VideoPlayerCard extends StatefulWidget {
  const _VideoPlayerCard({
    required this.url,
    required this.cover,
    required this.isSample,
  });

  final String url;
  final String? cover;
  final bool isSample;

  @override
  State<_VideoPlayerCard> createState() => _VideoPlayerCardState();
}

class _VideoPlayerCardState extends State<_VideoPlayerCard> {
  VideoPlayerController? _controller;
  bool _initializing = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _initializing = widget.url.isNotEmpty;
    _initialize(initial: true);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initialize({bool initial = false}) async {
    if (widget.url.isEmpty) return;
    if (!initial) {
      setState(() {
        _initializing = true;
        _error = false;
      });
    }
    await _controller?.dispose();
    final absolute = absoluteImageUrl(widget.url);
    final controller = absolute.startsWith('assets/')
        ? VideoPlayerController.asset(absolute)
        : VideoPlayerController.networkUrl(Uri.parse(absolute));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (!mounted) return;
      setState(() => _initializing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = true;
      });
    }
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
    setState(() {});
  }

  Future<void> _openExternal() async {
    if (widget.url.isEmpty) return;
    final opened = await openExternalUrl(absoluteImageUrl(widget.url));
    if (!opened && mounted) {
      showAppSnack(context, 'باز کردن ویدیو ممکن نشد.', error: true);
    }
  }

  String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return faNum('$minutes:$seconds');
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized;
    final ratio = initialized && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;

    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: AppRadius.r22,
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!initialized) AppImage(url: widget.cover),
              if (initialized)
                VideoPlayer(controller)
              else if (_initializing)
                const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
              else if (_error)
                _ErrorOverlay(
                  onRetry: () => _initialize(),
                  onOpenExternal: widget.url.isEmpty ? null : _openExternal,
                )
              else if (widget.url.isEmpty)
                const _EmptyOverlay(),
              if (initialized) ...[
                GestureDetector(
                  onTap: _togglePlay,
                  child: Container(color: Colors.transparent),
                ),
                if (!controller.value.isPlaying)
                  Center(
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.55),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.5)),
                      ),
                      child: const Icon(Icons.play_arrow_rounded,
                          color: Colors.white, size: 34),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 18, 10, 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.75)
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _togglePlay,
                          icon: Icon(
                            controller.value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        Expanded(
                          child: VideoProgressIndicator(
                            controller,
                            allowScrubbing: true,
                            colors: const VideoProgressColors(
                              playedColor: BrandColors.electric,
                              bufferedColor: Colors.white30,
                              backgroundColor: Colors.white24,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: controller,
                          builder: (context, value, _) => Text(
                            '${_format(value.position)} / ${_format(value.duration)}',
                            style: const TextStyle(
                              fontFamily: 'Yekan',
                              fontSize: 9,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.isSample)
                Positioned(
                  top: 10,
                  right: 10,
                  child: TagPill(
                    label: 'نمونه ۲ ثانیه',
                    color: BrandColors.electric,
                    compact: true,
                    filled: true,
                  ),
                ),
              if (widget.isSample && initialized)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: AppRadius.pillR,
                    ),
                    child: Text(
                      'تکرار خودکار',
                      style: TextStyle(
                        fontFamily: 'Yekan',
                        fontSize: 8.5,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({required this.onRetry, this.onOpenExternal});
  final VoidCallback onRetry;
  final VoidCallback? onOpenExternal;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.white, size: 30),
              const SizedBox(height: 7),
              const Text(
                'پخش ویدیو ممکن نشد',
                style: TextStyle(
                    fontFamily: 'Yekan', color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('تلاش دوباره',
                        style: TextStyle(fontSize: 11)),
                  ),
                  if (onOpenExternal != null)
                    TextButton(
                      onPressed: onOpenExternal,
                      child: const Text('باز کردن لینک',
                          style: TextStyle(fontSize: 11)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyOverlay extends StatelessWidget {
  const _EmptyOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.55),
      child: const Center(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'ویدیویی برای این محتوا ثبت نشده است',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Yekan', color: Colors.white70, fontSize: 11.5),
          ),
        ),
      ),
    );
  }
}
