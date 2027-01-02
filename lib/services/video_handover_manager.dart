import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// Centralized manager for seamless video controller caching, preloading,
/// and smooth handovers across feed, reels, and full-screen players.
class VideoHandoverManager {
  static final VideoHandoverManager _instance =
      VideoHandoverManager._internal();
  factory VideoHandoverManager() => _instance;
  VideoHandoverManager._internal();

  static const int _maxCachedControllers = 10;
  final Map<String, VideoPlayerController> _activeControllers = {};
  final List<String> _lruKeys = [];

  /// Register a controller for handover or pre-caching under a key (e.g. postId or videoUrl).
  void registerHandover(String key, VideoPlayerController controller) {
    if (key.isEmpty) return;
    _activeControllers[key] = controller;
    _updateLru(key);
    _trimCache();
  }

  /// Retrieve an active controller by key without removing it.
  VideoPlayerController? get(String key) {
    if (key.isEmpty) return null;
    final controller = _activeControllers[key];
    if (controller != null) {
      try {
        final _ = controller.value;
        _updateLru(key);
        return controller;
      } catch (_) {
        _activeControllers.remove(key);
        _lruKeys.remove(key);
        return null;
      }
    }
    return null;
  }

  /// Get and remove controller from the handover map (transferring ownership).
  VideoPlayerController? getAndRemove(String key) {
    if (key.isEmpty) return null;
    _lruKeys.remove(key);
    return _activeControllers.remove(key);
  }

  static String sanitizeUrl(String rawUrl) {
    if (rawUrl.isEmpty) return rawUrl;
    var url = rawUrl.trim();
    if (url.startsWith('http://')) {
      url = url.replaceFirst('http://', 'https://');
    }
    // Storage paths and signed query parameters may already be percent-encoded.
    // Uri.encodeFull would encode '%' again and change the requested resource.
    return url;
  }

  /// Get an existing controller or create and initialize a new controller for the given URL.
  Future<VideoPlayerController> getOrCreateController(
    String key,
    String videoUrl, {
    bool autoInitialize = true,
  }) async {
    final cleanUrl = sanitizeUrl(videoUrl);
    final effectiveKey = key.isNotEmpty ? key : cleanUrl;
    final existing = get(effectiveKey);
    if (existing != null) {
      return existing;
    }

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(cleanUrl),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _activeControllers[effectiveKey] = controller;
    _updateLru(effectiveKey);
    _trimCache();

    if (autoInitialize && !controller.value.isInitialized) {
      try {
        await controller.initialize();
        await controller.setLooping(true);
      } catch (e) {
        debugPrint('Error initializing controller for $effectiveKey: $e');
      }
    }

    return controller;
  }

  /// Asynchronously preloads a video controller in the background for zero-latency instant playback.
  Future<VideoPlayerController?> preload(String key, String videoUrl) async {
    if (videoUrl.isEmpty) return null;
    final cleanUrl = sanitizeUrl(videoUrl);
    final effectiveKey = key.isNotEmpty ? key : cleanUrl;
    final existing = get(effectiveKey);
    if (existing != null) return existing;

    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(cleanUrl),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _activeControllers[effectiveKey] = controller;
      _updateLru(effectiveKey);
      _trimCache();

      await controller.initialize();
      await controller.setLooping(true);
      return controller;
    } catch (e) {
      debugPrint('Preload error for $effectiveKey: $e');
      return null;
    }
  }

  void _updateLru(String key) {
    _lruKeys.remove(key);
    _lruKeys.add(key);
  }

  void _trimCache() {
    while (_activeControllers.length > _maxCachedControllers) {
      if (_lruKeys.isEmpty) break;
      final oldestKey = _lruKeys.removeAt(0);
      final controller = _activeControllers.remove(oldestKey);
      controller?.pause();
      controller?.dispose();
    }
  }

  /// Pause and silence all active controllers to eliminate background playback noise.
  void pauseAll() {
    for (final controller in _activeControllers.values) {
      try {
        controller.setVolume(0);
        controller.pause();
      } catch (_) {}
    }
  }

  /// Dispose of all cached controllers.
  void disposeAll() {
    for (final controller in _activeControllers.values) {
      controller.pause();
      controller.dispose();
    }
    _activeControllers.clear();
    _lruKeys.clear();
  }
}
