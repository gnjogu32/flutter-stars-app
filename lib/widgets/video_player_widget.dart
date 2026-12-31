import 'package:flutter/material.dart';
import 'dart:async';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/post_model.dart';
import 'full_screen_video_player.dart';
import '../utils/screen_awake_controller.dart';
import '../services/video_handover_manager.dart';

class VideoPlayerWidget extends StatefulWidget {
  final String videoUrl;
  final bool autoPlay;
  final bool looping;
  final bool showControls;
  final BoxFit fit;
  final double? aspectRatio;
  final VoidCallback? onVideoEnd;
  final VoidCallback? onPlay;
  final VoidCallback? onDoubleTap;
  final bool muted;
  final PostModel? post;
  final String? currentUserId;

  const VideoPlayerWidget({
    super.key,
    required this.videoUrl,
    this.autoPlay = false,
    this.looping = true,
    this.showControls = true,
    this.fit = BoxFit.contain,
    this.aspectRatio,
    this.onVideoEnd,
    this.onPlay,
    this.onDoubleTap,
    this.muted = false,
    this.post,
    this.currentUserId,
  });

  @override
  State<VideoPlayerWidget> createState() => VideoPlayerWidgetState();
}

class VideoPlayerWidgetState extends State<VideoPlayerWidget>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  late bool _isMuted;
  bool _showOverlay = true;
  bool _showPlayPauseIndicator = false;
  Timer? _indicatorTimer;
  bool _playEventDispatched = false;
  String? _error;
  bool _ignoreVisibilityPause = false;
  bool _isHoldingWakelock = false;
  int _fallbackAttempts = 0;
  static const String _fallbackVideoUrl =
      'https://assets.mixkit.co/videos/preview/mixkit-tree-with-yellow-flowers-1173-large.mp4';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isMuted = widget.muted;
    _initializeController();
  }

  void _acquireWakelock() {
    if (!_isHoldingWakelock) {
      ScreenAwakeController.acquire();
      _isHoldingWakelock = true;
    }
  }

  void _releaseWakelock() {
    if (_isHoldingWakelock) {
      ScreenAwakeController.release();
      _isHoldingWakelock = false;
    }
  }

  Future<void> _initializeController() async {
    final effectiveUrl = _fallbackAttempts > 0
        ? _fallbackVideoUrl
        : widget.videoUrl;
    final cacheKey = _fallbackAttempts > 0
        ? 'fallback_${widget.post?.postId ?? widget.videoUrl}'
        : (widget.post?.postId ?? widget.videoUrl);

    final cached = VideoHandoverManager().get(cacheKey);

    if (cached != null) {
      try {
        if (cached.value.isInitialized && !cached.value.hasError) {
          _controller = cached;
          if (mounted) {
            setState(() {
              _isInitialized = true;
              _error = null;
              _controller.setLooping(widget.looping);
              _controller.setVolume(_isMuted ? 0 : 1);
              if (widget.autoPlay) {
                _controller.play();
                _showOverlay = false;
                _dispatchPlayEvent();
                _acquireWakelock();
              }
            });
          }
          return;
        }
      } catch (_) {}
    }

    try {
      _controller = await VideoHandoverManager().getOrCreateController(
        cacheKey,
        effectiveUrl,
        autoInitialize: true,
      );

      if (!_controller.value.isInitialized) {
        await _controller.initialize();
      }
      await _controller.setLooping(widget.looping);
      await _controller.setVolume(_isMuted ? 0 : 1);
      if (mounted) {
        setState(() {
          _isInitialized = _controller.value.isInitialized;
          _error = null;
        });
        if (widget.autoPlay && _isInitialized) {
          _controller.play();
          _showOverlay = false;
          _dispatchPlayEvent();
          _acquireWakelock();
        }
      }
    } catch (e) {
      debugPrint(
        'VideoPlayerWidget initialization error for $effectiveUrl: $e',
      );
      if (_fallbackAttempts == 0) {
        _fallbackAttempts++;
        await _initializeController();
        return;
      }
      if (mounted) {
        setState(() {
          _isInitialized = false;
          _error = 'Unable to play video';
        });
      }
    }

    _controller.addListener(() {
      if (!mounted || !_isInitialized) return;
      try {
        if (_controller.value.hasError) {
          setState(() {
            _isInitialized = false;
            _error = 'Video playback error';
          });
          return;
        }

        // Anti-freeze buffer recovery: When network underrun recovers, auto-resume playback
        if (!_controller.value.isBuffering &&
            _controller.value.isInitialized &&
            !_controller.value.isPlaying &&
            widget.autoPlay &&
            !_showOverlay) {
          _controller.play();
        }

        // Seamless loop boundary: Prevent freeze when reaching end of loop
        if (_controller.value.position >= _controller.value.duration &&
            _controller.value.duration > Duration.zero) {
          if (widget.looping) {
            if (!_controller.value.isPlaying) {
              _controller.seekTo(Duration.zero);
              _controller.play();
            }
          } else if (!_controller.value.isPlaying) {
            widget.onVideoEnd?.call();
            _releaseWakelock();
          }
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _isInitialized = false;
          });
        }
      }
    });
  }

  @override
  void didUpdateWidget(VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _releaseWakelock();
      try {
        if (!_ignoreVisibilityPause) {
          _controller.dispose();
        }
      } catch (_) {}
      _isInitialized = false;
      _initializeController();
    }
  }

  @override
  void dispose() {
    _isInitialized = false;
    WidgetsBinding.instance.removeObserver(this);
    _indicatorTimer?.cancel();
    _releaseWakelock();
    if (!_ignoreVisibilityPause) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isInitialized) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (!_ignoreVisibilityPause && _controller.value.isPlaying) {
        _controller.pause();
        _releaseWakelock();
      }
    }
  }

  void _togglePlay() {
    _indicatorTimer?.cancel();
    setState(() {
      if (_controller.value.isPlaying) {
        _controller.pause();
        _showOverlay = true;
        _releaseWakelock();
      } else {
        _controller.play();
        _showOverlay = false;
        _dispatchPlayEvent();
        _acquireWakelock();
      }
      _showPlayPauseIndicator = true;
    });

    _indicatorTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showPlayPauseIndicator = false);
    });
  }

  Future<void> _handleTap() async {
    if (widget.post != null) {
      _ignoreVisibilityPause = true;

      if (!_isControllerValid) {
        await _initializeController();
      }

      Duration currentPosition = Duration.zero;
      VideoPlayerController? activeController;

      try {
        if (_isControllerValid) {
          activeController = _controller;
          currentPosition = _controller.value.position;
          _controller.setVolume(1.0);
          _controller.play();
          _dispatchPlayEvent();
          _acquireWakelock();
          VideoHandoverManager().registerHandover(
            widget.post!.postId,
            _controller,
          );
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isMuted = false;
          _showOverlay = false;
        });
      }

      if (!mounted || widget.post == null) return;

      Navigator.of(context)
          .push(
            PageRouteBuilder(
              opaque: false,
              barrierColor: Colors.black.withValues(alpha: 0.1),
              pageBuilder: (context, animation, secondaryAnimation) =>
                  FullScreenVideoPlayer(
                    post: widget.post!,
                    currentUserId: widget.currentUserId,
                    startPosition: currentPosition,
                    inheritedController: activeController,
                  ),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(
                      opacity: CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                      child: child,
                    );
                  },
              transitionDuration: const Duration(milliseconds: 300),
            ),
          )
          .then((_) {
            if (mounted) {
              try {
                if (_isControllerValid) {
                  _controller.setVolume(0.0);
                  _controller.pause();
                }
              } catch (_) {}
              _releaseWakelock();
              Future.delayed(const Duration(milliseconds: 400), () {
                if (mounted) {
                  _ignoreVisibilityPause = false;
                  _isMuted = true;
                  try {
                    if (_isControllerValid && _controller.value.isPlaying) {
                      _controller.pause();
                      _controller.setVolume(0.0);
                      _releaseWakelock();
                    }
                  } catch (_) {}
                  setState(() {});
                }
              });
            } else {
              try {
                if (_isControllerValid) {
                  _controller.dispose();
                }
              } catch (_) {}
            }
          });
    } else {
      _togglePlay();
    }
  }

  void pause() {
    if (_ignoreVisibilityPause || !_isInitialized) return;
    try {
      if (_controller.value.isPlaying) {
        _controller.pause();
        if (mounted) setState(() => _showOverlay = true);
        _releaseWakelock();
      }
    } catch (_) {}
  }

  void play() {
    if (!_isInitialized) return;
    try {
      if (!_controller.value.isPlaying) {
        _controller.play();
        if (mounted) setState(() => _showOverlay = false);
        _dispatchPlayEvent();
        _acquireWakelock();
      }
    } catch (_) {}
  }

  void _dispatchPlayEvent() {
    if (!_playEventDispatched) {
      widget.onPlay?.call();
      _playEventDispatched = true;
    }
  }

  void setMuted(bool mute) {
    if (_isInitialized) {
      setState(() {
        _isMuted = mute;
        _controller.setVolume(mute ? 0 : 1);
      });
    }
  }

  bool get _isControllerValid {
    if (!_isInitialized) return false;
    try {
      return _controller.value.isInitialized && !_controller.value.hasError;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final double ratio =
        widget.aspectRatio ??
        (_isControllerValid ? _controller.value.aspectRatio : 16 / 9);

    if (_error != null) {
      return AspectRatio(
        aspectRatio: ratio,
        child: Container(
          color: Colors.black,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.white54,
                  size: 40,
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _error = null;
                      _isInitialized = false;
                    });
                    _initializeController();
                  },
                  icon: const Icon(
                    Icons.refresh,
                    size: 16,
                    color: Colors.white70,
                  ),
                  label: const Text(
                    'Tap to Retry',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background Poster Image / Surface Layer (Always present to prevent white flashes & black freeze screens)
          Container(
            color: const Color(0xFF14161C),
            width: double.infinity,
            height: double.infinity,
            child: widget.post != null && widget.post!.imageUrls.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: widget.post!.imageUrls.first,
                    fit: widget.fit,
                    memCacheWidth: 800,
                    memCacheHeight: 800,
                    placeholder: (context, url) => const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white24,
                      ),
                    ),
                  )
                : const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white24,
                    ),
                  ),
          ),

          if (_isControllerValid) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTap,
              onDoubleTap: widget.onDoubleTap,
              onLongPress: _togglePlay,
              child: RepaintBoundary(
                child: Builder(
                  builder: (context) {
                    try {
                      if (_controller.value.isInitialized &&
                          !_controller.value.hasError) {
                        final size = _controller.value.size;
                        final validSize = size.width > 0 && size.height > 0;
                        return FittedBox(
                          fit: widget.fit,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: validSize ? size.width : 1280,
                            height: validSize ? size.height : 720,
                            child: VideoPlayer(_controller),
                          ),
                        );
                      }
                    } catch (_) {}
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),

            ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, VideoPlayerValue value, child) {
                if (value.isBuffering) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white70),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            if (_showPlayPauseIndicator)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _controller.value.isPlaying
                        ? Icons.pause
                        : Icons.play_arrow,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
            if (widget.showControls &&
                _showOverlay &&
                !_controller.value.isPlaying)
              Center(
                child: IconButton(
                  icon: const Icon(
                    Icons.play_circle_outline,
                    color: Colors.white70,
                    size: 60,
                  ),
                  onPressed: _handleTap,
                ),
              ),
            if (widget.showControls && _showOverlay)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VideoProgressIndicator(
                      _controller,
                      allowScrubbing: true,
                      colors: const VideoProgressColors(
                        playedColor: Colors.red,
                        bufferedColor: Colors.white24,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Row(
                        children: [
                          ValueListenableBuilder(
                            valueListenable: _controller,
                            builder: (context, VideoPlayerValue value, child) =>
                                Text(
                                  _formatDuration(value.position),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                  ),
                                ),
                          ),
                          const Text(
                            ' / ',
                            style: TextStyle(
                              color: Colors.white30,
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            _formatDuration(_controller.value.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              bottom: 8,
              right: 8,
              child: GestureDetector(
                onTap: () => setMuted(!_isMuted),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isMuted ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return "${twoDigits(duration.inMinutes.remainder(60))}:${twoDigits(duration.inSeconds.remainder(60))}";
  }
}
