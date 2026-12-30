import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:webinar/app/widgets/main_widget/home_widget/single_course_widget/full_screen_video_player.dart';
import 'package:webinar/common/utils/download_manager.dart';

/// Inline course video. Playback controls and seek bar live inside the video,
/// not as an additional card or progress bar beneath the player.
class CourseVideoPlayer extends StatefulWidget {
  final String url;
  final String imageCover;
  final bool isLoadNetwork;
  final String? localFileName;
  final RouteObserver<ModalRoute<void>> routeObserver;
  final VoidCallback? onCompleted;
  final ValueChanged<int>? onDuration;

  const CourseVideoPlayer(
    this.url,
    this.imageCover,
    this.routeObserver, {
    this.isLoadNetwork = true,
    this.localFileName,
    this.onCompleted,
    this.onDuration,
    super.key,
  });

  @override
  State<CourseVideoPlayer> createState() => _CourseVideoPlayerState();
}

class _CourseVideoPlayerState extends State<CourseVideoPlayer> with RouteAware {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _error = false;
  bool _muted = false;
  bool _wasPlayingBeforePush = false;
  bool _hasStartedPlayback = false;
  bool _completionSent = false;
  int _generation = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static const _brand = Color(0xFF0D3CCF);

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) widget.routeObserver.subscribe(this, route);
  }

  @override
  void didUpdateWidget(covariant CourseVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeObserver != widget.routeObserver) {
      oldWidget.routeObserver.unsubscribe(this);
      final route = ModalRoute.of(context);
      if (route != null) widget.routeObserver.subscribe(this, route);
    }
    if (oldWidget.url != widget.url ||
        oldWidget.isLoadNetwork != widget.isLoadNetwork ||
        oldWidget.localFileName != widget.localFileName) {
      _release();
      _initialize();
    }
  }

  @override
  void didPushNext() {
    final controller = _controller;
    _wasPlayingBeforePush = controller?.value.isPlaying == true;
    controller?.pause();
  }

  @override
  void didPopNext() {
    if (_wasPlayingBeforePush && mounted && _ready) {
      _controller?.play();
    }
  }

  void _release() {
    _generation++;
    final old = _controller;
    _controller = null;
    if (old != null) {
      old.removeListener(_onVideoChanged);
      old.dispose();
    }
    _ready = false;
    _error = false;
    _hasStartedPlayback = false;
    _completionSent = false;
    _position = Duration.zero;
    _duration = Duration.zero;
  }

  @override
  void dispose() {
    widget.routeObserver.unsubscribe(this);
    _release();
    super.dispose();
  }

  Future<void> _initialize() async {
    final request = ++_generation;
    try {
      VideoPlayerController controller;
      if (widget.isLoadNetwork) {
        final uri = Uri.tryParse(widget.url);
        if (uri == null || !uri.hasScheme) {
          throw const FormatException('Invalid video URL');
        }
        controller = VideoPlayerController.networkUrl(uri);
      } else {
        final fileName = widget.localFileName;
        if (fileName == null || fileName.isEmpty) {
          throw const FormatException('Missing offline video filename');
        }
        final folder = (await getApplicationSupportDirectory()).path;
        if (!mounted || request != _generation) return;
        final exists =
            await DownloadManager.findFile(folder, fileName, isOpen: false);
        if (!mounted || request != _generation) return;
        if (!exists) throw const FileSystemException('Video not downloaded');
        controller = VideoPlayerController.file(File('$folder/$fileName'));
      }

      _controller = controller;
      await controller.initialize();
      if (!mounted || request != _generation) return;
      controller.addListener(_onVideoChanged);
      _duration = controller.value.duration;
      if (_duration.inSeconds > 0) widget.onDuration?.call(_duration.inSeconds);
      setState(() => _ready = true);
      await controller.play();
    } catch (error) {
      debugPrint('Course video failed to load: $error');
      if (mounted && request == _generation) {
        setState(() => _error = true);
      }
    }
  }

  void _onVideoChanged() {
    final controller = _controller;
    if (!mounted || controller == null || !controller.value.isInitialized) {
      return;
    }
    final value = controller.value;
    if (value.isPlaying) _hasStartedPlayback = true;
    if (value.duration.inSeconds > 0 &&
        value.duration.inSeconds != _duration.inSeconds) {
      widget.onDuration?.call(value.duration.inSeconds);
    }

    // Only emit once, and only following actual playback. Manual completion
    // on the lesson page remains available independently.
    final remainingMs =
        value.duration.inMilliseconds - value.position.inMilliseconds;
    if (!_completionSent &&
        _hasStartedPlayback &&
        value.duration.inMilliseconds > 1000 &&
        remainingMs >= 0 &&
        remainingMs <= 550) {
      _completionSent = true;
      widget.onCompleted?.call();
    }

    if (_position.inSeconds != value.position.inSeconds ||
        _duration != value.duration ||
        value.hasError != _error) {
      setState(() {
        _position = value.position;
        _duration = value.duration;
        _error = value.hasError;
      });
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      final isAtEnd = controller.value.duration > Duration.zero &&
          controller.value.position >= controller.value.duration;
      if (isAtEnd) {
        _completionSent = false;
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleSound() async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    final muted = !_muted;
    await controller.setVolume(muted ? 0 : 1);
    if (mounted) setState(() => _muted = muted);
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => FullScreenVideoPlayer(controller),
      ));
    } finally {
      await SystemChrome.setPreferredOrientations(
          <DeviceOrientation>[DeviceOrientation.portraitUp]);
    }
  }

  String _format(Duration duration) {
    final seconds = duration.inSeconds.clamp(0, 360000);
    final minutesPart = (seconds ~/ 60).toString().padLeft(2, '0');
    final secondsPart = (seconds % 60).toString().padLeft(2, '0');
    if (seconds >= 3600) {
      return '${seconds ~/ 3600}:${((seconds ~/ 60) % 60).toString().padLeft(2, '0')}:$secondsPart';
    }
    return '$minutesPart:$secondsPart';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final playable = _ready &&
        controller != null &&
        controller.value.isInitialized &&
        !_error;
    final aspectRatio = playable && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Container(
          color: const Color(0xFF111827),
          child: !playable
              ? Center(
                  child: _error
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                              'Video unavailable. Please check your connection.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white)),
                        )
                      : const CircularProgressIndicator(color: Colors.white),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoPlayer(controller),
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: _togglePlayback,
                        child: Center(
                          child: AnimatedOpacity(
                            opacity: controller.value.isPlaying ? 0 : 1,
                            duration: const Duration(milliseconds: 200),
                            child: Container(
                              width: 55,
                              height: 55,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 36),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xDD10131E)],
                          ),
                        ),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          VideoProgressIndicator(
                            controller,
                            allowScrubbing: true,
                            padding: EdgeInsets.zero,
                            colors: const VideoProgressColors(
                              playedColor: Color(0xFF79B4FF),
                              bufferedColor: Color(0x8895A1B9),
                              backgroundColor: Color(0x80FFFFFF),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(children: [
                            SizedBox(
                              width: 34,
                              height: 32,
                              child: IconButton(
                                tooltip: controller.value.isPlaying
                                    ? 'Pause'
                                    : 'Play',
                                padding: EdgeInsets.zero,
                                onPressed: _togglePlayback,
                                icon: Icon(
                                    controller.value.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 22),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                                child: Text(
                              '${_format(_position)} / ${_format(_duration)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600),
                            )),
                            SizedBox(
                                width: 34,
                                height: 32,
                                child: IconButton(
                                  tooltip: _muted ? 'Unmute' : 'Mute',
                                  padding: EdgeInsets.zero,
                                  onPressed: _toggleSound,
                                  icon: Icon(
                                      _muted
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      color: Colors.white,
                                      size: 20),
                                )),
                            SizedBox(
                                width: 34,
                                height: 32,
                                child: IconButton(
                                  tooltip: 'Fullscreen',
                                  padding: EdgeInsets.zero,
                                  onPressed: _openFullscreen,
                                  icon: const Icon(Icons.fullscreen_rounded,
                                      color: Colors.white, size: 23),
                                )),
                          ]),
                        ]),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
